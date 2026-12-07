package com.example.dytava;

import androidx.annotation.NonNull;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;
import java.util.Map;

public class MainActivity extends FlutterActivity {
    @Override public void cleanUpFlutterEngine(@NonNull FlutterEngine engine) {
        try { Class.forName("com.example.dytava.ocr.PaddleBridge").getMethod("unregister").invoke(null); }
        catch (ClassNotFoundException absent) { /* Normal ML Kit build. */ }
        catch (ReflectiveOperationException error) { throw new IllegalStateException(error); }
        super.cleanUpFlutterEngine(engine);
    }
    @Override public void configureFlutterEngine(@NonNull FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        BinaryMessenger messenger = engine.getDartExecutor().getBinaryMessenger();
        try {
            Class.forName("com.example.dytava.ocr.PaddleBridge")
                .getMethod("register", FlutterActivity.class, BinaryMessenger.class)
                .invoke(null, this, messenger);
        } catch (ClassNotFoundException absent) {
            new MethodChannel(messenger, "dytava/ocr/inference").setMethodCallHandler((call, result) -> {
                if (call.method.equals("capabilities")) result.success(Map.of("available", false));
                else result.error("OCR_UNAVAILABLE", "This build does not bundle Paddle OCR.", null);
            });
        } catch (ReflectiveOperationException error) {
            throw new IllegalStateException("Cannot register Paddle OCR bridge", error);
        }
    }
}
