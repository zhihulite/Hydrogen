package io.github.zhihulite.hydrogen;

import android.content.Context;
import android.content.res.Configuration;
import android.graphics.drawable.ColorDrawable;
import android.os.Bundle;
import android.util.Log;

import androidx.core.splashscreen.SplashScreen;

import com.google.android.material.color.MaterialColors;

public class LuaActivity extends io.github.zhihulite.hydrogen.lua.LuaActivity {

    private static final String TAG = "LuaActivity";
    private static final float DEFAULT_FONT_SIZE = 20.0f;

    private Context originalContext = null;

    @SuppressWarnings("unused")
    public Context getOriginalContext() {
        return originalContext;
    }

    @Override
    protected void attachBaseContext(Context base) {
        originalContext = base;
        super.attachBaseContext(applyFontScale(base));
    }

    // 全局字体缩放：font_size / 20 换算 Configuration.fontScale
    private Context applyFontScale(Context base) {
        Object fontSizeObj = getSharedData("font_size");
        String fontSizeStr = (fontSizeObj instanceof String) ? (String) fontSizeObj : String.valueOf(DEFAULT_FONT_SIZE);

        try {
            float fontScale = Float.parseFloat(fontSizeStr) / DEFAULT_FONT_SIZE;
            Configuration config = new Configuration(base.getResources().getConfiguration());
            config.fontScale = fontScale;
            return base.createConfigurationContext(config);
        } catch (NumberFormatException e) {
            Log.w(TAG, "Invalid font size format: " + fontSizeStr, e);
            return base;
        }
    }

    @Override
    public void onCreate(Bundle savedInstanceState) {
        SplashScreen.installSplashScreen(this);
        super.onCreate(savedInstanceState);
    }

    // 脚本页由本类（standard 启动模式）承载
    @Override
    protected Class<?> getScriptHostClass() {
        return LuaActivity.class;
    }

    @Override
    protected void applyDefaultView() {
        super.applyDefaultView();
        getWindow().setBackgroundDrawable(new ColorDrawable(
                MaterialColors.getColor(this, android.R.attr.colorBackground, 0xFF14151A)));
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        originalContext = null;
    }
}
