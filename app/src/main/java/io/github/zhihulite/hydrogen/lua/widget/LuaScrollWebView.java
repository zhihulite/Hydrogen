package io.github.zhihulite.hydrogen.lua.widget;

import android.annotation.SuppressLint;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewParent;
import android.webkit.WebView;

import io.github.zhihulite.hydrogen.lua.LuaActivity;

/**
 * 把自身滚动上报为嵌套滚动的 WebView，供 CoordinatorLayout 中随滚动隐藏的悬浮栏等 Behavior 响应。
 * 滚动由 WebView 自己完成，这里只转发竖向滚动增量。
*/
@SuppressLint("ViewConstructor")
@SuppressWarnings("unused")
public class LuaScrollWebView extends LuaWebView {

    /** 手势结束后相邻两次惯性滚动上报的最大间隔，超过即结束本次嵌套滚动。 */
    private static final long SCROLL_IDLE_MS = 150;

    private final int[] mScrollOffset = new int[2];
    private final Runnable mEndScroll = () -> {
        mIsScrolling = false;
        stopNestedScroll();
    };

    private boolean mIsTouching;
    private boolean mIsScrolling;

    public LuaScrollWebView(LuaActivity activity) {
        super(activity);
        setOverScrollMode(WebView.OVER_SCROLL_NEVER);
        setNestedScrollingEnabled(true);
    }

    @Override
    public boolean dispatchTouchEvent(MotionEvent event) {
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN -> {
                mIsTouching = true;
                mIsScrolling = true;
                startNestedScroll(View.SCROLL_AXIS_VERTICAL);
            }
            case MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                mIsTouching = false;
                // 惯性滚动的第一帧到来时重新发起嵌套滚动
                stopNestedScroll();
                scheduleEndScroll();
            }
        }
        return super.dispatchTouchEvent(event);
    }

    @Override
    protected void onScrollChanged(int l, int t, int oldl, int oldt) {
        super.onScrollChanged(l, t, oldl, oldt);
        final int dy = t - oldt;
        if (dy == 0 || !mIsScrolling) return;
        if (mIsTouching) {
            // WebView 已在竖向滚动，父容器不再接管这次手势
            final ViewParent parent = getParent();
            if (parent != null) parent.requestDisallowInterceptTouchEvent(true);
        }
        if (!hasNestedScrollingParent()) startNestedScroll(View.SCROLL_AXIS_VERTICAL);
        dispatchNestedScroll(0, dy, 0, 0, mScrollOffset);
        scheduleEndScroll();
    }

    private void scheduleEndScroll() {
        removeCallbacks(mEndScroll);
        postDelayed(mEndScroll, SCROLL_IDLE_MS);
    }
}
