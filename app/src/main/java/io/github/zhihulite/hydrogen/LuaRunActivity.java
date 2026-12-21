package io.github.zhihulite.hydrogen;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.Settings;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;

import com.google.android.material.dialog.MaterialAlertDialogBuilder;

import java.io.File;

/** AIDELua 调试入口：把工程脚本路径转发给 LuaActivity 执行。 */
public class LuaRunActivity extends AppCompatActivity {

    private static final int REQUEST_CODE_MANAGE_STORAGE = 1001;
    private static final int REQUEST_CODE_READ_STORAGE = 1002;

    private String luaPath;
    private String arg;
    private String name;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Intent intent = getIntent();
        luaPath = intent.getData() != null ? intent.getData().getPath() : null;
        // IDE 调试传入的脚本目录为 assets_bin，实际源码在 assets 下
        if (isAideLuaCaller() && luaPath != null && luaPath.contains("/assets_bin/")) {
            luaPath = luaPath.replace("/assets_bin/", "/assets/");
        }
        arg = intent.getStringExtra("arg");
        name = intent.getStringExtra("name");
        Toast.makeText(this, "即将执行「" + (luaPath != null ? new File(luaPath).getName() : "未知") + "」",
                Toast.LENGTH_LONG).show();
        runLua();
    }

    /** AIDELua 的两个包名传入的路径带 assets_bin，只有这两个来源需要改写。 */
    private boolean isAideLuaCaller() {
        String caller = getCallingPackage();
        if (caller == null) {
            Intent source = getIntent();
            android.net.Uri ref = source != null ? source.getParcelableExtra(Intent.EXTRA_REFERRER, android.net.Uri.class) : null;
            if (ref == null) ref = getReferrer();
            caller = ref != null ? ref.getHost() : null;
        }
        return "com.jesse205.aidelua2".equals(caller)
                || "com.jesse205.aidelua2.clone511".equals(caller);
    }

    private void runLua() {
        if (luaPath == null || luaPath.isEmpty()) {
            showErrorAndExit("文件路径为空");
            return;
        }
        File file = new File(luaPath);
        if (!file.exists()) {
            showErrorAndExit("文件不存在: " + luaPath);
            return;
        }
        if (!file.canRead()) {
            requestStoragePermission();
            return;
        }
        Intent newIntent = new Intent(this, LuaActivity.class);
        newIntent.putExtra("arg", arg);
        newIntent.putExtra("name", name);
        newIntent.putExtra("luaPath", luaPath);
        newIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_DOCUMENT);
        newIntent.addFlags(Intent.FLAG_ACTIVITY_MULTIPLE_TASK);
        newIntent.addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION);
        startActivity(newIntent);
        finishAndRemoveTask();
    }

    private void requestStoragePermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (!Environment.isExternalStorageManager()) {
                showManageStorageDialog();
            } else {
                showErrorAndExit("文件无法读取，请检查文件是否损坏");
            }
        } else if (checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE)
                != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.READ_EXTERNAL_STORAGE}, REQUEST_CODE_READ_STORAGE);
        } else {
            showErrorAndExit("文件无法读取，请检查文件是否损坏");
        }
    }

    private void showManageStorageDialog() {
        new MaterialAlertDialogBuilder(this)
                .setTitle("需要存储权限")
                .setMessage("调试Lua需要「管理全部文件」权限，请点击「去授权」并手动开启权限")
                .setPositiveButton("去授权", (d, w) -> {
                    Intent intent = new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION);
                    intent.setData(Uri.parse("package:" + getPackageName()));
                    startActivityForResult(intent, REQUEST_CODE_MANAGE_STORAGE);
                })
                .setNegativeButton("取消", (d, w) -> showErrorAndExit("未获得存储权限，无法调试Lua"))
                .setCancelable(false)
                .show();
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQUEST_CODE_READ_STORAGE) {
            if (grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) runLua();
            else showErrorAndExit("未获得存储权限，无法调试Lua");
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQUEST_CODE_MANAGE_STORAGE && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (Environment.isExternalStorageManager()) runLua();
            else showErrorAndExit("未获得「管理全部文件」权限，无法调试Lua");
        }
    }

    private void showErrorAndExit(String msg) {
        Toast.makeText(this, msg, Toast.LENGTH_LONG).show();
        new MaterialAlertDialogBuilder(this)
                .setTitle("无法调试Lua")
                .setMessage(msg)
                .setPositiveButton("确认", (d, w) -> finish())
                .setCancelable(false)
                .show();
    }
}
