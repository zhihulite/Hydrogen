package io.github.zhihulite.hydrogen.lua;

import android.app.Application;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Looper;
import android.util.Log;

import io.github.zhihulite.hydrogen.lua.runtime.AndroidLogger;
import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;
import io.github.zhihulite.hydrogen.lua.util.AssetInstaller;
import io.github.zhihulite.hydrogen.lua.util.CrashHandler;
import io.github.zhihulite.hydrogen.lua.util.LuaUtil;

import org.luajvm.core.LuaTable;
import org.luajvm.spi.Loggers;

import java.io.File;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.CountDownLatch;

/** Lua 宿主 Application：解包 assets 到 filesDir，承载跨 Activity 共享的持久化数据。 */
public class LuaApplication extends Application {

    private static LuaApplication sInstance;

    // assets 就绪门闩：解压在后台线程进行，其余入口经 awaitAssets() 等待
    private final CountDownLatch mAssetsLatch = new CountDownLatch(1);

    public static LuaApplication getInstance() {
        return sInstance;
    }

    @Override
    public void onCreate() {
        super.onCreate();
        sInstance = this;

        Loggers.setLogger(new AndroidLogger());

        // 清理旧版本遗留的 dex 代理缓存
        File legacyDexDir = getExternalFilesDir("dexfiles");
        if (legacyDexDir != null) {
            LuaUtil.rmDir(legacyDexDir);
        }

        CrashHandler.getInstance().init(this);
        extractAssetsIfNeeded();
    }

    /** assets 是否已就绪（无需解压或后台解压已完成）。 */
    public boolean isAssetsReady() {
        return mAssetsLatch.getCount() == 0;
    }

    /** 阻塞等待 assets 就绪。 */
    public void awaitAssets() {
        try {
            mAssetsLatch.await();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    /** 首次安装、APK 更新或入口缺失时，在后台线程把 assets/ 解压到 filesDir。 */
    private void extractAssetsIfNeeded() {
        File localDir = getFilesDir();
        boolean needExtract = !LuaUtil.luaEntryExists(new File(localDir, "main.lua"));
        if (!needExtract) {
            try {
                SharedPreferences sp = getSharedPreferences("appInfo", MODE_PRIVATE);
                long lastTime = getPackageManager().getPackageInfo(getPackageName(), 0).lastUpdateTime;
                needExtract = sp.getLong("lastUpdateTime", 0) != lastTime;
            } catch (PackageManager.NameNotFoundException e) {
                needExtract = true;
            }
        }
        if (!needExtract) {
            mAssetsLatch.countDown();
            return;
        }

        Thread extractor = new Thread(() -> {
            try {
                unzipFromApk("assets/", localDir);
                getSharedPreferences("appInfo", MODE_PRIVATE).edit()
                        .putLong("lastUpdateTime", apkUpdateTime())
                        .apply();
            } finally {
                mAssetsLatch.countDown();
            }
        }, "assets-extract");
        extractor.start();
    }

    private long apkUpdateTime() {
        try {
            return getPackageManager().getPackageInfo(getPackageName(), 0).lastUpdateTime;
        } catch (PackageManager.NameNotFoundException e) {
            return 0L;
        }
    }

    private void unzipFromApk(String entryPrefix, File destDir) {
        try {
            var orphans = AssetInstaller.extract(this, entryPrefix, destDir, true);
            if (!orphans.isEmpty()) {
                LuaLog.w("install dir wiped " + orphans.size()
                        + " non-asset file(s) on update: " + orphans);
            }
        } catch (Exception e) {
            Log.e("LuaApplication", "unzipFromApk failed", e);
            LuaLog.e("extractAssets: unzipFromApk failed: " + e, e);
        }
    }

    private SharedPreferences sharedPrefs() {
        return getSharedPreferences(getPackageName() + "_preferences", MODE_PRIVATE);
    }

    /** 全部共享数据（只读视图）。 */
    public Map<String, ?> getSharedData() {
        return sharedPrefs().getAll();
    }

    public Object getSharedData(String key) {
        return readShared(sharedPrefs(), key);
    }

    public Object getSharedData(String key, Object defaultValue) {
        Object value = readShared(sharedPrefs(), key);
        return value != null ? value : defaultValue;
    }

    // 按存储类型直读
    private static Object readShared(SharedPreferences sp, String key) {
        if (!sp.contains(key)) return null;
        try {
            return sp.getString(key, null);
        } catch (ClassCastException ignored) {
        }
        try {
            return sp.getLong(key, 0L);
        } catch (ClassCastException ignored) {
        }
        try {
            return sp.getInt(key, 0);
        } catch (ClassCastException ignored) {
        }
        try {
            return sp.getFloat(key, 0f);
        } catch (ClassCastException ignored) {
        }
        try {
            return sp.getBoolean(key, false);
        } catch (ClassCastException ignored) {
        }
        return sp.getStringSet(key, null);
    }

    /** 写入共享数据；值不可序列化时返回 {@code false}，值为 null 时删除该键。 */
    public boolean setSharedData(String key, Object value) {
        SharedPreferences.Editor editor = sharedPrefs().edit();

        switch (value) {
            case null -> editor.remove(key);
            case String s -> editor.putString(key, s);
            case Long l -> editor.putLong(key, l);
            case Integer i -> editor.putInt(key, i);
            case Float f -> editor.putFloat(key, f);
            case Double d -> editor.putFloat(key, d.floatValue());
            case Boolean b -> editor.putBoolean(key, b);
            case LuaTable luaTable -> {
                Set<String> set = new HashSet<>();
                for (Object item : luaTable.values()) {
                    set.add(String.valueOf(item));
                }
                editor.putStringSet(key, set);
            }
            case Set<?> set1 -> {
                @SuppressWarnings("unchecked")
                Set<String> set = (Set<String>) set1;
                editor.putStringSet(key, set);
            }
            default -> {
                return false;
            }
        }

        // 主线程 apply，其余线程 commit 并返回落盘结果
        if (Looper.myLooper() == Looper.getMainLooper()) {
            editor.apply();
            return true;
        }
        return editor.commit();
    }
}
