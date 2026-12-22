// Print the CGWindowID of the Emacs frame (the named, full-size window owned by the app), so
// inspect.sh can photograph it with `screencapture -l` even when another app covers it or it sits
// on another display.  Emacs also owns menu-bar strips, tooltips and a dock tile; those are skipped.
import CoreGraphics
import Foundation
let wanted = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Emacs"
guard let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { exit(2) }
var best: (id: Int, area: Double)? = nil
for w in list {
  let owner = w[kCGWindowOwnerName as String] as? String ?? ""
  let layer = w[kCGWindowLayer as String] as? Int ?? 0
  let name = w[kCGWindowName as String] as? String ?? ""
  let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
  let h = b["Height"] as? Double ?? 0, wd = b["Width"] as? Double ?? 0
  guard owner == wanted, layer == 0, h > 100, !name.isEmpty, let id = w[kCGWindowNumber as String] as? Int else { continue }
  if best == nil || h * wd > best!.area { best = (id, h * wd) }
}
if let b = best { print(b.id); exit(0) }
exit(1)
