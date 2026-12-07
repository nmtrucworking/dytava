package com.example.dytava.ocr

import android.content.Context
import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import com.paddle.ocr.model.ModelConfig
import com.paddle.ocr.util.BitmapUtils
import org.opencv.core.Mat
import org.opencv.core.Size
import org.opencv.imgproc.Imgproc
import java.nio.FloatBuffer

/** SLANet_plus preprocessing/attention decoding from the pinned upstream config.
 * Apache-2.0 reference: PaddleOCR ppocr/data/imaug/table_ops.py and
 * ppocr/postprocess/table_postprocess.py at the commit in UPSTREAM.json.
 */
class SlanetEngine(context: Context, modelPath: String, configPath: String) {
    private val environment=OrtEnvironment.getEnvironment()
    private val session: OrtSession
    private val vocabulary: List<String>
    init {
        // ModelConfig parses the same YAML list syntax, with a recognition-only
        // trailing space. Remove that parser-added space for structure tokens.
        val chars=ModelConfig.parse(context,configPath).characterList.filter { it != " " }.toMutableList()
        chars.remove("<td>")
        if(!chars.contains("<td></td>")) chars.add("<td></td>")
        vocabulary=listOf("sos")+chars+listOf("eos")
        val options=OrtSession.SessionOptions().apply { setIntraOpNumThreads(1);setInterOpNumThreads(1) }
        try { session=context.assets.open(modelPath).use { environment.createSession(it.readBytes(),options) } }
        finally { options.close() }
    }
    fun run(bytes:ByteArray):Map<String,Any> {
        val original=BitmapUtils.imdecodeBGR(bytes)
        require(!original.empty()) {"Invalid structure image"}
        val resized=Mat()
        val start=System.currentTimeMillis()
        try {
            val width=original.cols();val height=original.rows()
            val ratio=488.0/maxOf(width,height)
            val w=maxOf(1,(width*ratio).toInt());val h=maxOf(1,(height*ratio).toInt())
            Imgproc.resize(original,resized,Size(w.toDouble(),h.toDouble()),0.0,0.0,Imgproc.INTER_LINEAR)
            val pixels=ByteArray(w*h*3);resized.get(0,0,pixels)
            val input=FloatArray(3*488*488)
            val mean=floatArrayOf(.485f,.456f,.406f);val std=floatArrayOf(.229f,.224f,.225f)
            for(y in 0 until h) for(x in 0 until w) for(c in 0..2) {
                input[c*488*488+y*488+x]=((pixels[(y*w+x)*3+c].toInt() and 255)/255f-mean[c])/std[c]
            }
            OnnxTensor.createTensor(environment,FloatBuffer.wrap(input),longArrayOf(1,3,488,488)).use { tensor ->
                session.run(mapOf(session.inputNames.first() to tensor)).use { result ->
                    val outputs=(0 until result.size()).map {result.get(it) as OnnxTensor}
                    val boxes=outputs.single {it.info.shape.last()==8L}
                    val scores=outputs.single {it.info.shape.last()==vocabulary.size.toLong()}
                    val loc=FloatArray(boxes.floatBuffer.remaining()).also {boxes.floatBuffer.get(it)}
                    val prob=FloatArray(scores.floatBuffer.remaining()).also {scores.floatBuffer.get(it)}
                    val steps=scores.info.shape[1].toInt()
                    require(steps in 1..1024 && boxes.info.shape[1].toInt()==steps) {"Unexpected SLANet output shape"}
                    val tokens=mutableListOf<String>();val polygons=mutableListOf<List<List<Double>>>()
                    var scoreSum=0.0
                    for(t in 0 until steps) {
                        val best=(vocabulary.indices).maxBy {prob[t*vocabulary.size+it]}
                        val token=vocabulary[best]
                        if(t>0 && token=="eos") break
                        if(token=="sos" || token=="eos") continue
                        tokens.add(token);scoreSum+=prob[t*vocabulary.size+best]
                        if(token in listOf("<td>","<td","<td></td>")) {
                            polygons.add((0..3).map {k -> listOf(
                                (loc[t*8+k*2]*488/ratio).coerceIn(0.0,(width-1).toDouble()),
                                (loc[t*8+k*2+1]*488/ratio).coerceIn(0.0,(height-1).toDouble()))})
                        }
                    }
                    require(tokens.isNotEmpty() && polygons.isNotEmpty()) {"No table structure detected"}
                    return mapOf("tokens" to tokens,"polygons" to polygons,
                        "rawStructureScore" to scoreSum/tokens.size,
                        "latencyMs" to System.currentTimeMillis()-start,
                        "engineId" to "slanet-plus-onnx")
                }
            }
        } finally {resized.release();original.release()}
    }
    fun release() {session.close()}
}
