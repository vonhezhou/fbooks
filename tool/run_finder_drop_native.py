"""核对隔离窗口、原件及图标位置后，从 Finder 执行真实鼠标拖放。"""

import argparse
import json
from pathlib import Path
import subprocess
import time
import urllib.parse


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", choices=["drag source, one.txt", "drag source two.txt", "unsupported.cbr", "canonical source.txt"], required=True)
    parser.add_argument("--count", type=int, choices=range(1, 5), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expect-existing", action="store_true")
    parser.add_argument("--expect-unsupported", action="store_true")
    args = parser.parse_args()
    assert args.output.resolve().is_relative_to(Path("/private/tmp/fbooks-finder-drop-native-20261127"))
    args.output.mkdir(parents=True, exist_ok=False)
    original = Path("/private/tmp/fbooks-finder-drop-input-20261127") / args.source
    expected = {
        "drag source, one.txt": b"Finder native drag one 20261127.\n",
        "drag source two.txt": b"Finder native drag two 20261127.\n",
        "unsupported.cbr": b"Unsupported native drag fixture 20261127.\n",
        "canonical source.txt": b"Finder canonical path recovery 20261127.\n",
    }[args.source]
    assert not (args.expect_existing and args.expect_unsupported)
    assert args.expect_unsupported == (args.source == "unsupported.cbr")
    assert original.read_bytes() == expected
    state_path = Path(
        "/Users/von/Library/Containers/com.github.vonhezhou.fbooks.systemOpenAcceptance/"
        "Data/Library/Application Support/com.github.vonhezhou.fbooks.systemOpenAcceptance/"
        "system-open-native-20261127-01/state.json"
    )
    before = json.loads(state_path.read_text())
    (args.output / "before.json").write_text(json.dumps(before, ensure_ascii=False, indent=2))
    assert before["dropTargets"] == [{"x": 0.0, "y": 0.0, "width": 800.0, "height": 600.0}]
    script = '''on run argv
tell application "System Events" to tell process "FbooksSystemOpenAcceptance"
 set frontmost to true
 set position of window 1 to {800, 180}
 set size of window 1 to {800, 600}
end tell
tell application "Finder" to select (POSIX file (item 1 of argv) as alias)
tell application "System Events" to tell process "Finder"
 set frontmost to true
 perform action "AXRaise" of window "fbooks-finder-drop-input-20261127"
end tell
repeat 100 times
 tell application "System Events" to tell process "Finder" to set ready to frontmost
 if ready then exit repeat
 delay 0.1
end repeat
if not ready then error "Finder not foreground"
tell application "System Events" to tell process "Finder"
 set fileList to outline 1 of scroll area 1 of splitter group 1 of splitter group 1 of window "fbooks-finder-drop-input-20261127"
 set chosen to first row of fileList whose selected is true
 if value of text field 1 of UI element 1 of chosen is not (item 2 of argv) then error "Wrong source"
 set pos to position of image 1 of UI element 1 of chosen
 set sz to size of image 1 of UI element 1 of chosen
 return {(item 1 of pos) + (item 1 of sz) / 2, (item 2 of pos) + (item 2 of sz) / 2, unix id}
end tell
end run'''
    try:
        coordinates = subprocess.check_output(["osascript", "-e", script, str(original), args.source], text=True).strip()
        x, y, finder_pid = [float(value.strip()) for value in coordinates.split(",")]
        event = subprocess.check_output(
            ["/usr/bin/swift", str(Path(__file__).with_name("finder_drop_native.swift")),
             str(x), str(y), "1200", "480", str(int(finder_pid)), str(before["pid"])],
            text=True,
        )
        (args.output / "native-event.txt").write_text(event)
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            state = json.loads(state_path.read_text())
            (args.output / "state.json").write_text(json.dumps(state, ensure_ascii=False, indent=2))
            existing_ready = not args.expect_existing or any(
                "已添加 0 项，1 项已在书库中" in text for text in state["visibleTexts"])
            unsupported_ready = not args.expect_unsupported or any(
                "0 项已在书库中，1 项不受支持" in text for text in state["visibleTexts"])
            if len(state["publications"]) == args.count and existing_ready and unsupported_ready:
                assert state["pid"] == before["pid"] and not state["frameworkErrors"]
                matching = [book for book in state["publications"] if any(
                    Path(urllib.parse.unquote(urllib.parse.urlparse(url).path)) == original
                    for url in book["assets"])]
                assert len(matching) == (0 if args.expect_unsupported else 1)
                copies = [Path(urllib.parse.unquote(urllib.parse.urlparse(url).path))
                          for book in matching for url in book["assets"] if url.startswith("file:")]
                if not args.expect_unsupported:
                    assert any(copy != original and copy.read_bytes() == expected for copy in copies)
                if args.expect_existing or args.expect_unsupported:
                    assert {book["id"] for book in state["publications"]} == {
                        book["id"] for book in before["publications"]}
                assert original.read_bytes() == expected
                (args.output / "report.json").write_text(json.dumps({"nativeEvent": event, "source": str(original), "state": state}, ensure_ascii=False, indent=2))
                print(json.dumps({"source": args.source, "count": args.count, "pid": state["pid"]}))
                return
            time.sleep(0.2)
        raise RuntimeError("Finder drag did not import the expected file")
    except Exception as error:
        (args.output / "failure.json").write_text(json.dumps({"error": str(error)}, ensure_ascii=False, indent=2))
        raise


if __name__ == "__main__":
    main()
