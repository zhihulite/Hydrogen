package io.github.zhihulite.hydrogen.lua.widget;

import android.view.View;
import android.view.ViewGroup;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.listitem.ListItemLayout;
import com.google.android.material.listitem.ListItemViewHolder;
import com.google.android.material.textview.MaterialTextView;

import io.github.zhihulite.hydrogen.R;
import io.github.zhihulite.hydrogen.lua.LuaActivity;

import org.luajvm.core.LuaTable;

import java.util.Objects;

/** Material 列表条目适配器：条目的创建、绑定、计数全部委托给 Lua 侧的 Creator。 */
public class LuaListItemAdapter extends RecyclerView.Adapter<LuaListItemAdapter.LuaListItemHolder> {

    private final LuaActivity mActivity;
    private final Creator mAdapterCreator;

    public LuaListItemAdapter(LuaActivity activity, Creator adapterCreator) {
        mActivity = activity;
        mAdapterCreator = adapterCreator;
    }

    @Override
    public int getItemCount() {
        try {
            return mAdapterCreator.getItemCount();
        } catch (Exception e) {
            mActivity.sendError("ListItemAdapter: getItemCount", e);
            return 0;
        }
    }

    @Override
    public int getItemViewType(int position) {
        try {
            return (int) mAdapterCreator.getItemViewType(position);
        } catch (Exception e) {
            mActivity.sendError("ListItemAdapter: getItemViewType", e);
            return -1;
        }
    }

    @Override
    public void onBindViewHolder(@NonNull LuaListItemHolder holder, int position) {
        try {
            mAdapterCreator.onBindViewHolder(holder, position);
        } catch (Exception e) {
            mActivity.sendError("ListItemAdapter: onBindViewHolder", e);
        }
    }

    @NonNull
    @Override
    public LuaListItemHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        try {
            return Objects.requireNonNull(mAdapterCreator.onCreateViewHolder(parent, viewType));
        } catch (Exception e) {
            mActivity.sendError("ListItemAdapter: onCreateViewHolder", e);
            ListItemLayout errorLayout = new ListItemLayout(mActivity);
            MaterialTextView errorView = new MaterialTextView(mActivity);
            errorView.setText(errorView.getContext().getString(R.string.lua_adapter_error, e.getMessage()));
            errorView.setPadding(16, 16, 16, 16);
            errorView.setTextColor(0xFFFF0000);
            errorView.setDuplicateParentStateEnabled(true);
            errorLayout.addView(errorView, new ViewGroup.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
            return new LuaListItemHolder(errorLayout);
        }
    }

    @Override
    public void onViewRecycled(@NonNull LuaListItemHolder holder) {
        try {
            mAdapterCreator.onViewRecycled(holder);
        } catch (Exception e) {
            mActivity.sendError("ListItemAdapter: onViewRecycled", e);
        }
    }

    // Lua 侧经 luajava.createProxy 实现的回调面
    public interface Creator {
        int getItemCount();

        long getItemViewType(int position);

        void onBindViewHolder(LuaListItemHolder holder, int position);

        LuaListItemHolder onCreateViewHolder(ViewGroup parent, int viewType);

        void onViewRecycled(LuaListItemHolder holder);
    }

    public static class LuaListItemHolder extends ListItemViewHolder {
        public LuaTable views = null;

        public LuaListItemHolder(@NonNull View itemView) {
            super(itemView);
        }
    }
}
