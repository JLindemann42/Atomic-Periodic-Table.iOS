// Gives a test machine's screen the size of a usual Mac's, so that the window opens as large as it does for people.
import CoreGraphics

let screen = CGMainDisplayID()
let modes = CGDisplayCopyAllDisplayModes(screen, nil) as? [CGDisplayMode] ?? []
print("Now \(CGDisplayPixelsWide(screen))×\(CGDisplayPixelsHigh(screen)), can be", modes.map { "\($0.width)×\($0.height)" })
if let mode = modes.filter({ $0.width <= 1920 && $0.height <= 1200 }).max(by: { $0.width * $0.height < $1.width * $1.height }) {
    var change: CGDisplayConfigRef?
    CGBeginDisplayConfiguration(&change)
    CGConfigureDisplayWithDisplayMode(change, screen, mode, nil)
    let result = CGCompleteDisplayConfiguration(change, .forSession)
    print("Set to \(mode.width)×\(mode.height):", result == .success)
}
