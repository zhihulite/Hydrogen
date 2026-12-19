package io.github.zhihulite.hydrogen.lua;

import android.Manifest;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.graphics.BitmapFactory;
import android.graphics.Rect;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.os.StrictMode;
import android.provider.MediaStore;
import android.database.Cursor;
import android.util.DisplayMetrics;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.ArrayAdapter;
import android.widget.ListView;

import androidx.activity.EdgeToEdge;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.android.material.textview.MaterialTextView;

import io.github.zhihulite.hydrogen.lua.lib.Http;
import io.github.zhihulite.hydrogen.lua.lib.json;
import io.github.zhihulite.hydrogen.lua.lib.loadmenu;
import io.github.zhihulite.hydrogen.lua.lib.print;
import io.github.zhihulite.hydrogen.lua.lib.task;
import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;
import io.github.zhihulite.hydrogen.lua.runtime.LuaScheduler;
import io.github.zhihulite.hydrogen.lua.util.LuaUtil;
import io.github.zhihulite.hydrogen.lua.util.WebViewPrewarm;
import io.github.zhihulite.hydrogen.lua.widget.loadlayout;

import org.luajvm.bind.JavaCall;
import org.luajvm.bind.JavaLib;
import org.luajvm.bind.Platform;
import org.luajvm.core.Globals;
import org.luajvm.core.LuaError;
import org.luajvm.core.LuaErrors;
import org.luajvm.core.LuaString;
import org.luajvm.core.LuaTable;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.lib.BaseLib;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

/**
 * Lua 宿主 Activity：每个实例一份 Lua 状态，以全局 {@code activity} 暴露给脚本。
 * 生命周期与按键事件转给脚本的同名全局函数，出错时调全局 {@code onError(title, message)}。
*/
public class LuaActivity extends AppCompatActivity {

    /** 入口脚本绝对路径，缺省为 assets 解包出的 main.lua */
    private static final String EXTRA_LUA_PATH = "luaPath";
    /** 传给入口脚本 varargs 的参数数组 */
    private static final String EXTRA_ARG = "arg";
    /** 已确认执行的域外脚本令牌 */
    private static final String EXTRA_TRUST_TOKEN = "luaTrustToken";

    private static final int MAX_LOG_SIZE = 500;

    /** 已确认执行的域外脚本令牌：token -> 规范化路径，仅存进程内存 */
    private static final Map<String, String> sTrustTokens = new ConcurrentHashMap<>();

    protected Globals mLuaState;
    /** 主脚本所在目录 */
    private String mLuaDir;
    /** Lua 状态销毁时释放的对象 */
    private final List<Runnable> mGcList = new CopyOnWriteArrayList<>();
    private final ThreadLocal<Boolean> mDispatchingOnError = new ThreadLocal<>();
    private int mScreenWidth;
    private int mScreenHeight;
    // 错误页日志：print 输出与脚本错误，可从 IO 线程写入
    private final CopyOnWriteArrayList<String> mLogs = new CopyOnWriteArrayList<>();
    private volatile ArrayAdapter<String> mLogAdapter;
    private boolean mSetViewed;

    private ActivityResultLauncher<String[]> mPickFileLauncher;
    private LuaValue mPickCallback;
    private ActivityResultLauncher<String> mPermissionLauncher;
    /** 等待存储权限授予后执行的保存 */
    private Runnable mPendingSave;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        // 放开主线程 IO 与（debug 构建）非 SDK 接口的检查
        StrictMode.setThreadPolicy(new StrictMode.ThreadPolicy.Builder().permitAll().build());
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P
                && (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
            StrictMode.setVmPolicy(new StrictMode.VmPolicy.Builder().permitNonSdkApiUsage().build());
        }
        mPickFileLauncher = registerForActivityResult(new ActivityResultContracts.OpenDocument(), uri -> {
            LuaValue callback = mPickCallback;
            mPickCallback = null;
            callLua(callback, uri, uri == null ? null : displayName(uri));
        });
        mPermissionLauncher = registerForActivityResult(new ActivityResultContracts.RequestPermission(), granted -> {
            Runnable pending = mPendingSave;
            mPendingSave = null;
            if (pending != null) pending.run();
        });
        startScript();
        WebViewPrewarm.scheduleAfterFirstFrame(this);
    }

    /** 入口依次取：Intent 的 luaPath extra、assets 解包出的 main.lua。 */
    private void startScript() {
        ((LuaApplication) getApplication()).awaitAssets();
        Intent intent = getIntent();
        String extra = intent != null ? intent.getStringExtra(EXTRA_LUA_PATH) : null;
        if (extra != null && !extra.isEmpty() && LuaUtil.luaEntryExists(new File(extra))) {
            File file = new File(extra);
            // 域外脚本须用户确认后执行
            if (isInPrivateDir(file)) {
                initLua(extra, readArg());
            } else {
                confirmExternalScript(file);
            }
            return;
        }
        String main = new File(getFilesDir(), "main.lua").getAbsolutePath();
        if (!LuaUtil.luaEntryExists(new File(main))) {
            applyDefaultView();
            sendMsg("Lua path error: file not readable: " + main);
            return;
        }
        initLua(main, readArg());
    }

    private Object[] readArg() {
        Intent intent = getIntent();
        if (intent == null) return new Object[0];
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Object[] arg = intent.getSerializableExtra(EXTRA_ARG, Object[].class);
            return arg != null ? arg : new Object[0];
        }
        return intent.getSerializableExtra(EXTRA_ARG) instanceof Object[] arr ? arr : new Object[0];
    }

    /** 脚本是否位于应用私有目录（dataDir、externalFilesDir）之内。 */
    private boolean isInPrivateDir(File file) {
        String target = canonicalPath(file);
        if (target == null) return false;
        File extDir = getExternalFilesDir(null);
        return underRoot(target, getApplicationInfo().dataDir)
                || (extDir != null && underRoot(target, extDir.getAbsolutePath()));
    }

    private static boolean underRoot(String target, String root) {
        String canonical = canonicalPath(new File(root));
        return canonical != null && target.startsWith(canonical + File.separator);
    }

    private static String canonicalPath(File file) {
        try {
            return file.getCanonicalPath();
        } catch (IOException e) {
            return null;
        }
    }

    /** 域外脚本先弹确认框；确认后带令牌 recreate，重建的实例消费令牌后执行。 */
    private void confirmExternalScript(File file) {
        Intent intent = getIntent();
        String canonical = canonicalPath(file);
        String token = intent != null ? intent.getStringExtra(EXTRA_TRUST_TOKEN) : null;
        if (canonical != null && token != null && canonical.equals(sTrustTokens.remove(token))) {
            initLua(file.getAbsolutePath(), readArg());
            return;
        }
        final boolean[] granted = {false};
        new MaterialAlertDialogBuilder(this)
                .setTitle("Lua")
                .setMessage("该脚本位于应用数据目录之外，是否执行？\n" + file.getAbsolutePath())
                .setPositiveButton(android.R.string.ok, (d, w) -> {
                    if (intent == null || canonical == null) return;
                    granted[0] = true;
                    String newToken = UUID.randomUUID().toString();
                    sTrustTokens.put(newToken, canonical);
                    intent.putExtra(EXTRA_TRUST_TOKEN, newToken);
                    recreate();
                })
                .setNegativeButton(android.R.string.cancel, null)
                .setOnDismissListener(d -> {
                    if (!granted[0]) finish();
                })
                .show();
    }

    /** 创建 Lua 状态、注册模块并执行入口脚本；没有内容视图时显示日志页。 */
    private void initLua(String luaPath, Object[] arg) {
        String dir = new File(luaPath).getParent();
        mLuaDir = dir != null ? dir : getFilesDir().getAbsolutePath();
        readScreenSize();
        // 同名 .luac 优先于 .lua
        BaseLib.setLuacPreferred(true);
        Globals g = Platform.standardGlobals();
        mLuaState = g;
        JavaLib.forGlobals(g).setLuaContext(new AndroidLuaJavaContext(this));
        LuaTable pkg = (LuaTable) g.get("package");
        if (pkg != null) {
            pkg.set("path", LuaString.newStr(LuaUtil.buildLuaPath(mLuaDir)
                    + ";" + LuaUtil.buildLuaPath(getFilesDir().getAbsolutePath())));
        }
        registerModules(g);
        JavaCall.set(g, "activity", this);
        JavaCall.set(g, "this", this);
        try {
            // loadFile 的第二个返回值是错误消息
            Varargs loaded = g.baselib.loadFile(luaPath, "bt", g);
            if (!loaded.arg1().isfunction()) {
                throw LuaErrors.errorObject(loaded.arg(2).isnil()
                        ? "cannot load " + luaPath : loaded.arg(2).toJavaString());
            }
            if (arg.length > 0) {
                JavaCall.call(loaded.arg1(), arg);
            } else {
                JavaCall.call(loaded.arg1());
            }
        } catch (Exception e) {
            sendError("Lua init error", e);
        }
        if (!mSetViewed) applyDefaultView();
    }

    /** 注册 Lua 全局模块；名字是 Lua 可见契约。 */
    private void registerModules(Globals g) {
        g.set("print", new print(this));
        g.set("loadlayout", new loadlayout(this));
        g.set("loadmenu", new loadmenu(this));
        g.set("task", new task(this));
        g.loadLib(new json(), "json");
        JavaCall.set(g, "Http", Http.class);
    }

    /** 取整屏尺寸（px），分屏时也等于整屏。 */
    private void readScreenSize() {
        WindowManager wm = (WindowManager) getSystemService(WINDOW_SERVICE);
        if (wm == null) return;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Rect bounds = wm.getMaximumWindowMetrics().getBounds();
            mScreenWidth = bounds.width();
            mScreenHeight = bounds.height();
        } else {
            DisplayMetrics metrics = new DisplayMetrics();
            wm.getDefaultDisplay().getMetrics(metrics);
            mScreenWidth = metrics.widthPixels;
            mScreenHeight = metrics.heightPixels;
        }
    }

    @Override
    protected void onNewIntent(@NonNull Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        runFunc("onNewIntent", intent);
    }

    @Override
    protected void onStart() {
        super.onStart();
        runFunc("onStart");
    }

    @Override
    protected void onResume() {
        super.onResume();
        runFunc("onResume");
    }

    @Override
    protected void onPause() {
        super.onPause();
        runFunc("onPause");
    }

    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        return dispatchKey("onKeyDown", keyCode, event) || super.onKeyDown(keyCode, event);
    }

    @Override
    public boolean onKeyUp(int keyCode, KeyEvent event) {
        return dispatchKey("onKeyUp", keyCode, event) || super.onKeyUp(keyCode, event);
    }

    @Override
    public void onConfigurationChanged(@NonNull Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        runFunc("onConfigurationChanged", newConfig);
    }

    @Override
    public void onContentChanged() {
        super.onContentChanged();
        mSetViewed = true;
    }

    /** Fragment 的销毁回调会回到 Lua，须在关闭 Lua 状态之前走完。 */
    @Override
    protected void onDestroy() {
        super.onDestroy();
        destroyLua();
    }

    /** 按键事件转给脚本全局函数，脚本返回 true 表示已消费。 */
    private boolean dispatchKey(String name, int keyCode, KeyEvent event) {
        Globals g = mLuaState;
        if (g == null) return false;
        try {
            LuaValue func = g.get(name);
            if (!func.isfunction()) return false;
            return JavaCall.call(func, keyCode, event) instanceof Boolean handled && handled;
        } catch (LuaError e) {
            sendError(name, e);
            return false;
        }
    }

    /** 依次：脚本的 onDestroy、释放登记的对象、关闭 Lua 状态。 */
    private void destroyLua() {
        Globals state = mLuaState;
        try {
            if (state != null) runFunc("onDestroy");
        } finally {
            mLuaState = null;
            for (Runnable release : mGcList) {
                try {
                    release.run();
                } catch (Exception ignored) {
                }
            }
            mGcList.clear();
            if (state != null) {
                JavaLib lib = JavaLib.forGlobals(state);
                if (lib != null) lib.setLuaContext(null);
                state.close();
            }
        }
    }

    public Globals getLuaState() {
        return mLuaState;
    }

    /** 调脚本的全局函数，不存在时忽略，出错走 {@link #sendError}。 */
    public Object runFunc(String name, Object... args) {
        Globals g = mLuaState;
        if (g == null) return null;
        try {
            LuaValue func = g.get(name);
            if (func.isfunction()) return JavaCall.call(func, args);
        } catch (Exception e) {
            sendError(name, e);
        }
        return null;
    }

    /** 普通消息：写入日志页与 logcat。 */
    public void sendMsg(String msg) {
        appendLog(LuaLog.formatLine(msg));
        LuaLog.i(msg);
    }

    /** 脚本错误：写入日志页与 logcat，并调脚本的全局 {@code onError(title, message)}。 */
    public void sendError(String title, Exception e) {
        appendLog(LuaLog.formatError(title, e));
        LuaLog.e(LuaLog.errorBody(title, e), LuaLog.tracebackOf(e).isEmpty() ? e : null);
        dispatchOnError(title, e);
    }

    private void dispatchOnError(String title, Exception e) {
        Globals g = mLuaState;
        // onError 自身出错时不再回传
        if (g == null || Boolean.TRUE.equals(mDispatchingOnError.get())) return;
        LuaValue func = g.get("onError");
        if (!func.isfunction()) return;
        String detail = e == null ? "" : Objects.requireNonNullElse(e.getMessage(), e.toString());
        String tb = LuaLog.tracebackOf(e);
        if (!tb.isEmpty()) detail = detail + "\n" + tb;
        mDispatchingOnError.set(Boolean.TRUE);
        try {
            JavaCall.call(func, title, detail);
        } catch (Exception err) {
            LuaLog.e("onError", err);
        } finally {
            mDispatchingOnError.remove();
        }
    }

    /** 登记一个在 Lua 状态销毁时释放的对象。 */
    public void regGc(Runnable release) {
        mGcList.add(release);
    }

    /** 主脚本所在目录。 */
    public String getLuaDir() {
        return mLuaDir;
    }

    /** 脚本安装目录（filesDir）。 */
    public String getRootDir() {
        return getFilesDir().getAbsolutePath();
    }

    public int getScreenWidth() {
        return mScreenWidth;
    }

    public int getScreenHeight() {
        return mScreenHeight;
    }

    // attachBaseContext 阶段 getApplication() 还是 null，这里取 Application 单例
    public Object getSharedData(String key) {
        return LuaApplication.getInstance().getSharedData(key);
    }

    public boolean setSharedData(String key, Object value) {
        return LuaApplication.getInstance().setSharedData(key, value);
    }

    /** 打开系统文件选择器；回调收到 (uri, 文件名)，取消时都为 nil。 */
    public void pickFile(String mimeType, LuaValue callback) {
        // 上一次选择还没返回时直接结束它
        callLua(mPickCallback, null, null);
        mPickCallback = callback;
        try {
            mPickFileLauncher.launch(new String[]{mimeType});
        } catch (Exception e) {
            mPickCallback = null;
            LuaLog.e("pickFile", e);
            callLua(callback, null, null);
        }
    }

    private String displayName(Uri uri) {
        try (Cursor cursor = getContentResolver().query(uri, null, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                int index = cursor.getColumnIndex("_display_name");
                if (index >= 0) return cursor.getString(index);
            }
        } catch (Exception e) {
            LuaLog.e("displayName", e);
        }
        return null;
    }

    /** 读出 Uri 的全部字节，失败返回 nil。 */
    @Nullable
    public byte[] readUri(Uri uri) {
        try (InputStream in = getContentResolver().openInputStream(uri)) {
            return in != null ? LuaUtil.readAll(in) : null;
        } catch (Exception e) {
            LuaLog.e("readUri", e);
            return null;
        }
    }

    /** 把 Uri 的内容拷到 destPath。 */
    public boolean copyUriTo(Uri uri, String destPath) {
        File dest = new File(destPath);
        File parent = dest.getParentFile();
        if (parent != null && !parent.exists() && !parent.mkdirs()) return false;
        try (InputStream in = getContentResolver().openInputStream(uri);
             OutputStream out = new FileOutputStream(dest)) {
            return in != null && LuaUtil.copyFile(in, out);
        } catch (IOException e) {
            return false;
        }
    }

    /** 图片的宽高，返回表 {@code {width, height}}；读不出返回 nil。 */
    @Nullable
    public LuaTable getImageSize(byte[] bytes) {
        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inJustDecodeBounds = true;
        BitmapFactory.decodeByteArray(bytes, 0, bytes.length, options);
        if (options.outWidth <= 0 || options.outHeight <= 0) return null;
        LuaTable size = new LuaTable();
        size.set(1, LuaValue.valueOf(options.outWidth));
        size.set(2, LuaValue.valueOf(options.outHeight));
        return size;
    }

    public boolean isGif(byte[] bytes) {
        return bytes != null && bytes.length >= 6
                && bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F';
    }

    /**
     * 保存图片到相册，relativePath 形如 {@code Pictures/Hydrogen}。
     * Android 10 起写 MediaStore，之前写公共目录（需要存储权限）；完成后在主线程调 {@code onDone(ok)}。
     */
    public void saveImage(byte[] data, String fileName, String mimeType, String relativePath, LuaValue onDone) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveAsync(() -> insertImage(data, fileName, mimeType, relativePath), onDone);
        } else if (hasStoragePermission()) {
            saveAsync(() -> writeImageFile(data, fileName, relativePath), onDone);
        } else {
            mPendingSave = () -> {
                if (hasStoragePermission()) {
                    saveAsync(() -> writeImageFile(data, fileName, relativePath), onDone);
                } else {
                    callLua(onDone, false);
                }
            };
            mPermissionLauncher.launch(Manifest.permission.WRITE_EXTERNAL_STORAGE);
        }
    }

    private boolean hasStoragePermission() {
        return checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED;
    }

    private void saveAsync(LuaScheduler.Producer<Boolean> work, LuaValue onDone) {
        LuaScheduler.getInstance().runOnIo(work, ok -> callLua(onDone, ok != null && ok));
    }

    private boolean insertImage(byte[] data, String fileName, String mimeType, String relativePath) {
        ContentValues values = new ContentValues();
        values.put(MediaStore.Images.Media.DISPLAY_NAME, fileName);
        values.put(MediaStore.Images.Media.MIME_TYPE, mimeType);
        values.put(MediaStore.Images.Media.RELATIVE_PATH, relativePath);
        values.put(MediaStore.MediaColumns.IS_PENDING, 1);
        ContentResolver resolver = getContentResolver();
        Uri uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
        if (uri == null) return false;
        try (OutputStream out = resolver.openOutputStream(uri)) {
            out.write(data);
        } catch (Exception e) {
            LuaLog.e("saveImage", e);
            resolver.delete(uri, null, null);
            return false;
        }
        values.clear();
        values.put(MediaStore.MediaColumns.IS_PENDING, 0);
        resolver.update(uri, values, null, null);
        return true;
    }

    @SuppressWarnings("deprecation")
    private boolean writeImageFile(byte[] data, String fileName, String relativePath) {
        File dir = Environment.getExternalStoragePublicDirectory(relativePath);
        if (!dir.exists() && !dir.mkdirs()) return false;
        File file = new File(dir, fileName);
        try (OutputStream out = new FileOutputStream(file)) {
            out.write(data);
        } catch (IOException e) {
            return false;
        }
        sendBroadcast(new Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(file)));
        return true;
    }

    private void callLua(LuaValue callback, Object... args) {
        if (callback == null || !callback.isfunction()) return;
        try {
            JavaCall.call(callback, args);
        } catch (Exception e) {
            sendError("callback", e);
        }
    }

    /** 脚本没有设置内容视图时显示日志页；已有内容视图时不做事。 */
    protected void applyDefaultView() {
        if (mSetViewed) return;
        EdgeToEdge.enable(this);
        ListView list = new ListView(this);
        list.setFastScrollEnabled(true);
        list.setFastScrollAlwaysVisible(true);
        ArrayAdapter<String> adapter = buildLogAdapter();
        mLogAdapter = adapter;
        list.setAdapter(adapter);
        setContentView(list);
        ViewCompat.setOnApplyWindowInsetsListener(findViewById(android.R.id.content), (v, insets) -> {
            var systemBars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
            v.setPadding(systemBars.left, systemBars.top, systemBars.right, systemBars.bottom);
            return WindowInsetsCompat.CONSUMED;
        });
    }

    /** 最新日志在最上面。 */
    private ArrayAdapter<String> buildLogAdapter() {
        return new ArrayAdapter<String>(this, android.R.layout.simple_list_item_1, mLogs) {
            @NonNull
            @Override
            public View getView(int position, View convertView, @NonNull ViewGroup parent) {
                View view = super.getView(position, convertView, parent);
                if (view instanceof MaterialTextView tv) tv.setTextIsSelectable(true);
                return view;
            }

            @Override
            public String getItem(int position) {
                return super.getItem(super.getCount() - 1 - position);
            }

            @Override
            public long getItemId(int position) {
                return super.getItemId(super.getCount() - 1 - position);
            }
        };
    }

    private void appendLog(String line) {
        while (mLogs.size() >= MAX_LOG_SIZE) {
            mLogs.remove(0);
        }
        mLogs.add(line);
        ArrayAdapter<String> adapter = mLogAdapter;
        if (adapter != null) adapter.notifyDataSetChanged();
    }

    /** 新开文档页的承载 Activity，须为 standard 启动模式。 */
    protected Class<?> getScriptHostClass() {
        return getClass();
    }

    private Intent buildScriptIntent(boolean replace, String path, Object[] arg) {
        Intent intent = new Intent(this, replace ? getClass() : getScriptHostClass());
        intent.putExtra(EXTRA_LUA_PATH, path);
        if (arg != null) {
            intent.putExtra(EXTRA_ARG, arg);
        }
        if (replace) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK);
        } else {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_DOCUMENT);
            intent.addFlags(Intent.FLAG_ACTIVITY_MULTIPLE_TASK);
        }
        return intent;
    }

    /** 在新的文档任务里打开脚本页。 */
    public final void startDocumentActivity(String path, Object[] arg) {
        Intent intent = buildScriptIntent(false, path, arg);
        intent.addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION);
        startActivity(intent);
    }

    /** 用脚本页替换当前 Activity。 */
    public final void replaceActivity(String path, Object[] arg) {
        Intent intent = buildScriptIntent(true, path, arg);
        intent.addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION);
        startActivity(intent);
        finish();
    }
}
