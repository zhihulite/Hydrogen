package io.github.zhihulite.hydrogen.history;

import android.content.Context;

import org.jspecify.annotations.NonNull;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 内容浏览历史：id + 标题 + 预览 + 类型，结构化存储。 */
@SuppressWarnings("unused")
public final class HistoryManager {

    private static final int MAX_SIZE = 100;
    private static final int PREVIEW_MAX = 100;
    private static final String PREFS_NAME = "history_prefs";
    private static final String KEY_DATA = "records";

    private final Store store = new Store();

    private static final String[][] TYPE_CONFIG = {
            {"answer", "回答"},
            {"pin", "想法"},
            {"article", "文章"},
            {"question", "问题"},
            {"people", "用户"},
            {"zvideo", "视频"},
            {"roundtable", "圆桌"},
            {"special", "专题"},
            {"collection", "收藏"},
            {"column", "专栏"},
            {"podcast_channel", "播客频道"},
            {"podcast_episode", "播客单集"},
    };
    private static final Map<String, String> TYPE_TO_STORAGE = new HashMap<>();
    private static final Map<String, String> STORAGE_TO_TYPE = new HashMap<>();

    static {
        for (String[] pair : TYPE_CONFIG) {
            TYPE_TO_STORAGE.put(pair[0], pair[1]);
            STORAGE_TO_TYPE.put(pair[1], pair[0]);
        }
    }

    private HistoryManager() {
    }

    private static final class Holder {
        static final HistoryManager INSTANCE = new HistoryManager();
    }

    public static HistoryManager getInstance() {
        return Holder.INSTANCE;
    }

    public void init(Context ctx) {
        store.init(ctx);
    }

    public void release() {
        store.release();
    }

    public void add(String id, String title, String preview, String type) {
        store.put(new Item(id, title, preview, type, System.currentTimeMillis()));
    }

    public void remove(String id, String type) {
        store.remove(type + ":" + id);
    }

    public List<Item> getRecentFirst() {
        return store.recentFirst();
    }

    public List<Item> getOldestFirst() {
        return store.oldestFirst();
    }

    public void clearAll() {
        store.clear();
    }

    public int size() {
        return store.size();
    }

    public List<Item> search(String keyword) {
        if (keyword == null || keyword.isEmpty()) return getRecentFirst();
        String kw = keyword.toLowerCase();
        return store.search(item -> item.title.toLowerCase().contains(kw)
                || (item.preview != null && item.preview.toLowerCase().contains(kw)));
    }

    public List<Item> filterByType(String type) {
        return store.search(item -> type.equals(item.type));
    }

    public static String truncatePreview(String preview) {
        if (preview == null) return "";
        if (preview.length() <= PREVIEW_MAX) return preview;
        return preview.substring(0, PREVIEW_MAX);
    }

    public static String toStorageType(String type) {
        return TYPE_TO_STORAGE.get(type);
    }

    public static String toStandardType(String storageType) {
        return STORAGE_TO_TYPE.get(storageType);
    }

    public static boolean isKnownType(String type) {
        return type != null && TYPE_TO_STORAGE.containsKey(type);
    }

    public static String toServerType(String type) {
        if (!TYPE_TO_STORAGE.containsKey(type)) return null;
        return "people".equals(type) ? "profile" : type;
    }

    private static final class Store extends HistoryStore<Item> {
        Store() {
            super(PREFS_NAME, KEY_DATA, MAX_SIZE, 500);
        }

        @Override
        Item fromJson(JSONObject json) {
            try {
                return new Item(
                        json.optString("id"),
                        json.optString("title"),
                        json.optString("preview", null),
                        json.optString("type"),
                        json.optLong("time", System.currentTimeMillis()));
            } catch (Exception ignored) {
                return null;
            }
        }

        @Override
        String keyOf(Item item) {
            return item.type + ":" + item.id;
        }
    }

    @SuppressWarnings("unused")
    public static class Item extends HistoryStore.Entry {
        public final String id;
        public final String title;
        public final String preview;
        public final String type;

        public Item(String id, String title, String preview, String type, long timestamp) {
            super(id, timestamp);
            this.id = id;
            this.title = title == null ? "" : title;
            this.preview = preview;
            this.type = type == null ? "" : type;
        }

        @Override
        JSONObject toJson() throws JSONException {
            JSONObject obj = new JSONObject();
            obj.put("id", id);
            obj.put("title", title);
            obj.put("preview", preview);
            obj.put("type", type);
            obj.put("time", timestamp);
            return obj;
        }

        @Override
        public @NonNull String toString() {
            return type + ": " + title + " [" + preview + "] (" + id + ")";
        }
    }
}
