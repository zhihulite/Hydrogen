package io.github.zhihulite.hydrogen.lua.util;

import android.app.Application;
import android.content.Context;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Process;

import androidx.annotation.NonNull;
import androidx.core.content.pm.PackageInfoCompat;

import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.lang.Thread.UncaughtExceptionHandler;
import java.lang.reflect.Field;
import java.text.SimpleDateFormat;
import java.util.Arrays;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;

/**
 * 未捕获异常处理器：收集设备信息与异常堆栈，写入 crash 目录。
 */
public class CrashHandler implements UncaughtExceptionHandler {

    private static final String TAG = "CrashHandler";
    private static final String CRASH_DIR = "crash";
    private static final String FILE_PREFIX = "crash";
    private static final String FILE_EXTENSION = ".log";
    private static final String DATE_FORMAT = "yyyy-MM-dd-HH-mm-ss";

    private static final CrashHandler sInstance = new CrashHandler();
    private final Map<String, String> mDeviceInfo = new LinkedHashMap<>();
    private UncaughtExceptionHandler mDefaultHandler;
    private Application mContext;

    private CrashHandler() {
    }

    public static CrashHandler getInstance() {
        return sInstance;
    }

    public synchronized void init(Context context) {
        UncaughtExceptionHandler current = Thread.getDefaultUncaughtExceptionHandler();
        if (current == this) return;
        Context app = context instanceof Application ? context : context.getApplicationContext();
        if (!(app instanceof Application application)) return;
        mContext = application;
        mDefaultHandler = current;
        Thread.setDefaultUncaughtExceptionHandler(this);
    }

    @Override
    public void uncaughtException(@NonNull Thread thread, @NonNull Throwable ex) {
        if (ex != null) {
            collectDeviceInfo();
            saveCrashLog(ex);
        }
        if (mDefaultHandler != null) {
            mDefaultHandler.uncaughtException(thread, ex);
        }
        Process.killProcess(Process.myPid());
        System.exit(1);
    }

    private void collectDeviceInfo() {
        collectPackageInfo();
        collectBuildInfo();
        collectVersionInfo();
    }

    private void collectPackageInfo() {
        try {
            PackageManager packageManager = mContext.getPackageManager();
            PackageInfo packageInfo = packageManager.getPackageInfo(
                    mContext.getPackageName(), PackageManager.GET_ACTIVITIES);
            if (packageInfo != null) {
                mDeviceInfo.put("versionName",
                        packageInfo.versionName != null ? packageInfo.versionName : "null");
                mDeviceInfo.put("versionCode",
                        String.valueOf(PackageInfoCompat.getLongVersionCode(packageInfo)));
            }
        } catch (PackageManager.NameNotFoundException e) {
            LuaLog.e(TAG, e);
        }
    }

    private void collectBuildInfo() {
        collectFields(Build.class);
    }

    private void collectVersionInfo() {
        collectFields(Build.VERSION.class);
    }

    private void collectFields(Class<?> clazz) {
        Field[] fields = clazz.getDeclaredFields();
        for (Field field : fields) {
            try {
                field.setAccessible(true);
                Object value = field.get(null);
                String stringValue = formatFieldValue(value);
                mDeviceInfo.put(field.getName(), stringValue);
                LuaLog.i(TAG + ": " + field.getName() + " : " + stringValue);
            } catch (Exception e) {
                LuaLog.e(TAG, e);
            }
        }
    }

    private String formatFieldValue(Object value) {
        if (value == null) {
            return "null";
        }
        if (value instanceof String[] values) {
            return Arrays.toString(values);
        }
        return value.toString();
    }

    private void saveCrashLog(Throwable ex) {
        String logContent = buildLogContent(ex);

        try {
            File externalDir = mContext.getExternalFilesDir(null);
            if (externalDir == null) {
                LuaLog.e(TAG,
                        new IOException("External storage unavailable, crash log not saved"));
                return;
            }
            File crashDir = new File(externalDir, CRASH_DIR);
            if (!crashDir.exists() && !crashDir.mkdirs()) {
                LuaLog.e(TAG,
                        new IOException("Failed to create crash directory: " + crashDir));
                return;
            }

            String fileName = generateFileName();
            File logFile = new File(crashDir, fileName);

            try (FileOutputStream fos = new FileOutputStream(logFile)) {
                fos.write(logContent.getBytes());
            }

            LuaLog.i("Crash log saved: " + logFile.getAbsolutePath());

        } catch (Exception e) {
            LuaLog.e(TAG, e);
        }
    }

    private String buildLogContent(Throwable ex) {
        StringBuilder log = new StringBuilder();

        // 设备信息
        for (Map.Entry<String, String> entry : mDeviceInfo.entrySet()) {
            log.append(entry.getKey()).append("=").append(entry.getValue()).append("\n");
        }

        // 异常堆栈
        log.append("\n").append(getStackTraceString(ex));

        return log.toString();
    }

    private String getStackTraceString(Throwable ex) {
        var writer = new StringWriter();
        try (var printWriter = new PrintWriter(writer)) {
            ex.printStackTrace(printWriter);
        }

        return writer.toString();
    }

    private String generateFileName() {
        String timestamp = String.valueOf(System.currentTimeMillis());
        String date = new SimpleDateFormat(DATE_FORMAT, Locale.getDefault()).format(new Date());
        return FILE_PREFIX + "-" + date + "-" + timestamp + FILE_EXTENSION;
    }
}
