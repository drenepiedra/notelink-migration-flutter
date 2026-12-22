import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = NSRect(x: 0, y: 0, width: 1100, height: 740)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.contentMinSize = NSSize(width: 400, height: 520)
    self.center()
    // Remembers the size and position of the last session.
    self.setFrameAutosaveName("NoteLinkMainWindow")

    RegisterGeneratedPlugins(registry: flutterViewController)
    DesktopBridge.register(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}
