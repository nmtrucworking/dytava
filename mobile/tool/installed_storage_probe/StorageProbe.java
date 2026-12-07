package com.example.dytava.storageprobe;

import android.app.Instrumentation;
import android.app.Activity;
import android.app.usage.StorageStats;
import android.app.usage.StorageStatsManager;
import android.content.Context;
import android.os.Bundle;
import android.os.storage.StorageManager;
import org.json.JSONObject;
import java.io.File;

/** Same-signed test instrumentation: reads only the target application's UID. */
public final class StorageProbe extends Instrumentation {
    @Override public void onCreate(Bundle arguments) { super.onCreate(arguments); start(); }
    private static long bytes(File file) {
        if(file == null || !file.exists()) return 0;
        if(file.isFile()) return file.length();
        long total=0; File[] children=file.listFiles();
        if(children != null) for(File child:children) total+=bytes(child);
        return total;
    }
    @Override public void onStart() {
        Bundle result=new Bundle();
        try {
            Context context=getTargetContext();
            StorageStatsManager manager=context.getSystemService(StorageStatsManager.class);
            StorageStats stats=manager.queryStatsForUid(StorageManager.UUID_DEFAULT,context.getApplicationInfo().uid);
            JSONObject report=new JSONObject();
            report.put("package",context.getPackageName());
            report.put("app_bytes",stats.getAppBytes());
            report.put("data_bytes_including_cache",stats.getDataBytes());
            report.put("cache_bytes_subset_of_data",stats.getCacheBytes());
            report.put("total_bytes",stats.getAppBytes()+stats.getDataBytes());
            report.put("base_apk_bytes",new File(context.getApplicationInfo().sourceDir).length());
            report.put("extracted_native_library_bytes",bytes(new File(context.getApplicationInfo().nativeLibraryDir)));
            report.put("android_api",android.os.Build.VERSION.SDK_INT);
            report.put("hardware",android.os.Build.HARDWARE);
            result.putString("storage_json",report.toString());
            finish(Activity.RESULT_OK,result);
        } catch(Exception error) {
            result.putString("error",error.toString());finish(Activity.RESULT_CANCELED,result);
        }
    }
}
