"""通过专用模拟器 Files 与 SAF 实际交接文件，观察正式接收及阅读状态。"""

import argparse
import hashlib
import json
from pathlib import Path
import re
import time
import urllib.parse

import android_system_open_native_ui as ui

BUNDLE = "com.github.vonhezhou.fbooks.systemOpenAcceptance"
FOLDER = "FbooksSystemOpen20261127"
STATE = "files/system-open-native-20261127-01/state.json"


def state():
    return json.loads(ui.adb("shell", "run-as", BUNDLE, "cat", STATE))


def top_activity():
    # 活动切换期间允许暂时没有前台行，交给原有有界等待，不冒充接收成功。
    return next((line for line in ui.adb("shell", "dumpsys", "activity", "activities").splitlines()
                 if "topResumedActivity=" in line), "")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True)
    parser.add_argument("--format", required=True)
    parser.add_argument("--count", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--saf", action="store_true")
    parser.add_argument("--expected-text")
    parser.add_argument("--expected-book-id")
    args = parser.parse_args()
    assert re.fullmatch(r"(?:0[1-9]|1[01])-[a-z0-9-]+\.(?:txt|html|md|mobi|azw3|fb2|mp3|m4a|m4b)", args.source)
    assert args.output.resolve().is_relative_to(Path("/private/tmp/fbooks-system-open-android-native-20261127"))
    args.output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256((Path("/private/tmp/fbooks-system-open-samples-20261127") / args.source).read_bytes()).hexdigest()
    content_identity = f"fbooks-shared://sha256/{args.format}/{digest}"
    before = state()
    previous = {event["id"] for event in before["systemEvents"] if event["kind"] == "request"}
    actions = []
    activity_observations = []
    try:
        ui.adb("shell", "am", "start", "-n", "com.google.android.documentsui/com.android.documentsui.files.FilesActivity")
        for _ in range(4):
            root = ui.dump()
            crumbs = [node.get("text") for node in root.iter("node")
                      if (node.get("resource-id") or "").endswith("/breadcrumb_text")]
            assert (crumbs and crumbs[-1] == FOLDER) or any(
                node.get("text") == "Files in " + FOLDER for node in root.iter("node")), crumbs
            if any(node.get("resource-id") == "com.google.android.documentsui:id/action_mode_close_button"
                   for node in root.iter("node")):
                ui.click("Cancel", resource_id="com.google.android.documentsui:id/action_mode_close_button")
                actions.append("left previous Files selection mode")
                root = ui.dump()
            targets = [node for node in root.iter("node")
                       if node.get("text") == args.source and node.get("resource-id") == "android:id/title"]
            if targets:
                x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", targets[0].get("bounds")))
                if 63 < (y1 + y2) / 2 < 2337:
                    break
            numbers = [int(node.get("text")[:2]) for node in root.iter("node")
                       if re.match(r"\d\d-", node.get("text") or "")]
            upward = bool(numbers and int(args.source[:2]) < min(numbers))
            ui.adb("shell", "input", "swipe", "800", "800" if upward else "2000",
                   "800", "2000" if upward else "800", "400")
            actions.append({"scroll": "up" if upward else "down"})
        ui.click(args.source, resource_id="android:id/title")
        actions.append({"openFromFiles": args.source})
        deadline = time.monotonic() + 10
        handled = False
        phase = "after source tap"
        while time.monotonic() < deadline:
            top = top_activity()
            observation = {"phase": phase, "activity": top.strip()}
            if not activity_observations or activity_observations[-1] != observation:
                activity_observations.append(observation)
            if "ResolverActivity" in top or "ChooserActivity" in top:
                if not handled:
                    recommended = any(node.get("text") == "Open with Fbooks System Open Android"
                                      for node in ui.dump().iter("node"))
                    if not recommended:
                        ui.click("Fbooks System Open Android")
                    ui.click("Just once")
                    actions.append("selected isolated app just once")
                    handled = True
                    # 接收窗口的十秒从实际交接输入后开始，不包含系统菜单操作。
                    phase = "after just once"
                    deadline = time.monotonic() + 10
            elif BUNDLE in top or "com.android.documentsui.picker.PickActivity" in top:
                break
            time.sleep(0.1)
        else:
            raise RuntimeError("Files did not reach the receiver")
        if args.saf:
            deadline = time.monotonic() + 10
            while "com.android.documentsui.picker.PickActivity" not in top_activity():
                if time.monotonic() > deadline:
                    raise RuntimeError("Expected SAF folder selection")
                time.sleep(0.1)
            root = ui.dump()
            crumbs = [node.get("text") for node in root.iter("node")
                      if (node.get("resource-id") or "").endswith("/breadcrumb_text")]
            if crumbs == ["sdk_gphone64_arm64"]:
                ui.click("Download", resource_id="android:id/title")
                ui.click(FOLDER, resource_id="android:id/title")
            elif crumbs == ["sdk_gphone64_arm64", "Download"]:
                ui.click(FOLDER, resource_id="android:id/title")
            else:
                assert crumbs == ["sdk_gphone64_arm64", "Download", FOLDER], crumbs
            for label in ["USE THIS FOLDER", "ALLOW", args.source]:
                ui.click(label)
                actions.append(label)
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            current = state()
            (args.output / "state.json").write_text(json.dumps(current, ensure_ascii=False, indent=2))
            if len(current["publications"]) > args.count:
                raise RuntimeError(f"Expected {args.count} books, observed {len(current['publications'])}")
            requests = [event for event in current["systemEvents"]
                        if event["kind"] == "request" and event["id"] not in previous
                        and any(Path(urllib.parse.unquote(urllib.parse.urlparse(url).path)).name == args.source
                                for url in event["urls"])]
            finished = {event["id"] for event in current["systemEvents"]
                        if event["kind"] == "finish" and event["succeeded"]}
            target_ids = {book["id"] for book in current["publications"]
                          if any(url == content_identity or
                                 Path(urllib.parse.unquote(urllib.parse.urlparse(url).path)).name == args.source
                                 for url in book["assets"])}
            readers = [reader for reader in current["readers"]
                       if reader.get("format") == args.format
                       and reader.get("id") in target_ids
                       and (not args.expected_book_id or reader.get("id") == args.expected_book_id)]
            ready = any(re.fullmatch(r"/ \d+", text) if args.format != "audio"
                        else re.fullmatch(r"\d+:\d\d:\d\d / \d+:\d\d:\d\d", text)
                        and not text.endswith("/ 0:00:00") for text in current["visibleTexts"])
            if args.expected_text:
                ready = ready and any(args.expected_text in text for text in current["visibleTexts"])
            if len(current["publications"]) == args.count and readers and ready and any(
                    request["id"] in finished for request in requests):
                assert not current["frameworkErrors"]
                assert not any("Audio unavailable." in text or "Unable to open this publication." in text
                               for text in current["visibleTexts"])
                assert str(current["pid"]) in ui.adb("shell", "pidof", BUNDLE).split()
                (args.output / "report.json").write_text(json.dumps({
                    "actions": actions, "snapshotWaits": ui.unavailable_snapshots,
                    "activityObservations": activity_observations,
                    "state": current, "request": requests[-1],
                }, ensure_ascii=False, indent=2))
                print(json.dumps({"source": args.source, "pid": current["pid"], "count": args.count, "readers": readers}))
                return
            time.sleep(0.2)
        raise RuntimeError("System request and reader did not reach the expected state")
    except Exception as error:
        (args.output / "failure.json").write_text(json.dumps({
            "error": str(error), "errorType": type(error).__name__,
            "actions": actions, "snapshotWaits": ui.unavailable_snapshots,
            "activityObservations": activity_observations,
        }, ensure_ascii=False, indent=2))
        raise


if __name__ == "__main__":
    main()
