package com.fbooks.acceptance;

import com.android.uiautomator.core.Configurator;
import com.android.uiautomator.testrunner.UiAutomatorTestCase;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Base64;
import java.io.File;
import java.nio.file.Files;

/** 只读采集持续更新的媒体界面，不把全局空闲当作正文已就绪。 */
public final class NativeDump extends UiAutomatorTestCase {
    public void testDump() throws Exception {
        Configurator.getInstance().setWaitForIdleTimeout(0);
        File target = new File("/data/local/tmp/fbooks-system-open-window.xml");
        if (target.exists()) assertTrue("Old hierarchy could not be removed", target.delete());
        // 面板切换或刚连接无障碍时可暂时没有根；只等新层级，不等全局空闲。
        long deadline = SystemClock.uptimeMillis() + 2000;
        do {
            getUiDevice().dumpWindowHierarchy(target.getName());
            if (target.isFile()) break;
            getUiDevice().waitForWindowUpdate(null, 100);
        } while (SystemClock.uptimeMillis() < deadline);
        assertTrue("Fresh native hierarchy was not written", target.isFile());
        Bundle result = new Bundle();
        result.putString("hierarchyBase64",
                Base64.encodeToString(Files.readAllBytes(target.toPath()), Base64.NO_WRAP));
        getAutomationSupport().sendStatus(0, result);
    }
}
