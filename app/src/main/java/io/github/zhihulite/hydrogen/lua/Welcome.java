package io.github.zhihulite.hydrogen.lua;

import android.annotation.SuppressLint;
import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;

import androidx.appcompat.app.AppCompatActivity;

import com.google.android.material.textview.MaterialTextView;

/**
 * 启动页：显示欢迎视图，等 assets 解包完成后进入目标 Activity。
*/
public abstract class Welcome extends AppCompatActivity {

    /** 启动流程结束后进入的 Activity。 */
    protected abstract Class<?> getTargetActivity();

    /** 欢迎页视图。 */
    protected View createContentView() {
        var text = new MaterialTextView(this);
        text.setText("Powered by LuaJVM");
        text.setTextColor(0xff888888);
        text.setGravity(Gravity.TOP);
        return text;
    }

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(createContentView());

        LuaApplication app = (LuaApplication) getApplication();
        if (app.isAssetsReady()) {
            enterTarget();
            return;
        }
        // 等 assets 解包完成再进主界面，期间欢迎页保持可见
        new Thread(() -> {
            app.awaitAssets();
            runOnUiThread(() -> {
                if (!isDestroyed()) enterTarget();
            });
        }, "welcome-wait").start();
    }

    @SuppressLint("UnsafeIntentLaunch")
    private void enterTarget() {
        startActivity(new Intent(this, getTargetActivity()));
        finish();
    }
}
