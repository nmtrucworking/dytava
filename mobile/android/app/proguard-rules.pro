-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.odml.**
-dontwarn androidx.window.extensions.**
-dontwarn androidx.window.sidecar.**
# Scheduled notifications resolve this monochrome icon by resource name.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
