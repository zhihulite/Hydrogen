package io.github.zhihulite.hydrogen.lua.widget;

import android.view.View;
import android.view.ViewGroup;

import androidx.annotation.NonNull;
import androidx.viewpager.widget.PagerAdapter;

import java.util.ArrayList;
import java.util.List;

/** ViewPager 页适配器：页视图与标题由 Lua 逐页 add 进来。 */
public final class LuaPagerAdapter extends PagerAdapter {

    private static final String DEFAULT_TITLE = "No Title";

    private final List<View> mPages = new ArrayList<>();
    private final List<String> mTitles = new ArrayList<>();

    public void add(View view) {
        add(view, DEFAULT_TITLE);
    }

    public void add(View view, String title) {
        mPages.add(view);
        mTitles.add(title != null ? title : DEFAULT_TITLE);
        notifyDataSetChanged();
    }

    @Override
    public int getCount() {
        return mPages.size();
    }

    @Override
    public boolean isViewFromObject(@NonNull View view, @NonNull Object object) {
        return view == object;
    }

    @NonNull
    @Override
    public Object instantiateItem(@NonNull ViewGroup container, int position) {
        View view = mPages.get(position);
        if (view.getParent() instanceof ViewGroup parent) {
            parent.removeView(view);
        }
        container.addView(view);
        return view;
    }

    @Override
    public void destroyItem(@NonNull ViewGroup container, int position, @NonNull Object object) {
        container.removeView((View) object);
    }

    @Override
    public CharSequence getPageTitle(int position) {
        return position >= 0 && position < mTitles.size() ? mTitles.get(position) : DEFAULT_TITLE;
    }
}
