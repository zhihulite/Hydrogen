package io.github.zhihulite.hydrogen.history;

import android.content.Context;

import org.jspecify.annotations.NonNull;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.List;
import java.util.UUID;

/** 搜索历史：按词去重，结构化存储。 */
@SuppressWarnings("unused")
public final class SearchHistoryManager {

    private static final int MAX_SIZE = 100;
    private static final String PREFS_NAME = "search_history";
    private static final String KEY_DATA = "records";

    private final Store store = new Store();

    private SearchHistoryManager() {
    }

    private static final class Holder {
        static final SearchHistoryManager INSTANCE = new SearchHistoryManager();
    }

    public static SearchHistoryManager getInstance() {
        return Holder.INSTANCE;
    }

    public void init(Context ctx) {
        store.init(ctx);
    }

    public void release() {
        store.release();
    }

    public void add(String value) {
        if (value == null || value.trim().isEmpty()) return;
        String trimmed = value.trim();
        for (Item item : store.recentFirst()) {
            if (trimmed.equals(item.value)) {
                store.remove(item.id);
                break;
            }
        }
        store.put(new Item(UUID.randomUUID().toString(), trimmed, System.currentTimeMillis()));
    }

    public void remove(String id) {
        store.remove(id);
    }

    public List<Item> getRecentFirst() {
        return store.recentFirst();
    }

    public List<Item> getOldestFirst() {
        return store.oldestFirst();
    }

    public List<Item> search(String keyword) {
        if (keyword == null || keyword.isEmpty()) return getRecentFirst();
        String kw = keyword.toLowerCase();
        return store.search(item -> item.value.toLowerCase().contains(kw));
    }

    public List<Item> getRecent(int limit) {
        List<Item> all = store.recentFirst();
        return all.subList(0, Math.max(0, Math.min(limit, all.size())));
    }

    public int size() {
        return store.size();
    }

    public void clearAll() {
        store.clear();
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
                        json.optString("value"),
                        json.optLong("time", System.currentTimeMillis()));
            } catch (Exception ignored) {
                return null;
            }
        }

        @Override
        String keyOf(Item item) {
            return item.id;
        }
    }

    @SuppressWarnings("unused")
    public static class Item extends HistoryStore.Entry {
        public final String id;
        public final String value;

        public Item(String id, String value, long timestamp) {
            super(id, timestamp);
            this.id = id;
            this.value = value;
        }

        @Override
        JSONObject toJson() throws JSONException {
            JSONObject obj = new JSONObject();
            obj.put("id", id);
            obj.put("value", value);
            obj.put("time", timestamp);
            return obj;
        }

        @Override
        public @NonNull String toString() {
            return value;
        }
    }
}
