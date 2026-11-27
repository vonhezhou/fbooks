"""只操作专用模拟器；使用新鲜原生树定位系统文件交接控件。"""

from pathlib import Path
import base64
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ADB = "/Users/von/Library/Android/sdk/platform-tools/adb"
PREFIX = [ADB, "-s", "emulator-5554"]
WINDOW = "/data/local/tmp/fbooks-system-open-window.xml"
EXPECTED_AVD = os.environ.get("FBOOKS_NATIVE_AVD_NAME", "Codex_Font_Visual_API_36")
_verified = False
_live_dump = False
_input_package = None
unavailable_snapshots = []


def parse_live_hierarchy_output(result):
    # 旧 runner 初始化中止后也可能打印 OK，必须同时验证载荷和失败回执。
    if "Test run aborted" in result or "FAILURES!!" in result:
        raise RuntimeError("Native hierarchy runner failed: " + result[:2000])
    payload = re.search(r"INSTRUMENTATION_STATUS: hierarchyBase64=([^\r\n]+)", result)
    if payload is None or "OK (1 test)" not in result:
        raise RuntimeError("Native runner did not return a fresh hierarchy")
    try:
        xml = base64.b64decode(payload.group(1), validate=True).decode("utf-8")
        root = ET.fromstring(xml)
    except (ValueError, UnicodeError, ET.ParseError) as error:
        raise RuntimeError("Invalid native hierarchy payload") from error
    if root.tag != "hierarchy" or root.find(".//node") is None:
        raise RuntimeError("Native hierarchy contains no window nodes")
    return xml


def enable_live_dump():
    """需先部署 tool/android_live_ui_dump 的只读 shell runner。"""
    global _live_dump
    _live_dump = True


def require_input_package(package):
    """阅读器驱动限定输入目标；系统文件选择器驱动保持独立。"""
    global _input_package
    _input_package = package


def foreground_package():
    result = adb("shell", "dumpsys", "activity", "activities")
    match = re.search(r"topResumedActivity=ActivityRecord\{[^\n]* u\d+ ([^/\s]+)/", result)
    return match.group(1) if match else None


def adb(*args):
    global _verified
    if not _verified:
        assert EXPECTED_AVD in {"Codex_Font_Visual_API_36", "Codex_Audio_UI_API_36_20261127"}
        name = subprocess.check_output(PREFIX + ["emu", "avd", "name"], text=True)
        assert name.splitlines()[0] == EXPECTED_AVD
        _verified = True
    if _input_package is not None and args[:2] == ("shell", "input"):
        actual = foreground_package()
        if actual != _input_package:
            raise RuntimeError("Native input refused for foreground package: " + str(actual))
    return subprocess.check_output(
        PREFIX + list(args), text=True, stderr=subprocess.STDOUT
    )


def dump():
    # dump 可能返回成功退出码但没有新根节点，必须先删旧文件并检查回执。
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        adb("shell", "rm", "-f", WINDOW)
        if _live_dump:
            result = adb(
                "shell", "CLASSPATH=/system/framework/uiautomator.jar:"
                "/system/framework/android.test.base.jar:/system/framework/android.test.runner.jar:"
                "/data/local/tmp/fbooks-native-live-dump.jar",
                "app_process", "/system/bin", "com.android.commands.uiautomator.Launcher",
                "runtest", "-c", "com.fbooks.acceptance.NativeDump",
                "-e", "jars", ":/data/local/tmp/fbooks-native-live-dump.jar",
            )
            xml = parse_live_hierarchy_output(result)
            ready = True
        else:
            result = adb("shell", "uiautomator", "dump", WINDOW)
            ready = "dumped to:" in result
        if ready:
            if not _live_dump:
                xml = adb("shell", "cat", WINDOW)
            root = ET.fromstring(xml)
            Path("/private/tmp/fbooks-system-open-android-last-tree.xml").write_text(xml)
            return root
        # 仅等待新窗口可访问，不重发任何点击，也不复用之前的 XML。
        unavailable_snapshots.append(result.strip())
        time.sleep(0.2)
    raise RuntimeError("Fresh native UI snapshot unavailable: " + result)


def click(label, resource_id=None):
    deadline = time.monotonic() + 2
    previous = None
    stable = 0
    while True:
        nodes = [
            node for node in dump().iter("node")
            if (node.get("text") == label or node.get("content-desc") == label)
            and (resource_id is None or node.get("resource-id") == resource_id)
        ]
        if not nodes:
            # runner 刚连接时可先得到只有宿主容器的树；只读等待语义重新发布。
            if _live_dump and time.monotonic() < deadline:
                previous = None
                stable = 0
                time.sleep(0.15)
                continue
            raise RuntimeError("Missing native control: " + label)
        node = nodes[0]
        # 实时树不等待全局 idle；底部面板动画期间须先确认落点稳定。
        geometry = (node.get("bounds"), node.get("enabled"))
        stable = stable + 1 if geometry == previous else 1
        previous = geometry
        if not _live_dump or stable >= 3:
            break
        if time.monotonic() >= deadline:
            raise RuntimeError("Native control is still moving: " + label)
        time.sleep(0.15)
    assert node.get("enabled") == "true", "Native control disabled"
    x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", node.get("bounds")))
    x, y = (x1 + x2) // 2, (y1 + y2) // 2
    assert 0 < x < 1080 and 63 < y < 2337
    adb("shell", "input", "tap", str(x), str(y))


def tree():
    for node in dump().iter("node"):
        if node.get("text") or node.get("content-desc"):
            print({
                key: node.get(key)
                for key in ["text", "content-desc", "resource-id", "class", "bounds"]
                if node.get(key) and node.get("password") != "true"
            })


if __name__ == "__main__":
    if sys.argv[1] == "click":
        click(sys.argv[2])
    tree()
