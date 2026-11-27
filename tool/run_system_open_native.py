"""从专用 iOS 模拟器 Files 菜单交接文件，核对正式通道与页面。"""

import argparse
import json
from pathlib import Path
import re
import subprocess
import time
import urllib.parse
import urllib.request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--sample", required=True)
    parser.add_argument("--format", required=True)
    parser.add_argument("--count", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--wda-session", required=True)
    parser.add_argument("--expect-rejection", action="store_true")
    parser.add_argument("--expected-text")
    parser.add_argument("--select-resources", action="store_true")
    args = parser.parse_args()
    if not args.sample.startswith(tuple(f"{i:02d}-" for i in range(1, 12))):
        raise ValueError("Expected an isolated acceptance sample")
    args.output.mkdir(parents=True, exist_ok=False)
    simulator = "44527D82-470D-4556-8B33-B871CFA5AE1F"
    bundle = "com.github.vonhezhou.fbooks.systemOpenAcceptance"
    container = Path(subprocess.check_output(
        ["xcrun", "simctl", "get_app_container", simulator, bundle, "data"],
        text=True,
    ).strip())
    state_path = container / "Library/Application Support/system-open-native-20261127-01/state.json"
    actions = []
    previous_ids = set()
    if state_path.exists():
        previous_ids = {event["id"] for event in json.loads(state_path.read_text())["systemEvents"]
                        if event["kind"] == "request"}

    def call(path, body=None):
        request = urllib.request.Request(
            "http://127.0.0.1:18124/session/" + args.wda_session + path,
            data=None if body is None else json.dumps(body).encode(),
            headers={"Content-Type": "application/json"},
        )
        result = json.load(urllib.request.urlopen(request, timeout=30))["value"]
        if isinstance(result, dict) and result.get("error"):
            raise RuntimeError(result)
        return result

    def element(predicate):
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            matches = call("/elements", {"using": "predicate string", "value": predicate})
            if matches:
                return matches[0].get("ELEMENT") or matches[0]["element-6066-11e4-a52e-4f735466cecf"]
            time.sleep(0.1)
        raise RuntimeError("Native element not reached: " + predicate)

    def click(label):
        target = element("type == 'XCUIElementTypeButton' AND visible == true AND label == " + json.dumps(label, ensure_ascii=False))
        call("/element/" + target + "/click", {})
        actions.append({"click": label})

    try:
        call("/wda/apps/activate", {"bundleId": "com.apple.DocumentsApp"})
        target = element("type == 'XCUIElementTypeCell' AND name BEGINSWITH " + json.dumps(args.sample))
        rect = call("/element/" + target + "/rect")
        # 先后两次几何一致，且中心不在导航栏或底部标签栏中，才发原生长按。
        time.sleep(0.1)
        assert call("/element/" + target + "/rect") == rect
        x = rect["x"] + rect["width"] / 2
        y = rect["y"] + rect["height"] / 2
        assert 0 < x < 402 and 171 < y < 791, rect
        call("/wda/touchAndHold", {"x": x, "y": y, "duration": 1.1})
        actions.append({"longPress": args.sample, "rect": rect})
        click("打开方式")
        click("Fbooks System Open V2")
        if args.select_resources:
            element("type == 'XCUIElementTypeButton' AND label == '打开'")
            folder_header = "type == 'XCUIElementTypeButton' AND name == 'Fbooks Open Samples, 操作菜单'"
            current = call("/elements", {"using": "predicate string", "value": folder_header})
            if not current:
                click("浏览")
                folder = element("type == 'XCUIElementTypeCell' AND name == 'Fbooks Open Samples, Container'")
                call("/element/" + folder + "/click", {})
            actions.append({"resourceFolder": "Fbooks Open Samples"})
            element(folder_header)
            click("打开")
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            if state_path.exists():
                state = json.loads(state_path.read_text())
                (args.output / "state.json").write_text(json.dumps(state, ensure_ascii=False, indent=2))
                requests = [event for event in state["systemEvents"] if event["kind"] == "request" and event["id"] not in previous_ids
                            and any(Path(urllib.parse.unquote(urllib.parse.urlparse(url).path)).name.startswith(args.sample)
                                    for url in event["urls"])]
                finished = {event["id"] for event in state["systemEvents"]
                            if event["kind"] == "finish" and event["succeeded"] == (not args.expect_rejection)}
                matching = [request for request in requests if request["id"] in finished]
                target_ids = {book["id"] for book in state["publications"]
                              if any(Path(urllib.parse.unquote(urllib.parse.urlparse(url).path)).name.startswith(args.sample)
                                     for url in book["assets"])}
                readers = [reader for reader in state["readers"]
                           if reader.get("format") == args.format and reader.get("id") in target_ids]
                content_ready = args.expect_rejection or any(
                    re.fullmatch(r"/ \d+", text) if args.format != "audio"
                    else re.fullmatch(r"\d+:\d\d:\d\d / \d+:\d\d:\d\d", text)
                    and not text.endswith("/ 0:00:00")
                    for text in state["visibleTexts"])
                if args.expected_text:
                    content_ready = content_ready and any(
                        args.expected_text in text for text in state["visibleTexts"])
                if matching and len(state["publications"]) == args.count and (readers or args.expect_rejection) and content_ready:
                    assert not state["frameworkErrors"], state["frameworkErrors"]
                    if args.expect_rejection:
                        assert any("不支持" in text or "失败" in text or "加密" in text or "无法" in text
                                   for text in state["visibleTexts"]), state["visibleTexts"]
                    report = {"sample": args.sample, "result": "passed", "actions": actions,
                              "request": matching[-1], "state": state}
                    (args.output / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2))
                    print(json.dumps({"sample": args.sample, "pid": state["pid"], "count": args.count, "readers": readers}))
                    return
            time.sleep(0.2)
        raise RuntimeError("System request, import, and reader did not reach the expected state")
    except Exception as error:
        (args.output / "failure.json").write_text(json.dumps({"error": str(error), "actions": actions}, ensure_ascii=False, indent=2))
        raise


if __name__ == "__main__":
    main()
