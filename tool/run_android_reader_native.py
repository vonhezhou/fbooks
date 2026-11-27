"""记录隔离 Android 阅读器的原生操作；不调用 Flutter 控件回调。"""

import argparse
import json
from pathlib import Path
import re
import time
import xml.etree.ElementTree as ET

import android_system_open_native_ui as ui


def enter_text(value):
    # 空标签也会匹配根节点，必须按原生编辑框类型定位并核对唯一性。
    nodes = [
        node for node in ui.dump().iter("node")
        if node.get("class") == "android.widget.EditText"
        and node.get("enabled") == "true"
    ]
    if len(nodes) != 1:
        raise RuntimeError("Expected exactly one enabled native text field")
    node = nodes[0]
    x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", node.get("bounds")))
    x, y = (x1 + x2) // 2, (y1 + y2) // 2
    if not (0 < x < 1080 and 63 < y < 2337):
        raise RuntimeError("Native text field is outside the viewport")
    ui.adb("shell", "input", "tap", str(x), str(y))
    # 当前模拟器 Ctrl+A 不会全选；按实际长度逐字删除，输入后再次读取。
    ui.adb("shell", "input", "keyevent", "123")
    if node.get("text"):
        ui.adb("shell", "input", "keyevent", *(["67"] * len(node.get("text"))))
    ui.adb("shell", "input", "text", value)
    if not any(
        node.get("class") == "android.widget.EditText" and node.get("text") == value
        for node in ui.dump().iter("node")
    ):
        raise RuntimeError("Native text field does not contain the requested value")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expect-reader", help="操作后必须实际进入的书籍 ID")
    parser.add_argument("--expect-text", help="原生树必须出现的正文片段")
    parser.add_argument("--live-ui", action="store_true", help="媒体时钟持续更新时使用已部署的只读 runner")
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--click")
    action.add_argument("--text", help="仅支持不含空格的 ASCII 字母数字")
    action.add_argument("--swipe", nargs=5, type=int, metavar=("X1", "Y1", "X2", "Y2", "MS"))
    action.add_argument("--key", type=int, choices=[21, 22, 24, 25, 92, 93])
    args = parser.parse_args()
    if args.click == "":
        parser.error("--click requires a nonempty native label")
    if args.text is not None and not re.fullmatch(r"[A-Za-z0-9]+", args.text):
        parser.error("--text must contain only ASCII letters and digits")
    if args.live_ui:
        ui.enable_live_dump()
    ui.require_input_package("com.github.vonhezhou.fbooks.systemOpenAcceptance")
    if args.swipe is not None:
        x1, y1, x2, y2, duration = args.swipe
        if not (0 < x1 < 1080 and 0 < x2 < 1080 and 63 < y1 < 2337
                and 63 < y2 < 2337 and 0 < duration <= 5000):
            parser.error("--swipe must stay inside the dedicated emulator viewport")
    action_error = None
    try:
        if args.swipe is not None:
            ui.adb("shell", "input", "swipe", *map(str, args.swipe))
        if args.key is not None:
            ui.adb("shell", "input", "keyevent", str(args.key))
        if args.click is not None:
            ui.click(args.click)
        if args.text is not None:
            enter_text(args.text)
    except Exception as error:
        # 守卫拒绝和未找到目标也保留现场；采集不再发送输入。
        action_error = error
    root = ui.dump()
    state = json.loads(ui.adb(
        "shell", "run-as", "com.github.vonhezhou.fbooks.systemOpenAcceptance",
        "cat", "files/system-open-native-20261127-01/state.json",
    ))
    result = {
        "time": time.time(),
        "avd": ui.EXPECTED_AVD,
        "expectedReader": args.expect_reader,
        "expectedNativeText": args.expect_text,
        "waitForGlobalIdle": not args.live_ui,
        "foregroundPackage": ui.foreground_package(),
        "action": {"click": args.click, "text": args.text, "swipe": args.swipe, "key": args.key},
        "actionError": None if action_error is None else {
            "type": type(action_error).__name__, "message": str(action_error),
        },
        "tree": ET.tostring(root, encoding="unicode"),
        "state": state,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2))
    print(json.dumps({
        "output": str(args.output), "pid": state["pid"],
        "nodePreviews": [
            {key: (node.get(key) or "")[:300] for key in ("text", "content-desc", "bounds")}
            for node in root.iter("node") if node.get("text") or node.get("content-desc")
        ],
    }, ensure_ascii=False))
    if action_error is not None:
        raise action_error
    if (args.expect_reader is not None or args.expect_text is not None) and (
        result["foregroundPackage"] != "com.github.vonhezhou.fbooks.systemOpenAcceptance"
    ):
        raise RuntimeError("The expected application is not in the foreground; snapshot retained")
    if args.expect_reader is not None and not any(
        reader.get("id") == args.expect_reader for reader in state["readers"]
    ):
        raise RuntimeError("The expected reader was not opened; snapshot retained")
    if args.expect_text is not None and not any(
        args.expect_text in (node.get("text") or node.get("content-desc") or "")
        for node in root.iter("node")
    ):
        raise RuntimeError("Expected native content is absent; snapshot retained")


if __name__ == "__main__":
    main()
