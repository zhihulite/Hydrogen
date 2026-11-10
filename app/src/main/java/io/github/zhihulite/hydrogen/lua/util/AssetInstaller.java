package io.github.zhihulite.hydrogen.lua.util;

import android.content.Context;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;
import io.github.zhihulite.hydrogen.lua.util.LuaUtil;

/**
 * APK assets 解压：先解压到暂存目录，成功后整目录替换 destDir。
 */
public final class AssetInstaller {

    /** 孤儿清单上报条数上限。 */
    static final int MAX_REPORTED_ORPHANS = 20;

    private AssetInstaller() {
    }

    /**
     * @return 被删除且未由 assets 重新写回的相对路径
     */
    public static List<String> extract(Context context, String entryPrefix, File destDir,
                                       boolean markDexReadOnly) throws IOException {
        return extract(context.getApplicationInfo().publicSourceDir,
                entryPrefix, destDir, markDexReadOnly);
    }

    /** 按 APK 路径解压（{@link #extract(Context, String, File, boolean)} 的实现体）。 */
    static synchronized List<String> extract(String apkPath, String entryPrefix, File destDir,
                                             boolean markDexReadOnly) throws IOException {
        File target = destDir.getAbsoluteFile();
        File parent = target.getParentFile();
        if (parent == null || (target.exists() && !target.isDirectory()))
            throw new IOException("invalid installation directory " + target);
        File previous = new File(parent, "." + target.getName() + ".luajvm-previous");
        if (previous.exists() && !target.exists()) move(previous, target);
        if (previous.exists() && !LuaUtil.luaEntryExists(new File(target, "main.lua")))
            restoreMissing(previous, target);
        Set<String> before = listRelativeFiles(target);
        File staging = new File(parent, "." + target.getName() + ".luajvm-installing");
        if (staging.exists() && !LuaUtil.rmDir(staging)) throw new IOException("cannot clear " + staging);
        if (!staging.mkdirs()) throw new IOException("cannot create " + staging);
        Set<String> written = new LinkedHashSet<>();
        try {
            unpack(apkPath, entryPrefix, staging, markDexReadOnly, written);
            if (written.isEmpty()) throw new IOException("missing APK entries for " + entryPrefix);
            if (previous.exists() && !LuaUtil.rmDir(previous)) throw new IOException("cannot clear " + previous);
            if (target.exists()) move(target, previous);
            try {
                move(staging, target);
            } catch (IOException failure) {
                if (previous.exists()) move(previous, target);
                throw failure;
            }
        } finally {
            if (staging.exists()) LuaUtil.rmDir(staging);
        }
        if (previous.exists()) LuaUtil.rmDir(previous);
        List<String> orphans = new ArrayList<>();
        for (String rel : before) {
            if (written.contains(rel)) continue;
            orphans.add(rel);
            if (orphans.size() >= MAX_REPORTED_ORPHANS) break;
        }
        return orphans;
    }

    private static void move(File from, File to) throws IOException {
        if (!from.renameTo(to)) throw new IOException("cannot move " + from + " to " + to);
    }

    private static void restoreMissing(File previous, File target) throws IOException {
        File[] entries = previous.listFiles();
        if (entries == null) throw new IOException("cannot read " + previous);
        for (File entry : entries) {
            if (entry.getName().equals("main.lua") || entry.getName().equals("main.luac")) continue;
            File current = new File(target, entry.getName());
            if (!current.exists()) move(entry, current);
            else if (entry.isDirectory() && current.isDirectory()) restoreMissing(entry, current);
        }
        for (String name : new String[]{"main.lua", "main.luac"}) {
            File entry = new File(previous, name);
            File current = new File(target, name);
            if (entry.exists() && !current.exists()) move(entry, current);
        }
    }

    private static void unpack(String apkPath, String entryPrefix, File destDir,
                               boolean markDexReadOnly, Set<String> written) throws IOException {
        String root = destDir.getCanonicalPath() + File.separator;
        try (ZipInputStream zis = new ZipInputStream(new FileInputStream(apkPath))) {
            byte[] buffer = new byte[8192];
            ZipEntry entry;
            while ((entry = zis.getNextEntry()) != null) {
                String entryName = entry.getName();
                if (entryName.startsWith(entryPrefix) && !entry.isDirectory()) {
                    String relativePath = entryName.substring(entryPrefix.length());
                    File targetFile = new File(destDir, relativePath);
                    if (!targetFile.getCanonicalPath().startsWith(root))
                        throw new IOException("invalid asset path " + relativePath);
                    File parentDir = targetFile.getParentFile();
                    if (parentDir == null || (!parentDir.isDirectory() && !parentDir.mkdirs()))
                        throw new IOException("cannot create " + parentDir);
                    try (FileOutputStream fos = new FileOutputStream(targetFile)) {
                        int len;
                        while ((len = zis.read(buffer)) > 0) fos.write(buffer, 0, len);
                    }
                    if (markDexReadOnly && relativePath.endsWith(".dex") && !targetFile.setReadOnly())
                        throw new IOException("cannot mark dex read-only " + relativePath);
                    written.add(relativePath);
                }
                zis.closeEntry();
            }
        }
    }

    /** destDir 下所有文件的相对路径（'/' 分隔，与 zip 条目名同形）。 */
    private static Set<String> listRelativeFiles(File destDir) {
        Set<String> out = new TreeSet<>();
        if (destDir == null || !destDir.isDirectory()) return out;
        collect(destDir, "", out);
        return out;
    }

    private static void collect(File dir, String prefix, Set<String> out) {
        File[] children = dir.listFiles();
        if (children == null) return;
        for (File c : children) {
            String rel = prefix.isEmpty() ? c.getName() : prefix + "/" + c.getName();
            if (c.isDirectory()) {
                collect(c, rel, out);
            } else {
                out.add(rel);
            }
        }
    }
}
