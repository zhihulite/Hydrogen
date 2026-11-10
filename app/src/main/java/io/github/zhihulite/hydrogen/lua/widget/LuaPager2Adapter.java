package io.github.zhihulite.hydrogen.lua.widget;

import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;

/** ViewPager2 页适配器：页视图与标题由 Lua 逐页 add 进来，每页套一层 FrameLayout。 */
public class LuaPager2Adapter extends RecyclerView.Adapter<LuaPager2Adapter.ViewHolder> {

    private static final String DEFAULT_TITLE = "No Title";

    private final List<View> mPages = new CopyOnWriteArrayList<>();
    private final List<String> mTitles = new CopyOnWriteArrayList<>();

    public void add(View view) {
        add(view, DEFAULT_TITLE);
    }

    public void add(View view, String title) {
        mPages.add(view);
        mTitles.add(title != null ? title : DEFAULT_TITLE);
        notifyItemInserted(mPages.size() - 1);
    }

    /** 在 position 处插入一页。 */
    public void add(int position, View view) {
        mPages.add(position, view);
        mTitles.add(position, DEFAULT_TITLE);
        notifyItemInserted(position);
    }

    @NonNull
    @Override
    public ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        FrameLayout container = new FrameLayout(parent.getContext());
        container.setLayoutParams(new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        return new ViewHolder(container);
    }

    @Override
    public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
        FrameLayout container = (FrameLayout) holder.container;
        try {
            View view = mPages.get(position);
            // 避免重复添加同一个 View
            if (container.getChildCount() == 1 && container.getChildAt(0) == view) {
                return;
            }
            container.removeAllViews();
            if (view.getParent() != null) {
                ((ViewGroup) view.getParent()).removeView(view);
            }
            container.addView(view);
        } catch (Exception e) {
            container.removeAllViews();
            TextView errorView = new TextView(container.getContext());
            errorView.setText(String.format("Adapter Error: %s", e.getMessage()));
            errorView.setTextColor(0xFFFF0000);
            container.addView(errorView);
        }
    }

    @Override
    public int getItemCount() {
        return mPages.size();
    }

    public static class ViewHolder extends RecyclerView.ViewHolder {
        public final View container;

        public ViewHolder(@NonNull View itemView) {
            super(itemView);
            this.container = itemView;
        }
    }
}
