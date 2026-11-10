package io.github.zhihulite.hydrogen.lua.widget;

import android.annotation.SuppressLint;
import android.content.Context;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.os.Looper;
import android.text.TextUtils;
import android.util.AttributeSet;
import android.util.DisplayMetrics;
import android.util.TypedValue;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.RelativeLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.appcompat.view.ContextThemeWrapper;
import androidx.coordinatorlayout.widget.CoordinatorLayout;

import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;
import io.github.zhihulite.hydrogen.lua.LuaActivity;
import com.bumptech.glide.Glide;
import com.bumptech.glide.request.RequestOptions;
import com.bumptech.glide.request.target.CustomTarget;
import com.bumptech.glide.signature.ObjectKey;
import com.bumptech.glide.request.transition.Transition;
import com.google.android.material.appbar.AppBarLayout;
import com.google.android.material.behavior.HideBottomViewOnScrollBehavior;
import com.google.android.material.behavior.HideViewOnScrollBehavior;
import com.google.android.material.bottomsheet.BottomSheetBehavior;
import com.google.android.material.search.SearchBar;
import com.google.android.material.sidesheet.SideSheetBehavior;
import com.google.android.material.transformation.FabTransformationScrimBehavior;
import com.google.android.material.transformation.FabTransformationSheetBehavior;

import org.luajvm.bind.Coercion;
import org.luajvm.bind.JavaCall;
import org.luajvm.bind.JavaObject;
import org.luajvm.core.LuaError;
import org.luajvm.core.LuaErrors;
import org.luajvm.core.LuaFunction;
import org.luajvm.core.LuaTable;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.vm.LuaCall;

import java.io.File;
import java.lang.reflect.Constructor;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.WeakHashMap;
import java.util.Map;
import java.util.Objects;

import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Pattern;

/**
 * 运行时 Lua 布局加载器，将 Lua 表解析为 Android View 层次。
*/
public class LuaLayout {

    private static final Map<String, Integer> XML_CONSTANT_MAP;
    private static final Map<String, Integer> SCALE_TYPE_MAP;
    private static final Map<String, Integer> RULE_MAP;
    private static final Map<String, Integer> UNIT_MAP;
    private interface BehaviorFactory { CoordinatorLayout.Behavior<?> create(); }

    private static final Map<String, BehaviorFactory> BEHAVIOR_MAP;
    /** 全局 View ID 映射 */
    private static final Map<String, Integer> ID_MAP = new ConcurrentHashMap<>();
    private static final String[] PADDING_KEYS = {"paddingLeft", "paddingTop", "paddingRight", "paddingBottom"};
    private static final String[] MARGIN_KEYS = {"layout_marginLeft", "layout_marginTop", "layout_marginRight", "layout_marginBottom"};
    private static final LuaValue WRAP_CONTENT = Coercion.toLua(ViewGroup.LayoutParams.WRAP_CONTENT);
    private static final int ID_START = 0x7f000000;
    private static final ImageView.ScaleType[] SCALE_TYPES = ImageView.ScaleType.values();
    private static final Pattern PIPE_PATTERN = Pattern.compile("\\|");

    static {
        XML_CONSTANT_MAP = initValueMap();
        // 下标对齐 ImageView.ScaleType.values() 的枚举序
        SCALE_TYPE_MAP = Map.ofEntries(
                entry("matrix", 0), entry("fitXY", 1), entry("fitStart", 2), entry("fitCenter", 3),
                entry("fitEnd", 4), entry("center", 5), entry("centerCrop", 6), entry("centerInside", 7)
        );
        RULE_MAP = Map.ofEntries(
                entry("layout_above", 2), entry("layout_alignBaseline", 4), entry("layout_alignBottom", 8),
                entry("layout_alignEnd", 19), entry("layout_alignLeft", 5), entry("layout_alignParentBottom", 12),
                entry("layout_alignParentEnd", 21), entry("layout_alignParentLeft", 9), entry("layout_alignParentRight", 11),
                entry("layout_alignParentStart", 20), entry("layout_alignParentTop", 10), entry("layout_alignRight", 7),
                entry("layout_alignStart", 18), entry("layout_alignTop", 6),
                entry("layout_below", 3), entry("layout_centerHorizontal", 14), entry("layout_centerInParent", 13),
                entry("layout_centerVertical", 15), entry("layout_toEndOf", 17), entry("layout_toLeftOf", 0),
                entry("layout_toRightOf", 1), entry("layout_toStartOf", 16)
        );
        UNIT_MAP = Map.of(
                "px", TypedValue.COMPLEX_UNIT_PX, "dp", TypedValue.COMPLEX_UNIT_DIP,
                "sp", TypedValue.COMPLEX_UNIT_SP, "pt", TypedValue.COMPLEX_UNIT_PT,
                "in", TypedValue.COMPLEX_UNIT_IN, "mm", TypedValue.COMPLEX_UNIT_MM
        );
        // Behavior 有状态，每次新建
        BEHAVIOR_MAP = new HashMap<>();
        BEHAVIOR_MAP.put("@string/appbar_scrolling_view_behavior", () -> new AppBarLayout.ScrollingViewBehavior());
        BEHAVIOR_MAP.put("@string/bottom_sheet_behavior", () -> new BottomSheetBehavior<View>());
        BEHAVIOR_MAP.put("@string/side_sheet_behavior", () -> new SideSheetBehavior<View>());
        BEHAVIOR_MAP.put("@string/hide_bottom_view_on_scroll_behavior", () -> new HideBottomViewOnScrollBehavior<View>());
        BEHAVIOR_MAP.put("@string/hide_view_on_scroll_behavior", () -> new HideViewOnScrollBehavior<View>());
        BEHAVIOR_MAP.put("@string/searchbar_scrolling_view_behavior", () -> new SearchBar.ScrollingViewBehavior());
        BEHAVIOR_MAP.put("@string/fab_transformation_scrim_behavior", () -> new FabTransformationScrimBehavior());
        BEHAVIOR_MAP.put("@string/fab_transformation_sheet_behavior", () -> new FabTransformationSheetBehavior());
    }
    private final Context mContext;
    private final LuaActivity mActivity;
    private final DisplayMetrics mDisplayMetrics;
    private final Map<String, LuaValue> mViewMap = new HashMap<>();
    private final LuaValue mContextValue;
    /** 资源引用解析缓存（含未解析到的情况）。 */
    private static final Map<String, ResourceRef> RESOURCE_CACHE =
            Collections.synchronizedMap(new HashMap<>());
    /** 4 参构造器缓存；弱键，不钉住 ClassLoader。 */
    private static final Map<Class<?>, Constructor<?>> CTOR_CACHE =
            Collections.synchronizedMap(new WeakHashMap<>());
    /** 解析值缓存（LRU，键含 metrics 指纹）。 */
    private static final Map<String, Object> PARSE_CACHE =
            Collections.synchronizedMap(new LinkedHashMap<>(64, 0.75f, true) {
                @Override
                protected boolean removeEldestEntry(Map.Entry<String, Object> eldest) {
                    return size() > 128;
                }
            });
    /** 主题属性值缓存 */
    private final Map<String, Object> mThemeCache = new HashMap<>();
    // 全局发号器，与 ID_MAP 配套
    private static final AtomicInteger NEXT_VIEW_ID =
            new AtomicInteger(ID_START);

    /**
     * 本地文件的 Glide 缓存签名（lastModified:length）：覆盖安装后同路径文件被替换，磁盘缓存随之作废。
     */
    private static RequestOptions localSignature(String path) {
        boolean remote = path != null && (path.regionMatches(true, 0, "http://", 0, 7)
                || path.regionMatches(true, 0, "https://", 0, 8));
        if (remote) return new RequestOptions();
        File file = new File(path);
        if (!file.exists()) return new RequestOptions();
        return new RequestOptions().signature(new ObjectKey(file.lastModified() + ":" + file.length()));
    }

    public LuaLayout(LuaActivity activity) {
        mContext = activity;
        mActivity = activity;
        mDisplayMetrics = activity.getResources().getDisplayMetrics();
        mContextValue = Coercion.toLua(activity);
    }

    private static Map.Entry<String, Integer> entry(String key, int value) {
        return Map.entry(key, value);
    }

    private static Map<String, Integer> initValueMap() {
        var map = new HashMap<String, Integer>(128);
        map.put("auto", 0);
        map.put("low", 1);
        map.put("high", 2);
        map.put("yes", 1);
        map.put("no", 2);
        map.put("none", 0);
        map.put("software", 1);
        map.put("hardware", 2);
        map.put("ltr", 0);
        map.put("rtl", 1);
        map.put("inherit", 2);
        map.put("locale", 3);
        map.put("insideOverlay", 0x0);
        map.put("insideInset", 0x01000000);
        map.put("outsideOverlay", 0x02000000);
        map.put("outsideInset", 0x03000000);
        map.put("visible", 0);
        map.put("invisible", 4);
        map.put("gone", 8);
        map.put("wrap_content", -2);
        map.put("fill_parent", -1);
        map.put("match_parent", -1);
        map.put("wrap", -2);
        map.put("fill", -1);
        map.put("match", -1);
        map.put("web", 0x01);
        map.put("email", 0x02);
        map.put("phon", 0x04);
        map.put("map", 0x08);
        map.put("all", 0x0f);
        map.put("vertical", 1);
        map.put("horizontal", 0);
        map.put("axis_clip", 8);
        map.put("axis_pull_after", 4);
        map.put("axis_pull_before", 2);
        map.put("axis_specified", 1);
        map.put("axis_x_shift", 0);
        map.put("axis_y_shift", 4);
        map.put("bottom", 80);
        map.put("center", 17);
        map.put("center_horizontal", 1);
        map.put("center_vertical", 16);
        map.put("clip_horizontal", 8);
        map.put("clip_vertical", 128);
        map.put("display_clip_horizontal", 16777216);
        map.put("display_clip_vertical", 268435456);
        map.put("fill_horizontal", 7);
        map.put("fill_vertical", 112);
        map.put("horizontal_gravity_mask", 7);
        map.put("left", 3);
        map.put("no_gravity", 0);
        map.put("relative_horizontal_gravity_mask", 8388615);
        map.put("relative_layout_direction", 8388608);
        map.put("right", 5);
        map.put("start", 8388611);
        map.put("top", 48);
        map.put("vertical_gravity_mask", 112);
        map.put("end", 8388613);
        map.put("gravity", 1);
        map.put("textStart", 2);
        map.put("textEnd", 3);
        map.put("textCenter", 4);
        map.put("viewStart", 5);
        map.put("viewEnd", 6);
        map.put("text", 0x00000001);
        map.put("textCapCharacters", 0x00001001);
        map.put("textCapWords", 0x00002001);
        map.put("textCapSentences", 0x00004001);
        map.put("textAutoCorrect", 0x00008001);
        map.put("textAutoComplete", 0x00010001);
        map.put("textMultiLine", 0x00020001);
        map.put("textImeMultiLine", 0x00040001);
        map.put("textNoSuggestions", 0x00080001);
        map.put("textUri", 0x00000011);
        map.put("textEmailAddress", 0x00000021);
        map.put("textEmailSubject", 0x00000031);
        map.put("textShortMessage", 0x00000041);
        map.put("textLongMessage", 0x00000051);
        map.put("textPersonName", 0x00000061);
        map.put("textPostalAddress", 0x00000071);
        map.put("textPassword", 0x00000081);
        map.put("textVisiblePassword", 0x00000091);
        map.put("textWebEditText", 0x000000a1);
        map.put("textFilter", 0x000000b1);
        map.put("textPhonetic", 0x000000c1);
        map.put("textWebEmailAddress", 0x000000d1);
        map.put("textWebPassword", 0x000000e1);
        map.put("number", 0x00000002);
        map.put("numberSigned", 0x00001002);
        map.put("numberDecimal", 0x00002002);
        map.put("numberPassword", 0x00000012);
        map.put("phone", 0x00000003);
        map.put("datetime", 0x00000004);
        map.put("date", 0x00000014);
        map.put("time", 0x00000024);
        map.put("normal", 0x00000000);
        map.put("actionUnspecified", 0x00000000);
        map.put("actionNone", 0x00000001);
        map.put("actionGo", 0x00000002);
        map.put("actionSearch", 0x00000003);
        map.put("actionSend", 0x00000004);
        map.put("actionNext", 0x00000005);
        map.put("actionDone", 0x00000006);
        map.put("actionPrevious", 0x00000007);
        map.put("flagNoFullscreen", 0x2000000);
        map.put("flagNavigatePrevious", 0x4000000);
        map.put("flagNavigateNext", 0x8000000);
        map.put("flagNoExtractUi", 0x10000000);
        map.put("flagNoAccessoryAction", 0x20000000);
        map.put("flagNoEnterAction", 0x40000000);
        map.put("flagForceAscii", -0x80000000);
        map.put("noScroll", 0);
        map.put("scroll", 1);
        map.put("exitUntilCollapsed", 2);
        map.put("enterAlways", 4);
        map.put("enterAlwaysCollapsed", 8);
        map.put("snap", 16);
        map.put("snapMargins", 32);
        map.put("pin", 1);
        map.put("parallax", 2);
        return Map.copyOf(map);
    }

    public static int parseColor(String colorStr) {
        if (colorStr == null || colorStr.isEmpty() || colorStr.charAt(0) != '#') return 0;
        long color = parseHexLong(colorStr, 1, colorStr.length());
        if (colorStr.length() <= 7) color |= 0xFF000000L;
        return (int) color;
    }

    private static int tryParseInt(String s, int defaultValue) {
        if (s.isEmpty()) return defaultValue;
        int start = 0;
        boolean negative = false;
        if (s.charAt(0) == '-') {
            negative = true;
            start = 1;
            if (s.length() == 1) return defaultValue;
        }

        int result = 0;
        for (int i = start; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c < '0' || c > '9') return defaultValue;
            result = result * 10 + (c - '0');
        }
        return negative ? -result : result;
    }

    private static long tryParseLong(String s, long defaultValue) {
        if (s.isEmpty()) return defaultValue;
        int start = 0;
        boolean negative = false;
        if (s.charAt(0) == '-') {
            negative = true;
            start = 1;
            if (s.length() == 1) return defaultValue;
        }

        long result = 0;
        for (int i = start; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c < '0' || c > '9') return defaultValue;
            result = result * 10 + (c - '0');
        }
        return negative ? -result : result;
    }

    private static float tryParseFloat(String s, int start, int end, float defaultValue) {
        if (start >= end) return defaultValue;
        boolean negative = false;
        if (s.charAt(start) == '-') {
            negative = true;
            start++;
            if (start >= end) return defaultValue;
        }

        long integerPart = 0;
        int i = start;
        boolean hasDigits = false;
        while (i < end) {
            char c = s.charAt(i);
            if (c == '.' || c == 'e' || c == 'E') break;
            if (c < '0' || c > '9') return defaultValue;
            integerPart = integerPart * 10 + (c - '0');
            hasDigits = true;
            i++;
        }
        if (!hasDigits) return defaultValue;
        float fraction = 0;
        if (i < end && s.charAt(i) == '.') {
            i++;
            float divisor = 10;
            while (i < end) {
                char c = s.charAt(i);
                if (c == 'e' || c == 'E') break;
                if (c < '0' || c > '9') return defaultValue;
                fraction += (c - '0') / divisor;
                divisor *= 10;
                i++;
            }
        }

        float result = integerPart + fraction;

        // 科学计数法

        if (i < end && (s.charAt(i) == 'e' || s.charAt(i) == 'E')) {
            return defaultValue; // 简化：回退到 Double.parseDouble
        }
        return negative ? -result : result;
    }

    private static double tryParseDouble(String s, double defaultValue) {
        try {
            return Double.parseDouble(s);
        } catch (NumberFormatException e) {
            return defaultValue;
        }
    }

    private static long parseHexLong(String s, int start, int end) {
        long result = 0;
        for (int i = start; i < end; i++) {
            char c = s.charAt(i);
            int digit;
            if (c >= '0' && c <= '9') digit = c - '0';
            else if (c >= 'a' && c <= 'f') digit = c - 'a' + 10;
            else if (c >= 'A' && c <= 'F') digit = c - 'A' + 10;
            else break;
            result = result * 16 + digit;
        }
        return result;
    }

    public Map<String, Integer> getIdMap() {
        return ID_MAP;
    }

    @Nullable
    public LuaValue getView(String id) {
        return mViewMap.get(id);
    }

    public int type() {
        return LuaValue.TUSERDATA;
    }

    public String typeName() {
        return "LuaLayout";
    }

    public LuaValue get(LuaValue key) {
        return get(key.toJavaString());
    }

    public LuaValue get(String key) {
        return mViewMap.get(key);
    }

    private int obtainViewId(String idString) {
        Integer id = ID_MAP.get(idString);
        if (id == null) {
            id = NEXT_VIEW_ID.getAndIncrement();
            ID_MAP.put(idString, id);
        }
        return id;
    }

    private ResourceRef resolveResource(LuaValue value, String fieldName) {
        String ref = value.isstring() ? value.toJavaString().trim() : "";
        var kind = "styleAttr".equals(fieldName) || ref.startsWith("?")
                ? ResourceRef.Kind.ATTR : ResourceRef.Kind.STYLE;
        if (value.isnil()) return new ResourceRef(0, kind);
        if (value.isnumber()) return new ResourceRef(value.toint(), kind);
        if (!value.isstring()) {
            mActivity.sendMsg("loadlayout: " + fieldName + " requires resource id or string, got " + value.typeName());
            return new ResourceRef(0, kind);
        }

        if (ref.isEmpty() || "nil".equals(ref)) return new ResourceRef(0, kind);

        // 尝试直接解析为数字

        int parsedInt = tryParseInt(ref, Integer.MIN_VALUE);
        if (parsedInt != Integer.MIN_VALUE) return new ResourceRef(parsedInt, kind);
        var cacheKey = mContext.getPackageName() + "|" + kind.name() + "|" + ref;
        var cached = RESOURCE_CACHE.get(cacheKey);
        if (cached != null) return cached;
        int resolved = resolveResourceId(ref, kind);
        if (resolved == 0)
            mActivity.sendMsg("loadlayout: cannot resolve " + fieldName + " resource '" + ref + "'");
        var result = new ResourceRef(resolved, kind);
        RESOURCE_CACHE.put(cacheKey, result);
        return result;
    }

    @SuppressLint("DiscouragedApi")
    private int lookupResource(String name, String type, boolean framework) {
        return mContext.getResources().getIdentifier(name, type,
                framework ? "android" : mContext.getPackageName());
    }

    private int resolveResourceId(String ref, ResourceRef.Kind kind) {
        String normalized = ref.startsWith("?") || ref.startsWith("@") ? ref.substring(1) : ref;
        boolean framework = normalized.startsWith("android:");
        if (framework) normalized = normalized.substring("android:".length());
        int slashIndex = normalized.indexOf('/');
        String typeName, entryName;
        if (slashIndex >= 0) {
            typeName = normalized.substring(0, slashIndex);
            entryName = normalized.substring(slashIndex + 1);
        } else {
            typeName = kind == ResourceRef.Kind.ATTR ? "attr" : "style";
            entryName = normalized;
        }

        return lookupResource(entryName, typeName, framework);
    }

    /**
     * 值位置的资源引用按类型换算：dimen -> px，color -> ARGB，string -> 文本；其余返回 null。
     */
    @Nullable
    private Object resolveResourceReference(String ref) {
        var cached = mThemeCache.get(ref);
        if (cached != null) return cached;
        var body = ref.substring(1);
        int slash = body.indexOf('/');
        if (slash <= 0 || slash == body.length() - 1) return null;
        var type = body.substring(0, slash);
        var name = body.substring(slash + 1);
        boolean isAndroid = type.startsWith("android:");
        if (isAndroid) type = type.substring(8);
        int resId = lookupResource(name, type, isAndroid);
        if (resId == 0) {
            mActivity.sendMsg("loadlayout: unknown resource '" + ref + "'");
            return null;
        }
        Object result = switch (type) {
            case "dimen" -> (int) mContext.getResources().getDimension(resId);
            case "color" -> mContext.getResources().getColor(resId, mContext.getTheme());
            case "string" -> mContext.getResources().getString(resId);
            default -> null;
        };
        if (result != null) mThemeCache.put(ref, result);
        return result;
    }

    @Nullable
    private Object resolveThemeAttribute(String ref) {
        if (ref.charAt(0) != '?') return null;

        var cached = mThemeCache.get(ref);
        if (cached != null) return cached;
        int attrId = resolveResourceId(ref, ResourceRef.Kind.ATTR);
        if (attrId == 0) return null;
        var outValue = new TypedValue();
        if (!mContext.getTheme().resolveAttribute(attrId, outValue, true)) return null;
        Object result = switch (outValue.type) {
            case TypedValue.TYPE_DIMENSION -> outValue.getDimension(mDisplayMetrics);
            case TypedValue.TYPE_FLOAT -> outValue.getFloat();
            case TypedValue.TYPE_STRING ->
                    outValue.string != null ? parseValue(outValue.string.toString()) : null;
            default ->
                    (outValue.type >= TypedValue.TYPE_FIRST_INT && outValue.type <= TypedValue.TYPE_LAST_INT)
                            ? outValue.data : (outValue.resourceId != 0 ? outValue.resourceId : outValue.data);
        };
        if (result != null) mThemeCache.put(ref, result);
        return result;
    }

    @Nullable
    private Object parseValue(String str) {
        if (str == null || str.isEmpty()) return 0;
        if ("nil".equals(str)) return 0;

        char first = str.charAt(0);
        // 主题相关引用的解析结果不进进程级缓存
        if (first == '?' || first == '@') {
            Object result = parseValueCore(str);
            return result == null ? str : result;
        }

        var cacheKey = str + '@' + mDisplayMetrics.densityDpi
                + 'x' + mDisplayMetrics.widthPixels + 'x' + mDisplayMetrics.heightPixels;
        var cached = PARSE_CACHE.get(cacheKey);
        if (cached != null) return cached;
        Object result = parseValueCore(str);

        // 只缓存数值/常量结果

        if (result != null && !(result instanceof String)) {
            PARSE_CACHE.put(cacheKey, result);
        }
        return result;
    }

    @Nullable
    private Object parseValueCore(String str) {

        // 1. 管道分隔的位掩码（如 "bold|italic"）

        if (str.indexOf('|') >= 0) {
            return parseBitmask(str);
        }

        // 2. 常量映射（最高命中率）

        var constant = XML_CONSTANT_MAP.get(str);
        if (constant != null) return constant;
        int len = str.length();

        // 3. 颜色

        if (len > 0 && str.charAt(0) == '#') return parseColor(str);

        // 4. 百分比（如 "50%"、"50%w"、"50%h"）

        if (len > 1 && str.charAt(len - 1) == '%') {
            float pct = tryParseFloat(str, 0, len - 1, Float.NaN);
            if (!Float.isNaN(pct)) return (int) (pct * mActivity.getScreenWidth() / 100);
        }
        if (len >= 3 && str.charAt(len - 2) == '%') {
            float v = tryParseFloat(str, 0, len - 2, Float.NaN);
            if (!Float.isNaN(v)) {
                char axis = str.charAt(len - 1);
                if (axis == 'w') return (int) (v * mActivity.getScreenWidth() / 100);
                if (axis == 'h') return (int) (v * mActivity.getScreenHeight() / 100);
            }
        }

        // 5. 单位后缀（如 "16dp"、"12sp"）

        if (len >= 3) {
            var unitStr = str.substring(len - 2);
            var unitType = UNIT_MAP.get(unitStr);
            if (unitType != null) {
                float v = tryParseFloat(str, 0, len - 2, Float.NaN);
                if (!Float.isNaN(v))
                    return (int) TypedValue.applyDimension(unitType, v, mDisplayMetrics);
            }
        }

        // 6. 主题属性（如 "?attr/colorPrimary"）

        var trimmed = str.trim();
        if (!trimmed.isEmpty() && trimmed.charAt(0) == '?') {
            var themeValue = resolveThemeAttribute(trimmed);
            if (themeValue != null) return themeValue;
        }

        // 6b. 资源引用（如 "@dimen/space_8"、"@color/xxx"、"@android:color/xxx"）

        if (!trimmed.isEmpty() && trimmed.charAt(0) == '@') {
            var resValue = resolveResourceReference(trimmed);
            if (resValue != null) return resValue;
        }

        // 7. 纯数字

        long longVal = tryParseLong(str, Long.MIN_VALUE);
        if (longVal != Long.MIN_VALUE) return longVal;
        double doubleVal = tryParseDouble(str, Double.NaN);
        if (!Double.isNaN(doubleVal)) return doubleVal;

        // 8. 无法解析，返回原始字符串

        return str;
    }

    /**
     * 解析管道分隔的位掩码值
     */
    private int parseBitmask(String str) {
        int result = 0;
        var parts = PIPE_PATTERN.split(str);
        for (var part : parts) {
            var val = XML_CONSTANT_MAP.get(part);
            if (val != null) result |= val;
        }
        return result;
    }

    /**
     * 将 LuaValue 转换为像素值，用于 margin/padding 等成对属性
     */
    private int toPixelValue(LuaValue value) {
        if (value.isnumber()) return value.toint();
        Object parsed = parseValue(value.toJavaString());
        if (parsed instanceof Number num) return num.intValue();
        return 0;
    }

    private StyleConfig parseViewStyle(LuaValue layout) {
        var theme = resolveResource(layout.get("theme"), "theme");
        var styleAttr = resolveResource(layout.get("styleAttr"), "styleAttr");
        var styleRes = resolveResource(layout.get("styleRes"), "styleRes");
        var legacy = resolveResource(layout.get("style"), "style");
        return new StyleConfig(
                theme.id(),
                styleAttr.valid() ? styleAttr.id() : (legacy.kind() == ResourceRef.Kind.ATTR ? legacy.id() : 0),
                styleRes.valid() ? styleRes.id() : 0,
                legacy.kind() == ResourceRef.Kind.STYLE ? legacy.id() : 0
        );
    }

    private LuaValue createViewWithStyle(LuaValue viewClass, LuaValue layout) {
        var style = parseViewStyle(layout);
        if (!style.hasAny()) return JavaCall.construct(viewClass, mContextValue);
        var themedContext = createThemedContext(style);
        var themedLuaContext = Coercion.toLua(themedContext);
        var nil = LuaValue.NIL;

        // 按本次设置的样式键逐个试构造器

        var attempts = new ArrayList<String>();
        var failures = new ArrayList<String>();
        if (style.attr() != 0 && style.res() != 0 && viewClass.isuserdata(Class.class)) {
            attempts.add("(Context, AttributeSet?, defStyleAttr, defStyleRes)");
            try {
                var result = instantiateView(viewClass, themedContext, null, style.attr(), style.res());
                // null = 类没有 4 参构造器，继续尝试后续构造器
                if (result != null) return result;
                failures.add("(Context, AttributeSet?, defStyleAttr, defStyleRes) -> no such constructor");
            } catch (Exception e) {
                failures.add("(Context, AttributeSet?, defStyleAttr, defStyleRes) -> " + e.getMessage());
            }
        }
        if (style.attr() != 0) {
            attempts.add("(Context, AttributeSet?, defStyleAttr)");
            try {
                return JavaCall.construct(viewClass, themedLuaContext, nil, Coercion.toLua(style.attr()));
            } catch (Exception e) {
                failures.add("(Context, AttributeSet?, defStyleAttr) -> " + e.getMessage());
            }
        }
        if (style.res() != 0) {
            attempts.add("(Context, AttributeSet?, styleRes)");
            try {
                return JavaCall.construct(viewClass, themedLuaContext, nil, Coercion.toLua(style.res()));
            } catch (Exception e) {
                failures.add("(Context, AttributeSet?, styleRes) -> " + e.getMessage());
            }
        }
        if (style.legacy() != 0) {
            attempts.add("legacy (ContextThemeWrapper, AttributeSet?, style)");
            try {
                return JavaCall.construct(viewClass, themedLuaContext, nil, Coercion.toLua(style.legacy()));
            } catch (Exception e) {
                failures.add("legacy -> " + e.getMessage());
            }
        }
        attempts.add("(Context)");
        try {
            return JavaCall.construct(viewClass, themedLuaContext);
        } catch (Exception e) {
            failures.add("(Context) -> " + e.getMessage());
        }

        var viewId = layout.get("id").isstring() ? "[" + layout.get("id").toJavaString() + "] " : "";
        throw LuaErrors.errorObject(
                "loadlayout create View failed " + viewId + viewClass + "\n" +
                        "theme=" + layout.get("theme") + ", style=" + layout.get("style") +
                        ", styleAttr=" + layout.get("styleAttr") + ", styleRes=" + layout.get("styleRes") + "\n" +
                        "Tried: " + String.join(", ", attempts) + "\n" +
                        "Failures: " + String.join("; ", failures)
        );
    }

    private Context createThemedContext(StyleConfig style) {
        if (style.theme() != 0) return new ContextThemeWrapper(mContext, style.theme());
        if (style.legacy() != 0 && style.attr() == 0)
            return new ContextThemeWrapper(mContext, style.legacy());
        if (style.res() != 0 && style.attr() == 0 && style.legacy() == 0)
            return new ContextThemeWrapper(mContext, style.res());
        return mContext;
    }

    private LuaValue instantiateView(LuaValue viewClass, Context context, AttributeSet attrs, int defStyleAttr, int defStyleRes) throws Exception {
        var clazz = (Class<?>) viewClass.touserdata(Class.class);
        Constructor<?> ctor = CTOR_CACHE.get(clazz);
        // 负缓存用 containsKey 区分
        if (ctor == null && !CTOR_CACHE.containsKey(clazz)) {
            try {
                ctor = clazz.getConstructor(Context.class, AttributeSet.class, Integer.TYPE, Integer.TYPE);
            } catch (NoSuchMethodException e) {
                ctor = null;
            }
            CTOR_CACHE.put(clazz, ctor);
        }
        if (ctor == null) return null;
        return Coercion.toLua(ctor.newInstance(context, attrs, defStyleAttr, defStyleRes));
    }

    public LuaValue load(LuaValue layout) {
        return load(layout, new LuaTable(), Coercion.toLua(ViewGroup.LayoutParams.class));
    }

    public LuaValue load(LuaValue layout, LuaTable env) {
        return load(layout, env, Coercion.toLua(ViewGroup.LayoutParams.class));
    }

    public LuaValue load(LuaValue layout, LuaTable env, LuaValue params) {
        var viewClass = layout.get(1);
        if (viewClass.isnil()) {
            var idVal = layout.get("id");
            var idHint = idVal.isstring() ? " (id=\"" + idVal.toJavaString() + "\")" : "";
            throw LuaErrors.errorObject("loadlayout error: First value Must be a Class" + idHint + "\nLayout: " + layout.checktable().toJavaString());
        }

        JavaObject view = (JavaObject) createViewWithStyle(viewClass, layout);
        params = JavaCall.construct(params, WRAP_CONTENT, WRAP_CONTENT);

        // 预取 id 字符串（多处使用）

        var idVal = layout.get("id");
        String idStr = idVal.isstring() ? idVal.toJavaString() : null;
        // 先收集字符串属性，再按 1..n 顺序装配子元素
        LuaValue key = LuaValue.NIL;
        Varargs next;
        while (!(next = layout.next(key)).isnil(1)) {
            key = next.arg1();
            var value = next.arg(2);
            if (key.isstring()) {
                try {
                    handleAttribute(key.toJavaString(), value, view, env, params, idStr);
                } catch (Exception e) {
                    mActivity.sendError("loadlayout " + (idStr != null ? "[" + idStr + "]" : "") + ": " + key + "=" + value, e);
                }
            }
        }
        applyMargins(layout, params, idStr);
        Object target = view.touserdata();
        Object layoutParams = params.touserdata();
        if (target instanceof View androidView && layoutParams instanceof ViewGroup.LayoutParams androidParams) {
            androidView.setLayoutParams(androidParams);
        } else {
            view.set("LayoutParams", params);
        }
        applyPadding(layout, view, idStr);

        for (int i = 2; ; i++) {
            var value = layout.get(i);
            if (value.isnil()) break;
            try {
                handleChildElement(i, value, view, env, viewClass, params);
            } catch (Exception e) {
                mActivity.sendError("loadlayout " + (idStr != null ? "[" + idStr + "]" : "") + ": " + i + "=" + value, e);
            }
        }
        return view;
    }

    private void handleChildElement(int index, LuaValue value, JavaObject view, LuaTable env, LuaValue viewClass, LuaValue finalParams) {
        if (index <= 1) return;
        if (value.isstring()) value = LuaCall.invoke(mActivity.getLuaState().get("require"), value).arg1();
        if (value.isuserdata(View.class)) {
            // 子元素是已实例化的 view（如宿主把 contentView 直接内嵌到布局表），直接加入容器
            Object parent = view.touserdata();
            View androidChild = value.touserdata(View.class);
            if (parent instanceof ViewGroup viewGroup) {
                viewGroup.addView(androidChild);
            } else {
                JavaCall.callLua(view.getJavaMethod("addView"), value);
            }
        } else {
            var child = load(value, env, viewClass.get("LayoutParams"));
            Object parent = view.touserdata();
            Object childView = child.touserdata();
            if (parent instanceof ViewGroup viewGroup && childView instanceof View androidChild) {
                // addView 时带上父层的 LayoutParams
                ViewGroup.LayoutParams template =
                        finalParams != null && finalParams.touserdata() instanceof ViewGroup.LayoutParams p ? p : null;
                if (template != null && androidChild.getLayoutParams() == null) {
                    viewGroup.addView(androidChild, copyParams(template));
                } else {
                    viewGroup.addView(androidChild);
                }
            } else {
                JavaCall.callLua(view.getJavaMethod("addView"), child);
            }
        }
    }

    private static ViewGroup.LayoutParams copyParams(ViewGroup.LayoutParams src) {
        try {
            return src.getClass().getConstructor(ViewGroup.LayoutParams.class).newInstance(src);
        } catch (ReflectiveOperationException e) {
            return src;
        }
    }

    private void handleAttribute(String key, LuaValue value, JavaObject view, LuaTable env, LuaValue params, String idStr) {
        switch (key) {
            case "style", "styleAttr", "styleRes", "theme", "padding", "paddingLeft", "paddingTop",
                    "paddingRight", "paddingBottom", "paddingStart", "paddingEnd" -> {
            }
            case "id" -> {
                String id = value.toJavaString();
                int viewId = obtainViewId(id);
                view.touserdata(View.class).setId(viewId);
                mViewMap.put(id, view);
                env.set(value, view);
            }
            case "text", "hint" -> {
                LuaValue text = value.tostring();
                String ref = text.toJavaString();
                if (ref.startsWith("@string/") || ref.startsWith("@android:string/")) {
                    Object resolved = resolveResourceReference(ref);
                    if (resolved instanceof String s) text = LuaValue.valueOf(s);
                }
                view.set(key, text);
            }
            case "textSize" -> setTextSize(view, value);
            case "textStyle" -> setTextStyle(view, value);
            case "scaleType" -> setScaleType(view, value);
            case "ellipsize" -> setEllipsize(view, value);
            case "items" -> setItems(view, value);
            case "minWidth" ->
                    view.set("MinimumWidth", Coercion.toLua(parseValue(value.toJavaString())));
            case "minHeight" ->
                    view.set("MinimumHeight", Coercion.toLua(parseValue(value.toJavaString())));
            case "pages" -> setPages(view, value.checktable(), env);
            case "pagesWithTitle" -> setPagesWithTitle(view, value.checktable(), env);
            case "src" -> handleSrc(view, value);
            case "background" -> handleBackground(view, value);
            default -> handleDefault(key, value, view, env, params);
        }
    }

    private void setTextSize(JavaObject view, LuaValue value) {
        if (view.touserdata() instanceof TextView textView) {
            if (value.isnumber()) {
                textView.setTextSize((float) value.todouble());
                return;
            }
            var str = value.toJavaString();
            Object parsed = parseValue(str);
            if (parsed instanceof Number number) {
                if (isPlainNumber(str)) {
                    // 无单位的纯数字串与 Lua 数字同语义（sp）
                    textView.setTextSize(number.floatValue());
                } else {
                    // 带单位/百分比/?attr：parseValue 已换算成 px
                    textView.setTextSize(TypedValue.COMPLEX_UNIT_PX, number.floatValue());
                }
                return;
            }
        }
        if (value.isnumber()) {
            JavaCall.invokeMember(view.getJavaMethod("setTextSize"), value.tonumber());
        } else {
            var str = value.toJavaString();
            var parsed = parseValue(str);
            if (parsed instanceof Number num) {
                if (isPlainNumber(str)) {
                    JavaCall.callLua(view.getJavaMethod("setTextSize"), num.floatValue());
                } else {
                    JavaCall.callLua(view.getJavaMethod("setTextSize"), TypedValue.COMPLEX_UNIT_PX, num.floatValue());
                }
            }
        }
    }

    // 字符串是否是纯数字（未换算的 sp 值）
    private static boolean isPlainNumber(String s) {
        return tryParseLong(s, Long.MIN_VALUE) != Long.MIN_VALUE
                || !Double.isNaN(tryParseDouble(s, Double.NaN));
    }

    private void setTextStyle(JavaObject view, LuaValue value) {
        int style = switch (value.toJavaString()) {
            case "bold" -> Typeface.BOLD;
            case "italic" -> Typeface.ITALIC;
            case "bold|italic", "italic|bold" -> Typeface.BOLD_ITALIC;
            default -> Typeface.NORMAL;
        };
        JavaCall.callLua(view.getJavaMethod("setTypeface"), Typeface.defaultFromStyle(style));
    }

    private void setScaleType(JavaObject view, LuaValue value) {
        var index = SCALE_TYPE_MAP.get(value.toJavaString());
        if (index != null)
            JavaCall.callLua(view.getJavaMethod("setScaleType"), SCALE_TYPES[index]);
    }

    private void setEllipsize(JavaObject view, LuaValue value) {
        try {
            JavaCall.callLua(view.getJavaMethod("setEllipsize"), TextUtils.TruncateAt.valueOf(value.toJavaString().toUpperCase(Locale.ROOT)));
        } catch (IllegalArgumentException e) {
            mActivity.sendMsg("loadlayout: unsupported ellipsize value: " + value.toJavaString());
        }
    }

    private void setItems(JavaObject view, LuaValue value) {
        var adapter = view.get("adapter");
        if (!adapter.isnil()) {
            JavaCall.invokeMember(adapter.get("addAll"), value);
        } else {
            var items = (String[]) Coercion.arrayCoerce(value, String.class);
            JavaCall.callLua(view.getJavaMethod("setAdapter"),
                    new ArrayAdapter<>(mContext, android.R.layout.simple_list_item_1, items));
        }
    }

    private void setPages(JavaObject view, LuaTable viewsTable, LuaTable env) {
        var views = processLuaPages(viewsTable, env);
        var pagerAdapter = new LuaPagerAdapter();
        for (View v : views) pagerAdapter.add(v);
        JavaCall.callLua(view.getJavaMethod("setAdapter"), pagerAdapter);
    }

    private void setPagesWithTitle(JavaObject view, LuaTable table, LuaTable env) {
        var views = processLuaPages(table.get(1).checktable(), env);
        var titleTable = table.get(2).checktable();
        var pagerAdapter = new LuaPagerAdapter();
        for (int i = 0; i < views.size(); i++) {
            pagerAdapter.add(views.get(i), titleTable.get(i + 1).toJavaString());
        }

        JavaCall.callLua(view.getJavaMethod("setAdapter"), pagerAdapter);
    }

    private List<View> processLuaPages(LuaTable viewsTable, LuaTable env) {
        var views = new ArrayList<View>();
        for (int i = 1; i <= viewsTable.length(); i++) {
            var page = viewsTable.get(i);
            View view;
            if (page.isuserdata()) {
                view = page.touserdata(View.class);
            } else if (page.istable()) {
                view = load(page.checktable(), env).touserdata(View.class);
            } else if (page.isstring()) {
                view = load(LuaCall.invoke(mActivity.getLuaState().get("require"), page).arg1(), env).touserdata(View.class);
            } else {
                throw LuaErrors.errorObject("Unsupported type for Lua pages: " + page.typeName());
            }
            views.add(view);
        }
        return views;
    }

    private void handleSrc(JavaObject view, LuaValue value) {
        try {
            if (value.isuserdata(Drawable.class)) {
                JavaCall.setField(view, "ImageDrawable", value.touserdata(Drawable.class));
            } else if (value.isuserdata()) {

                // 其他 userdata 类型（如 Bitmap）也直接设置

                JavaCall.setField(view, "ImageBitmap", value.touserdata());
            } else {
                String src = value.toJavaString();
                Object target = view.touserdata();
                if (!(target instanceof View androidView)) return;
                if (target instanceof ImageView imageView
                        && Looper.myLooper() == Looper.getMainLooper()) {
                    // into(ImageView) 须在主线程；其余线程走 CustomTarget
                    Glide.with(imageView).load(src)
                            .apply(localSignature(src)).into(imageView);
                    return;
                }
                Glide.with(androidView).load(src)
                        .apply(localSignature(src))
                        .into(new CustomTarget<Drawable>() {
                    @Override
                    public void onResourceReady(@NonNull Drawable resource, @Nullable Transition<? super Drawable> transition) {
                        JavaCall.setField(view, "ImageDrawable", resource);
                    }

                    @Override
                    public void onLoadCleared(@Nullable Drawable placeholder) {
                    }
                });
            }
        } catch (Exception e) {
            LuaLog.e("LuaLayout", e);
        }
    }

    private void handleBackground(JavaObject view, LuaValue value) {
        if (value.isuserdata()) {
            JavaCall.setField(view, "background", value.touserdata(Drawable.class));
        } else if (value.isnumber()) {
            JavaCall.setField(view, "backgroundColor", value.toint());
        } else if (value.isstring()) {
            var s = value.toJavaString();
            if (s.charAt(0) == '#') {
                JavaCall.setField(view, "backgroundColor", parseColor(s));
            } else {
                mActivity.sendMsg("loadlayout: background 只接受颜色值或 Drawable，收到：" + s);
            }
        }
    }

    @Nullable
    private CoordinatorLayout.Behavior<?> createBehaviorFromString(String behaviorString) {
        if (behaviorString == null || behaviorString.isEmpty()) return null;
        var factory = BEHAVIOR_MAP.get(behaviorString);
        return factory != null ? factory.create() : null;
    }

    private void handleDefault(String key, LuaValue value, JavaObject view, LuaTable env, LuaValue params) {
        if (key.length() >= 2 && key.charAt(0) == 'o' && key.charAt(1) == 'n') {
            if (value.isstring()) {
                var finalVal = value;
                value = new LuaFunction() {
                    @Override
                    public Varargs call(Varargs args) {
                        return LuaCall.invoke(env.get(finalVal), args);
                    }
                };
            }
            view.set(key, value);
            return;
        }
        // 与 handleLayoutParam 的 substring(7) 同口径
        if (key.startsWith("layout_")) {
            handleLayoutParam(key, value, params);
            return;
        }
        if (setCommonViewProperty(key, value, view)) return;
        if (value.type() == LuaValue.TSTRING)
            value = Coercion.toLua(parseValue(value.toJavaString()));
        view.set(key, value);
    }

    /**
     * Android View 固定 setter 的直调；未知键回落通用 JavaObject.set。
     */
    private boolean setCommonViewProperty(String key, LuaValue value, JavaObject view) {
        Object target = view.touserdata();
        if (!(target instanceof View androidView)) return false;
        switch (key) {
            case "clickable" -> {
                if (!value.isboolean()) return false;
                androidView.setClickable(value.toboolean());
            }
            case "focusable" -> {
                if (!value.isboolean()) return false;
                androidView.setFocusable(value.toboolean());
            }
            case "textColor" -> {
                if (!(androidView instanceof TextView textView) || !value.isnumber()) return false;
                textView.setTextColor(value.toint());
            }
            case "typeface" -> {
                if (!(androidView instanceof TextView textView) || !value.isuserdata(Typeface.class)) return false;
                textView.setTypeface(value.touserdata(Typeface.class));
            }
            case "orientation" -> {
                if (!(androidView instanceof LinearLayout linearLayout)) return false;
                Integer parsed = parseViewInteger(value);
                if (parsed == null) return false;
                linearLayout.setOrientation(parsed);
            }
            case "gravity" -> {
                if (!(androidView instanceof LinearLayout linearLayout)) return false;
                Integer parsed = parseViewInteger(value);
                if (parsed == null) return false;
                linearLayout.setGravity(parsed);
            }
            case "clipToPadding" -> {
                if (!(androidView instanceof ViewGroup viewGroup) || !value.isboolean()) return false;
                viewGroup.setClipToPadding(value.toboolean());
            }
            default -> {
                return false;
            }
        }
        return true;
    }

    @Nullable
    private Integer parseViewInteger(LuaValue value) {
        if (value.isnumber()) return value.toint();
        if (!value.isstring()) return null;
        Object parsed = parseValue(value.toJavaString());
        return parsed instanceof Number number ? number.intValue() : null;
    }

    private void handleLayoutParam(String key, LuaValue value, LuaValue params) {
        Integer rule = RULE_MAP.get(key);
        if (rule != null) {
            if ((value.isboolean() && value.toboolean()) || "true".equals(value.toJavaString())) {
                JavaCall.callLua(params.get("addRule"), rule);
            } else {
                var targetId = ID_MAP.get(value.toJavaString());
                if (targetId != null) JavaCall.callLua(params.get("addRule"), rule, targetId);
                else
                    mActivity.sendMsg("loadlayout: " + key + " references undefined id '" + value.toJavaString() + "'");
            }
            return;
        }
        switch (key) {
            case "layout_alignWithParentIfMissing" -> {
                // 属性 alignWithParentIfMissing 对应 RL.LayoutParams 的字段是 alignWithParent；非 RL 参数跳过
                if (params.touserdata() instanceof RelativeLayout.LayoutParams rlParams)
                    rlParams.alignWithParent = (value.isboolean() && value.toboolean())
                            || "true".equals(value.toJavaString());
            }
            case "layout_behavior" -> {
                var behavior = createBehaviorFromString(value.toJavaString());
                JavaCall.callLua(params.get("setBehavior"), Objects.requireNonNullElse(behavior, value));
            }
            case "layout_anchor" -> {
                var anchorId = ID_MAP.get(value.toJavaString());
                if (anchorId != null) JavaCall.callLua(params.get("setAnchorId"), anchorId);
                else
                    mActivity.sendMsg("loadlayout: layout_anchor references undefined id '" + value.toJavaString() + "'");
            }
            case "layout_collapseParallaxMultiplier" ->
                    JavaCall.callLua(params.get("setParallaxMultiplier"), coerceNumeric(value));
            case "layout_marginEnd" ->
                    JavaCall.callLua(params.get("setMarginEnd"), coerceNumeric(value));
            case "layout_marginStart" ->
                    JavaCall.callLua(params.get("setMarginStart"), coerceNumeric(value));
            case "layout_collapseMode" ->
                    JavaCall.callLua(params.get("setCollapseMode"), coerceNumeric(value));
            case "layout_scrollFlags" ->
                    JavaCall.callLua(params.get("setScrollFlags"), coerceNumeric(value));
            default -> params.set(key.substring(7), coerceNumeric(value));
        }
    }

    /**
     * 将 LuaValue 转换为数值 LuaValue，字符串经 parseValue 解析
     */
    private LuaValue coerceNumeric(LuaValue value) {
        return value.isnumber() ? value : Coercion.toLua(parseValue(value.toJavaString()));
    }

    private void applyMargins(LuaValue layout, LuaValue params, String idStr) {
        try {
            boolean hasMargin = false;
            int left = 0, top = 0, right = 0, bottom = 0;
            for (int i = 0; i < MARGIN_KEYS.length; i++) {
                var margin = layout.get(MARGIN_KEYS[i]);
                if (margin.isnil()) margin = layout.get("layout_margin");
                if (!margin.isnil()) {
                    hasMargin = true;
                    int px = toPixelValue(margin);
                    switch (i) {
                        case 0 -> left = px;
                        case 1 -> top = px;
                        case 2 -> right = px;
                        case 3 -> bottom = px;
                    }
                }
            }
            if (hasMargin) {
                JavaCall.callLua(params.get("setMargins"), left, top, right, bottom);
            }
        } catch (Exception e) {
            mActivity.sendError("loadlayout margin error " + (idStr != null ? "[" + idStr + "]" : ""), e);
        }
    }

    private void applyPadding(LuaValue layout, JavaObject view, String idStr) {
        try {
            boolean hasPadding = false;
            int left = 0, top = 0, right = 0, bottom = 0;
            for (int i = 0; i < PADDING_KEYS.length; i++) {
                var padding = layout.get(PADDING_KEYS[i]);
                if (padding.isnil()) padding = layout.get("padding");
                if (!padding.isnil()) {
                    hasPadding = true;
                    int px = toPixelValue(padding);
                    switch (i) {
                        case 0 -> left = px;
                        case 1 -> top = px;
                        case 2 -> right = px;
                        case 3 -> bottom = px;
                    }
                }
            }
            var start = layout.get("paddingStart");
            var end = layout.get("paddingEnd");
            View target = view.touserdata(View.class);
            if (!start.isnil() || !end.isnil()) {
                boolean rtl = target.getLayoutDirection() == View.LAYOUT_DIRECTION_RTL;
                int startPx = start.isnil() ? (rtl ? right : left) : toPixelValue(start);
                int endPx = end.isnil() ? (rtl ? left : right) : toPixelValue(end);
                target.setPaddingRelative(startPx, top, endPx, bottom);
            } else if (hasPadding) {
                target.setPadding(left, top, right, bottom);
            }
        } catch (Exception e) {
            mActivity.sendError("loadlayout padding error " + (idStr != null ? "[" + idStr + "]" : ""), e);
        }
    }

    private record ResourceRef(int id, Kind kind) {
        boolean valid() {
            return id != 0;
        }

        enum Kind {ATTR, STYLE}
    }

    private record StyleConfig(int theme, int attr, int res, int legacy) {
        boolean hasAny() {
            return (theme | attr | res | legacy) != 0;
        }
    }
}
