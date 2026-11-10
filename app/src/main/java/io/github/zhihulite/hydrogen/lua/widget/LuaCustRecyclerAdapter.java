package io.github.zhihulite.hydrogen.lua.widget;

import android.view.View;
import android.view.ViewGroup;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.textview.MaterialTextView;

import io.github.zhihulite.hydrogen.R;
import io.github.zhihulite.hydrogen.lua.LuaActivity;

import org.luajvm.core.LuaTable;

import java.util.Objects;

/** 自定义 RecyclerView 适配器：条目的创建、绑定、计数全部委托给 Lua 侧的 Creator。 */
public class LuaCustRecyclerAdapter extends RecyclerView.Adapter<LuaCustRecyclerAdapter.LuaCustRecyclerHolder> {

    private final LuaActivity mActivity;
    private final Creator mAdapterCreator;

    public LuaCustRecyclerAdapter(LuaActivity activity, Creator adapterCreator) {
        mActivity = activity;
        mAdapterCreator = adapterCreator;
    }

    @Override
    public int getItemCount() {
        try {
            return mAdapterCreator.getItemCount();
        } catch (Exception e) {
            mActivity.sendError("RecyclerAdapter: getItemCount", e);
            return 0;
        }
    }

    @Override
    public int getItemViewType(int position) {
        try {
            return (int) mAdapterCreator.getItemViewType(position);
        } catch (Exception e) {
            mActivity.sendError("RecyclerAdapter: getItemViewType", e);
            return -1;
        }
    }

    @Override
    public void onBindViewHolder(@NonNull LuaCustRecyclerHolder holder, int position) {
        try {
            mAdapterCreator.onBindViewHolder(holder, position);
        } catch (Exception e) {
            mActivity.sendError("RecyclerAdapter: onBindViewHolder", e);
        }
    }

    @NonNull
    @Override
    public LuaCustRecyclerHolder onCreateViewHolder(@NonNull ViewGroup viewGroup, int viewType) {
        try {
            return Objects.requireNonNull(mAdapterCreator.onCreateViewHolder(viewGroup, viewType),
                    "onCreateViewHolder returned null");
        } catch (Exception e) {
            mActivity.sendError("RecyclerAdapter: onCreateViewHolder", e);
            MaterialTextView errorView = new MaterialTextView(mActivity);
            errorView.setText(errorView.getContext().getString(R.string.lua_adapter_error, e.getMessage()));
            errorView.setPadding(16, 16, 16, 16);
            errorView.setTextColor(0xFFFF0000);
            return new LuaCustRecyclerHolder(errorView);
        }
    }

    @Override
    public void onViewRecycled(@NonNull LuaCustRecyclerHolder holder) {
        try {
            mAdapterCreator.onViewRecycled(holder);
        } catch (Exception e) {
            mActivity.sendError("RecyclerAdapter: onViewRecycled", e);
        }
    }

    // Lua 侧经 luajava.createProxy 实现的回调面
    public interface Creator {
        int getItemCount();

        long getItemViewType(int position);

        void onBindViewHolder(LuaCustRecyclerHolder viewHolder, int position);

        LuaCustRecyclerHolder onCreateViewHolder(ViewGroup viewGroup, int viewType);

        void onViewRecycled(LuaCustRecyclerHolder viewHolder);
    }

    public static class LuaCustRecyclerHolder extends RecyclerView.ViewHolder {
        public LuaTable views = null;

        public LuaCustRecyclerHolder(@NonNull View itemView) {
            super(itemView);
        }
    }
}
