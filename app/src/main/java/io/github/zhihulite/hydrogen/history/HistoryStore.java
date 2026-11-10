package io.github.zhihulite.hydrogen.history;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 结构化历史记录存储。
 *
 * <p>每条记录是一个 {@link Entry} 子类，整表以 JSON 数组写入单个 SharedPreferences 键。
 * 按插入顺序保存，读取后统一转成「最近在前」，超出上限的旧记录自动丢弃。
 *
 * <p>写入延迟合并到主线程，避免连续 add 时反复序列化。
 *
 * @param <E> 记录类型
 */
abstract class HistoryStore<E extends HistoryStore.Entry> {

    /** 可持久化的一条记录。子类实现 {@link #toJson()} 与静态 fromJson。 */
    abstract static class Entry {
        final String id;
        final long timestamp;

        Entry(String id, long timestamp) {
            this.id = id;
            this.timestamp = timestamp;
        }

        abstract JSONObject toJson() throws JSONException;
    }

    private final String prefsName;
    private final String dataKey;
    private final int maxSize;
    private final long saveDelay;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable saveRunnable = this::save;

    /** 最近在前。LinkedHashMap 同时承担去重与顺序。 */
    private final LinkedHashMap<String, E> entries = new LinkedHashMap<>();
    private SharedPreferences prefs;

    HistoryStore(String prefsName, String dataKey, int maxSize, long saveDelay) {
        this.prefsName = prefsName;
        this.dataKey = dataKey;
        this.maxSize = maxSize;
        this.saveDelay = saveDelay;
    }

    /** 由 Manager 在 init 时调用。 */
    final void init(Context context) {
        if (prefs != null) return;
        prefs = context.getApplicationContext().getSharedPreferences(prefsName, Context.MODE_PRIVATE);
        load();
    }

    final void release() {
        handler.removeCallbacks(saveRunnable);
        if (prefs != null) save();
    }

    /** 子类把 JSON 对象还原成记录；返回 null 表示跳过该条。 */
    abstract E fromJson(JSONObject json);

    /** 业务键：同一 key 视为同一条记录，重复添加时刷新内容并前移。 */
    abstract String keyOf(E entry);

    final void put(E entry) {
        String key = keyOf(entry);
        entries.remove(key);
        entries.put(key, entry);
        trim();
        scheduleSave();
    }

    final void remove(String key) {
        if (entries.remove(key) != null) scheduleSave();
    }

    final void clear() {
        entries.clear();
        scheduleSave();
    }

    final List<E> recentFirst() {
        return Collections.unmodifiableList(new ArrayList<>(entries.values()));
    }

    final List<E> oldestFirst() {
        List<E> list = new ArrayList<>(entries.values());
        Collections.reverse(list);
        return Collections.unmodifiableList(list);
    }

    final int size() {
        return entries.size();
    }

    final List<E> search(Matcher<E> matcher) {
        List<E> result = new ArrayList<>();
        for (E entry : entries.values()) {
            if (matcher.matches(entry)) result.add(entry);
        }
        return Collections.unmodifiableList(result);
    }

    /** 过滤条件；用函数式接口避免为每个查询写一套循环。 */
    interface Matcher<T> {
        boolean matches(T entry);
    }

    private void trim() {
        while (entries.size() > maxSize) {
            String oldest = entries.keySet().iterator().next();
            entries.remove(oldest);
        }
    }

    private void load() {
        String raw = prefs.getString(dataKey, null);
        if (raw == null || raw.isEmpty()) return;
        try {
            JSONArray array = new JSONArray(raw);
            // 存储时是「最近在前」，按倒序插入以还原插入顺序
            for (int i = array.length() - 1; i >= 0; i--) {
                JSONObject obj = array.getJSONObject(i);
                E entry = fromJson(obj);
                if (entry != null) entries.put(keyOf(entry), entry);
            }
        } catch (JSONException ignored) {
            // 损坏的旧数据直接丢弃，下次写入覆盖
        }
    }

    private void save() {
        if (prefs == null) return;
        JSONArray array = new JSONArray();
        for (E entry : entries.values()) {
            try {
                array.put(entry.toJson());
            } catch (JSONException ignored) {
                // 单条序列化失败不影响其余记录
            }
        }
        prefs.edit().putString(dataKey, array.toString()).apply();
    }

    private void scheduleSave() {
        handler.removeCallbacks(saveRunnable);
        handler.postDelayed(saveRunnable, saveDelay);
    }
}
