import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var widgetChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.setFrame(NSRect(origin: frame.origin, size: NSSize(width: 1180, height: 760)), display: true)
    self.title = "圈个日子"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    widgetChannel = NiceDayWidgetBridge.register(
      with: flutterViewController.engine.binaryMessenger
    )

    super.awakeFromNib()
  }
}
