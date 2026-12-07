package com.example.dytava.ocr

import android.graphics.BitmapFactory
import org.opencv.core.Core
import android.os.Handler
import android.os.Looper
import com.paddle.ocr.EngineConfig
import com.paddle.ocr.PaddleOCRConfig
import com.paddle.ocr.engine.OCREngine
import com.paddle.ocr.util.OpenCVUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.security.MessageDigest
import java.util.concurrent.Executors

/** Benchmark-only offline inference. One worker; no network/model downloader. */
object PaddleBridge {
    private var cleanup: (() -> Unit)? = null
    @JvmStatic fun unregister() { cleanup?.invoke(); cleanup=null }
    @JvmStatic fun register(activity: FlutterActivity, messenger: BinaryMessenger) {
        unregister()
        val context = activity.applicationContext
        val worker = Executors.newSingleThreadExecutor()
        val main = Handler(Looper.getMainLooper())
        var engine: OCREngine? = null
        var modelId: String? = null
        var structure: SlanetEngine? = null
        fun initializeVision() {
            check(OpenCVUtils.init(context)) {"OpenCV initialization failed"}
            Core.setNumThreads(1)
        }
        fun manifest(): JSONObject = context.assets.open("models/paddle/manifest.json").bufferedReader().use {
            JSONObject(it.readText())
        }
        val channel=MethodChannel(messenger, "dytava/ocr/inference")
        cleanup={ channel.setMethodCallHandler(null); worker.execute {engine?.release();engine=null;structure?.release();structure=null}; worker.shutdown() }
        channel.setMethodCallHandler { call, result ->
            worker.execute {
                try {
                    when (call.method) {
                        "capabilities" -> {
                            val pack = manifest()
                            main.post { result.success(mapOf("available" to true, "engineId" to pack.getString("engineId"))) }
                        }
                        "recognize" -> {
                            val bytes = call.argument<ByteArray>("png") ?: error("Missing PNG")
                            require(bytes.size <= 40*1024*1024) { "Image byte budget exceeded" }
                            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                            BitmapFactory.decodeByteArray(bytes,0,bytes.size,bounds)
                            require(bounds.outWidth > 0 && bounds.outHeight > 0 &&
                                bounds.outWidth.toLong()*bounds.outHeight <= 12_000_000) { "Image pixel budget exceeded" }
                            val pack = manifest()
                            val requested = call.argument<String>("engineId") ?: error("Missing engine ID")
                            require(requested == pack.getString("engineId")) { "Model pack does not match requested engine" }
                            if(engine == null) {
                                val files = pack.getJSONObject("files")
                                for(name in listOf("det","rec","config")) {
                                    val file = files.getJSONObject(name)
                                    val path = file.getString("path")
                                    require(path.startsWith("models/paddle/") && !path.contains("..")) { "Invalid model path" }
                                    val digest = MessageDigest.getInstance("SHA-256")
                                    context.assets.open(path).use { stream ->
                                        val buffer=ByteArray(64*1024)
                                        while(true) { val n=stream.read(buffer); if(n<0) break; digest.update(buffer,0,n) }
                                    }
                                    val actual=digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
                                    require(actual == file.getString("sha256")) { "Model SHA-256 mismatch: $name" }
                                }
                                initializeVision()
                                engine = OCREngine(context, PaddleOCRConfig(detMaxSideLimit=2048), EngineConfig(numThreads=1),
                                    files.getJSONObject("det").getString("path"),files.getJSONObject("rec").getString("path"),
                                    files.getJSONObject("config").getString("path"))
                                modelId=requested
                            }
                            require(modelId == requested) { "Another model pack is already loaded" }
                            val recognized = engine!!.run(bytes)
                            require(recognized.results.size <= 30000) { "Token budget exceeded" }
                            val tokens=recognized.results.mapIndexed { index, token -> mapOf(
                                "text" to token.text, "confidence" to token.confidence.toDouble(),
                                "lineIndex" to index, "polygon" to token.box.points.map { listOf(it.x.toDouble(),it.y.toDouble()) }) }
                            val coldLoad=engine!!.coldLoadTimeMs
                            main.post { result.success(mapOf("tokens" to tokens,"latencyMs" to recognized.totalTimeMs,
                                "coldLoadMs" to coldLoad,"engineId" to requested)) }
                        }
                        "structure" -> {
                            val bytes=call.argument<ByteArray>("png") ?: error("Missing PNG")
                            require(bytes.size<=40*1024*1024) {"Image byte budget exceeded"}
                            val bounds=BitmapFactory.Options().apply {inJustDecodeBounds=true}
                            BitmapFactory.decodeByteArray(bytes,0,bytes.size,bounds)
                            require(bounds.outWidth>0 && bounds.outHeight>0 && bounds.outWidth.toLong()*bounds.outHeight<=12_000_000)
                            if(structure==null) {
                                val files=manifest().getJSONObject("files")
                                for(name in listOf("structure","structureConfig")) {
                                    val file=files.getJSONObject(name);val path=file.getString("path")
                                    require(path.startsWith("models/paddle/") && !path.contains(".."))
                                    val digest=MessageDigest.getInstance("SHA-256")
                                    context.assets.open(path).use { stream ->
                                        val buffer=ByteArray(64*1024)
                                        while(true) {val n=stream.read(buffer);if(n<0) break;digest.update(buffer,0,n)}
                                    }
                                    require(digest.digest().joinToString("") {"%02x".format(it.toInt() and 255)}==file.getString("sha256")) {"Structure checksum mismatch"}
                                }
                                initializeVision()
                                structure=SlanetEngine(context,files.getJSONObject("structure").getString("path"),
                                    files.getJSONObject("structureConfig").getString("path"))
                            }
                            val recognized=structure!!.run(bytes)
                            main.post {result.success(recognized)}
                        }
                        "release" -> { engine?.release();engine=null;modelId=null;structure?.release();structure=null;main.post { result.success(null) } }
                        else -> main.post { result.notImplemented() }
                    }
                } catch(error: Throwable) {
                    main.post { result.error("OCR_NATIVE_FAILURE",error.message,null) }
                }
            }
        }
    }
}
