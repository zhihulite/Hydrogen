// 实现参考：https://blog.csdn.net/weixin_36222137/article/details/53411029
package io.github.zhihulite.hydrogen.view;

import android.content.Context;
import android.util.AttributeSet;
import android.view.MotionEvent;
import android.view.ViewParent;

import androidx.viewpager.widget.ViewPager;

@SuppressWarnings("unused")
public class CustomViewPager extends ViewPager {

    private float startX;
    private float startY;

    public CustomViewPager(Context context) {
        super(context);
    }

    public CustomViewPager(Context context, AttributeSet attrs) {
        super(context, attrs);
    }

    @Override
    public boolean dispatchTouchEvent(MotionEvent ev) {
        ViewParent parent = getParent();
        if (parent == null) return super.dispatchTouchEvent(ev);
        switch (ev.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                // 按下时禁止父容器拦截，让事件先给 ViewPager
                parent.requestDisallowInterceptTouchEvent(true);
                startX = ev.getX();
                startY = ev.getY();
                break;

            case MotionEvent.ACTION_MOVE:
                float distanceX = ev.getX() - startX;
                float distanceY = ev.getY() - startY;
                // 只有第一页右滑（拉出抽屉）放行父容器，其余情况都由 ViewPager 或子 View 处理
                boolean openDrawer = getCurrentItem() == 0
                        && distanceX > 0 && Math.abs(distanceX) > Math.abs(distanceY);
                parent.requestDisallowInterceptTouchEvent(!openDrawer);
                break;
        }
        return super.dispatchTouchEvent(ev);
    }
}
