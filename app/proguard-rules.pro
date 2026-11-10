# R8 仅抹除调试元数据，不压缩/不优化/不混淆任何类。
# Lua 经 luajava 桥接的 Java 类（如 com.norman.webviewup）不在 Java 调用图内，
# 一旦 shrink 会被误删，因此完整保留所有类。
-dontshrink
-dontoptimize
-dontobfuscate
-keep class ** { *; }

-dontwarn java.lang.ProcessHandle$Info
-dontwarn java.lang.ProcessHandle
-dontwarn java.lang.Thread$Builder$OfVirtual
-dontwarn javax.lang.model.element.Modifier

-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,SourceFile,LineNumberTable
