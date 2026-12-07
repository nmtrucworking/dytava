# ML Kit's AAR consumer rules preserve JNI names, proto fields and annotated
# reflection entry points. Do not pin every Google class: allow R8 to shrink
# unrelated APIs and their resources.
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.odml.**
-dontwarn androidx.window.extensions.**
-dontwarn androidx.window.sidecar.**
# Scheduled notifications resolve this monochrome icon by resource name.
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Optional benchmark inference bridge is loaded by name; keep its registration.
-keep class com.example.dytava.ocr.PaddleBridge { *; }
-keep class ai.onnxruntime.** { *; }
-keep class org.opencv.** { *; }
