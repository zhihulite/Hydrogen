package io.github.zhihulite.hydrogen.lua.lib;

import android.graphics.Bitmap;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.Drawable;
import android.view.Menu;
import android.view.MenuItem;
import android.view.View;

import io.github.zhihulite.hydrogen.lua.LuaActivity;

import org.luajvm.bind.Coercion;
import org.luajvm.core.LuaErrors;
import org.luajvm.core.LuaFunction;
import org.luajvm.core.LuaValue;
import org.luajvm.core.Varargs;
import org.luajvm.vm.LuaCall;

import java.util.HashMap;
import java.util.Map;

/**
 * 全局函数 {@code loadmenu(menu, items)}：按配置表填充 Menu，返回 {@code id -> MenuItem} 表。
 * 每项可带 id、title、icon（Drawable 或 Bitmap）、group、checkable、asAction、click。
*/
public class loadmenu extends LuaFunction {
    private final LuaActivity mActivity;

    public loadmenu(LuaActivity activity) {
        mActivity = activity;
    }

    @Override
    public Varargs call(Varargs args) {
        Menu menu = (Menu) args.arg1().checkuserdata(Menu.class);
        LuaValue items = args.arg(2);
        if (!items.istable()) {
            throw LuaErrors.errorObject("menu config must be a table");
        }

        Map<String, MenuItem> idMap = new HashMap<>();
        for (int i = 1; i <= items.length(); i++) {
            LuaValue cfg = items.get(i);
            if (!cfg.istable()) continue;

            int group = cfg.get("group").optint(0);
            String title = cfg.get("title").optJavaString("");
            MenuItem menuItem = menu.add(Math.max(group, 0), View.generateViewId(), Menu.NONE, title);

            LuaValue icon = cfg.get("icon");
            if (icon.isuserdata()) {
                menuItem.setIcon(toDrawable(icon.touserdata()));
            }
            LuaValue asAction = cfg.get("asAction");
            if (!asAction.isnil()) {
                menuItem.setShowAsAction(parseActionFlags(asAction));
            }
            LuaValue click = cfg.get("click");
            if (click.isfunction()) {
                menuItem.setOnMenuItemClickListener(item -> {
                    try {
                        LuaCall.invoke(click, Coercion.toLua(menuItem));
                    } catch (Exception e) {
                        mActivity.sendError("loadmenu", e);
                    }
                    return true;
                });
            }
            if (cfg.get("checkable").optboolean(false)) menuItem.setCheckable(true);

            LuaValue id = cfg.get("id");
            if (id.isstring()) idMap.put(id.toJavaString(), menuItem);
        }
        return Coercion.toLua(idMap);
    }

    private Drawable toDrawable(Object icon) {
        if (icon instanceof Drawable d) return d;
        if (icon instanceof Bitmap bmp) return new BitmapDrawable(mActivity.getResources(), bmp);
        return null;
    }

    private int parseActionFlags(LuaValue flags) {
        if (flags.isnumber()) return flags.toint();
        if (flags.isstring()) {
            int result = 0;
            for (String word : flags.toJavaString().split("\\|")) {
                result |= switch (word.trim()) {
                    case "never" -> android.view.MenuItem.SHOW_AS_ACTION_NEVER;
                    case "ifRoom" -> android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM;
                    case "always" -> android.view.MenuItem.SHOW_AS_ACTION_ALWAYS;
                    case "withText" -> android.view.MenuItem.SHOW_AS_ACTION_WITH_TEXT;
                    case "collapseActionView" -> android.view.MenuItem.SHOW_AS_ACTION_COLLAPSE_ACTION_VIEW;
                    default -> throw LuaErrors.errorObject("unknown showAsAction flag: " + word);
                };
            }
            return result;
        }
        throw LuaErrors.errorObject("showAsAction must be number or string, got " + flags.typeName());
    }
}
