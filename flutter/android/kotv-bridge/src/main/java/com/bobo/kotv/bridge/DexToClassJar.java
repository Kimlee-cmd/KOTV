package com.bobo.kotv.bridge;

import java.io.File;

/**
 * Android 宿主 stub：桌面那份 {@code DexToClassJar} 依赖 dex2jar（com.googlecode.d2j），
 * 只在桌面 JVM 的 URLClassLoader 路径上需要。
 *
 * <p>Android 侧站点 jar 直接走 {@code JarLoader.ensureSiteDexJar} + {@code DexClassLoader}，
 * 不会进入这里。保留同名同签名，只为让共享源码 {@code SpiderBridge} 编译通过。
 */
final class DexToClassJar {

    private DexToClassJar() {
    }

    static File ensureClassJar(File src) throws Exception {
        throw new UnsupportedOperationException(
                "DexToClassJar is desktop-only; Android loads site jars via DexClassLoader");
    }
}
