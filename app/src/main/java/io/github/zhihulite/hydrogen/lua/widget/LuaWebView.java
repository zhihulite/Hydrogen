package io.github.zhihulite.hydrogen.lua.widget;

import android.annotation.SuppressLint;
import android.content.Context;
import android.graphics.Bitmap;
import android.net.Uri;
import android.net.http.SslError;
import android.os.Build;
import android.os.Message;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.ConsoleMessage;
import android.webkit.GeolocationPermissions;
import android.webkit.HttpAuthHandler;
import android.webkit.JavascriptInterface;
import android.webkit.JsPromptResult;
import android.webkit.JsResult;
import android.webkit.PermissionRequest;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.SslErrorHandler;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebChromeClient.CustomViewCallback;
import android.webkit.WebChromeClient.FileChooserParams;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import androidx.annotation.RequiresApi;

import io.github.zhihulite.hydrogen.lua.LuaActivity;

/**
 * 提供 JS 桥与生命周期清理。Lua 可经 Creator 委托自定义 WebView 回调。
*/
@SuppressLint("ViewConstructor")
public class LuaWebView extends WebView {

    private boolean mIsGced;

    public LuaWebView(Context context) {
        super(context);
        super.setWebViewClient(new DefaultClient());
    }

    public LuaWebView(LuaActivity activity) {
        this((Context) activity);
        activity.regGc(this::gc);
    }

    /**
     * 注入单通道业务桥；传 null 只摘不装。
     */
    @SuppressLint("AddJavascriptInterface")
    public void setJsInterface(JsInterface object, String name) {
        removeJavascriptInterface(name);
        if (object != null) {
            addJavascriptInterface(new JsObjectWrapper(object), name);
        }
    }

    public void setWebViewClient(Creator creator) {
        super.setWebViewClient(creator == null ? new DefaultClient() : new ClientAdapter(creator));
    }

    private static final class DefaultClient extends WebViewClient {
        @Override
        @RequiresApi(Build.VERSION_CODES.O)
        public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
            if (view.getParent() instanceof ViewGroup parent) parent.removeView(view);
            view.destroy();
            return true;
        }
    }

    public void setWebChromeClient(ChromeCreator creator) {
        setWebChromeClient(creator == null ? new WebChromeClient() : new ChromeAdapter(creator));
    }

    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        if (keyCode == KeyEvent.KEYCODE_BACK && canGoBack()) {
            goBack();
            return true;
        }
        return super.onKeyDown(keyCode, event);
    }

    public void gc() {
        if (mIsGced) return;
        if (getParent() instanceof ViewGroup parent) parent.removeView(this);
        destroy();
    }

    @Override
    public void destroy() {
        if (mIsGced) return;
        mIsGced = true;
        super.destroy();
    }

    /**
     * 单通道 JS 桥：页面 JS 经 window.<name>.execute(payload) 调宿主。
     */
    public interface JsInterface {
        @JavascriptInterface
        String execute(String payload);
    }

    public interface Creator {
        void doUpdateVisitedHistory(WebView view, String url, boolean isReload);

        void onFormResubmission(WebView view, Message dontResend, Message resend);

        void onLoadResource(WebView view, String url);

        void onPageFinished(WebView view, String url);

        void onPageStarted(WebView view, String url, Bitmap favicon);

        void onReceivedError(WebView view, int errorCode, String description, String failingUrl);

        void onReceivedHttpAuthRequest(WebView view, HttpAuthHandler handler, String host, String realm);

        void onReceivedLoginRequest(WebView view, String realm, String account, String args);

        void onReceivedSslError(WebView view, SslErrorHandler handler, SslError error);

        void onScaleChanged(WebView view, float oldScale, float newScale);

        void onUnhandledKeyEvent(WebView view, KeyEvent event);

        WebResourceResponse shouldInterceptRequest(WebView view, String url);

        boolean shouldOverrideKeyEvent(WebView view, KeyEvent event);

        boolean shouldOverrideUrlLoading(WebView view, String url);

        // 渲染进程崩溃回调 (Android O+)
        @RequiresApi(api = Build.VERSION_CODES.O)
        boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail);
    }

    public interface ChromeCreator {
        void onProgressChanged(WebView view, int newProgress);

        void onReceivedTitle(WebView view, String title);

        void onReceivedIcon(WebView view, Bitmap icon);

        void onReceivedTouchIconUrl(WebView view, String url, boolean precomposed);

        void onShowCustomView(View view, CustomViewCallback callback);

        void onShowCustomView(View view, int requestedOrientation, CustomViewCallback callback);

        void onHideCustomView();

        boolean onCreateWindow(WebView view, boolean isDialog, boolean isUserGesture, Message resultMsg);

        void onRequestFocus(WebView view);

        void onCloseWindow(WebView window);

        boolean onJsAlert(WebView view, String url, String message, JsResult result);

        boolean onJsConfirm(WebView view, String url, String message, JsResult result);

        boolean onJsPrompt(WebView view, String url, String message, String defaultValue, JsPromptResult result);

        boolean onJsBeforeUnload(WebView view, String url, String message, JsResult result);

        void onGeolocationPermissionsShowPrompt(String origin, GeolocationPermissions.Callback callback);

        void onGeolocationPermissionsHidePrompt();

        void onPermissionRequest(PermissionRequest request);

        void onPermissionRequestCanceled(PermissionRequest request);

        boolean onConsoleMessage(ConsoleMessage consoleMessage);

        Bitmap getDefaultVideoPoster();

        View getVideoLoadingProgressView();

        void getVisitedHistory(ValueCallback<String[]> callback);

        boolean onShowFileChooser(WebView webView, ValueCallback<Uri[]> filePathCallback, FileChooserParams fileChooserParams);
    }

    public static class ClientAdapter extends WebViewClient {
        private final Creator creator;

        public ClientAdapter(Creator creator) {
            this.creator = creator;
        }

        @Override
        public void doUpdateVisitedHistory(WebView view, String url, boolean isReload) {
            creator.doUpdateVisitedHistory(view, url, isReload);
        }

        @Override
        public void onFormResubmission(WebView view, Message dontResend, Message resend) {
            creator.onFormResubmission(view, dontResend, resend);
        }

        @Override
        public void onLoadResource(WebView view, String url) {
            creator.onLoadResource(view, url);
        }

        @Override
        public void onPageFinished(WebView view, String url) {
            creator.onPageFinished(view, url);
        }

        @Override
        public void onPageStarted(WebView view, String url, Bitmap favicon) {
            creator.onPageStarted(view, url, favicon);
        }

        @Override
        public void onReceivedError(WebView view, int errorCode, String description, String failingUrl) {
            creator.onReceivedError(view, errorCode, description, failingUrl);
        }

        @Override
        public void onReceivedHttpAuthRequest(WebView view, HttpAuthHandler handler, String host, String realm) {
            creator.onReceivedHttpAuthRequest(view, handler, host, realm);
        }

        @Override
        public void onReceivedLoginRequest(WebView view, String realm, String account, String args) {
            creator.onReceivedLoginRequest(view, realm, account, args);
        }

        @Override
        public void onReceivedSslError(WebView view, SslErrorHandler handler, SslError error) {
            creator.onReceivedSslError(view, handler, error);
        }

        @Override
        public void onScaleChanged(WebView view, float oldScale, float newScale) {
            creator.onScaleChanged(view, oldScale, newScale);
        }

        @Override
        public void onUnhandledKeyEvent(WebView view, KeyEvent event) {
            creator.onUnhandledKeyEvent(view, event);
        }

        @Override
        public WebResourceResponse shouldInterceptRequest(WebView view, String url) {
            return creator.shouldInterceptRequest(view, url);
        }

        @Override
        public boolean shouldOverrideKeyEvent(WebView view, KeyEvent event) {
            return creator.shouldOverrideKeyEvent(view, event);
        }

        @Override
        public boolean shouldOverrideUrlLoading(WebView view, String url) {
            return creator.shouldOverrideUrlLoading(view, url);
        }

        @RequiresApi(api = Build.VERSION_CODES.O)
        @Override
        public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
            return creator.onRenderProcessGone(view, detail);
        }
    }

    public static class ChromeAdapter extends WebChromeClient {
        private final ChromeCreator creator;

        public ChromeAdapter(ChromeCreator creator) {
            this.creator = creator;
        }

        @Override
        public void onProgressChanged(WebView view, int newProgress) {
            creator.onProgressChanged(view, newProgress);
        }

        @Override
        public void onReceivedTitle(WebView view, String title) {
            creator.onReceivedTitle(view, title);
        }

        @Override
        public void onReceivedIcon(WebView view, Bitmap icon) {
            creator.onReceivedIcon(view, icon);
        }

        @Override
        public void onReceivedTouchIconUrl(WebView view, String url, boolean precomposed) {
            creator.onReceivedTouchIconUrl(view, url, precomposed);
        }

        @Override
        public void onShowCustomView(View view, CustomViewCallback callback) {
            creator.onShowCustomView(view, callback);
        }

        @Override
        public void onShowCustomView(View view, int requestedOrientation, CustomViewCallback callback) {
            creator.onShowCustomView(view, requestedOrientation, callback);
        }

        @Override
        public void onHideCustomView() {
            creator.onHideCustomView();
        }

        @Override
        public boolean onCreateWindow(WebView view, boolean isDialog, boolean isUserGesture, Message resultMsg) {
            return creator.onCreateWindow(view, isDialog, isUserGesture, resultMsg);
        }

        @Override
        public void onRequestFocus(WebView view) {
            creator.onRequestFocus(view);
        }

        @Override
        public void onCloseWindow(WebView window) {
            creator.onCloseWindow(window);
        }

        @Override
        public boolean onJsAlert(WebView view, String url, String message, JsResult result) {
            return creator.onJsAlert(view, url, message, result);
        }

        @Override
        public boolean onJsConfirm(WebView view, String url, String message, JsResult result) {
            return creator.onJsConfirm(view, url, message, result);
        }

        @Override
        public boolean onJsPrompt(WebView view, String url, String message, String defaultValue, JsPromptResult result) {
            return creator.onJsPrompt(view, url, message, defaultValue, result);
        }

        @Override
        public boolean onJsBeforeUnload(WebView view, String url, String message, JsResult result) {
            return creator.onJsBeforeUnload(view, url, message, result);
        }

        @Override
        public void onGeolocationPermissionsShowPrompt(String origin, GeolocationPermissions.Callback callback) {
            creator.onGeolocationPermissionsShowPrompt(origin, callback);
        }

        @Override
        public void onGeolocationPermissionsHidePrompt() {
            creator.onGeolocationPermissionsHidePrompt();
        }

        @Override
        public void onPermissionRequest(PermissionRequest request) {
            creator.onPermissionRequest(request);
        }

        @Override
        public void onPermissionRequestCanceled(PermissionRequest request) {
            creator.onPermissionRequestCanceled(request);
        }

        @Override
        public boolean onConsoleMessage(ConsoleMessage consoleMessage) {
            return creator.onConsoleMessage(consoleMessage);
        }

        @Override
        public Bitmap getDefaultVideoPoster() {
            return creator.getDefaultVideoPoster();
        }

        @Override
        public View getVideoLoadingProgressView() {
            return creator.getVideoLoadingProgressView();
        }

        @Override
        public void getVisitedHistory(ValueCallback<String[]> callback) {
            creator.getVisitedHistory(callback);
        }

        @Override
        public boolean onShowFileChooser(WebView webView, ValueCallback<Uri[]> filePathCallback, FileChooserParams fileChooserParams) {
            return creator.onShowFileChooser(webView, filePathCallback, fileChooserParams);
        }
    }

    /** 真正注入给 WebView 的对象。 */
    private record JsObjectWrapper(JsInterface jsInterface) {
        @JavascriptInterface
        public String execute(String payload) {
            String result = jsInterface.execute(payload);
            return result != null ? result : "";
        }
    }
}
