package io.github.zhihulite.hydrogen.lua.util;

import io.github.zhihulite.hydrogen.lua.runtime.LuaLog;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

public class LuaUtil {

    private static final int BUFFER_SIZE = 8192;

    private static final char[] HEX_DIGITS = "0123456789abcdef".toCharArray();

    /** 入口脚本是否就位：.lua 或同名 .luac 存在。 */
    public static boolean luaEntryExists(File luaFile) {
        if (luaFile == null) return false;
        if (luaFile.isFile()) return true;
        String path = luaFile.getPath();
        return path.endsWith(".lua") && new File(path + "c").isFile();
    }

    /** 目录的 require 搜索路径，?.lua 排在 ?.luac 前。 */
    public static String buildLuaPath(String dir) {
        return String.join(";", dir + "/?.lua", dir + "/?/init.lua",
                dir + "/?.luac", dir + "/?/init.luac");
    }

    /** 读空 input 但不关闭它——流的所有权归调用方。 */
    public static byte[] readAll(InputStream input) throws IOException {
        try (ByteArrayOutputStream out = new ByteArrayOutputStream(BUFFER_SIZE * 128)) {
            byte[] buf = new byte[BUFFER_SIZE];
            int read;
            while ((read = input.read(buf)) != -1) {
                out.write(buf, 0, read);
            }
            return out.toByteArray();
        }
    }

    /** ByteBuffer [0, limit) 的全部字节，不改变原 buffer 的 position/limit。 */
    public static byte[] readAll(ByteBuffer buffer) {
        ByteBuffer dup = buffer.duplicate();
        dup.position(0);
        byte[] out = new byte[dup.remaining()];
        dup.get(out);
        return out;
    }

    public static boolean copyFile(String src, String dest) {
        try (InputStream in = new FileInputStream(src);
             OutputStream out = new FileOutputStream(dest)) {
            return copyFile(in, out);
        } catch (IOException e) {
            LuaLog.i("copyFile: " + e.getMessage());
            return false;
        }
    }

    /** 读写两侧流都不关闭，失败返回 false。 */
    public static boolean copyFile(InputStream in, OutputStream out) {
        try {
            byte[] buf = new byte[BUFFER_SIZE];
            int read;
            while ((read = in.read(buf)) != -1) {
                out.write(buf, 0, read);
            }
            return true;
        } catch (IOException e) {
            LuaLog.i("copyFile: " + e.getMessage());
            return false;
        }
    }

    public static boolean rmDir(File file) {
        if (file.isDirectory()) {
            File[] children = file.listFiles();
            if (children != null) {
                for (File child : children) rmDir(child);
            }
        }
        file.setWritable(true);
        return file.delete();
    }

    /** 字节数据的 MD5 十六进制摘要（小写）。 */
    @SuppressWarnings("unused")
    public static String md5(byte[] data) {
        if (data == null) return null;
        try {
            byte[] hash = MessageDigest.getInstance("MD5").digest(data);
            return toHex(hash);
        } catch (NoSuchAlgorithmException e) {
            LuaLog.e("LuaUtil", e);
            return null;
        }
    }

    private static String toHex(byte[] bytes) {
        StringBuilder sb = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) {
            sb.append(HEX_DIGITS[(b >> 4) & 0xF]).append(HEX_DIGITS[b & 0xF]);
        }
        return sb.toString();
    }
}
