// 仅供隔离验收驱动：确认源／目标窗口归属后发送真实系统鼠标拖放。
import Foundation
import CoreGraphics

func refuse(_ message: String) -> Never {
  FileHandle.standardError.write(Data((message + "\n").utf8))
  exit(2)
}

let values = CommandLine.arguments.dropFirst().compactMap(Double.init)
guard values.count == 6, CGPreflightPostEventAccess() else {
  refuse("Native input permission or coordinates unavailable")
}
let start = CGPoint(x: values[0], y: values[1])
let end = CGPoint(x: values[2], y: values[3])
let sourcePid = Int(values[4])
let targetPid = Int(values[5])
guard let windows = CGWindowListCopyWindowInfo(
  [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
) as? [[String: Any]] else { refuse("Window ordering unavailable") }
func topWindow(at point: CGPoint) -> [String: Any]? {
  windows.first { window in
    guard let bounds = window[kCGWindowBounds as String] as? [String: Any],
      let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
      let alpha = window[kCGWindowAlpha as String] as? Double else { return false }
    return alpha > 0 && rect.contains(point)
  }
}
guard let sourceWindow = topWindow(at: start),
  sourceWindow[kCGWindowOwnerPID as String] as? Int == sourcePid,
  let targetWindow = topWindow(at: end),
  targetWindow[kCGWindowOwnerPID as String] as? Int == targetPid,
  let level = targetWindow[kCGWindowLayer as String] as? Int, level > 0
else { refuse("Source or floating acceptance target is obscured; no mouse events sent") }

let source = CGEventSource(stateID: .hidSystemState)
func post(_ kind: CGEventType, _ point: CGPoint) {
  guard let event = CGEvent(
    mouseEventSource: source, mouseType: kind,
    mouseCursorPosition: point, mouseButton: .left
  ) else { fatalError("Event creation failed") }
  event.post(tap: .cghidEventTap)
}
post(.mouseMoved, start)
Thread.sleep(forTimeInterval: 0.1)
post(.leftMouseDown, start)
Thread.sleep(forTimeInterval: 0.12)
for step in 1...30 {
  let t = Double(step) / 30
  post(.leftMouseDragged, CGPoint(
    x: start.x + (end.x - start.x) * t,
    y: start.y + (end.y - start.y) * t
  ))
  Thread.sleep(forTimeInterval: 0.02)
}
Thread.sleep(forTimeInterval: 0.15)
post(.leftMouseUp, end)
print("Native Finder drag: \(start) -> \(end); sourcePID=\(sourcePid), targetPID=\(targetPid), layer=\(level)")
