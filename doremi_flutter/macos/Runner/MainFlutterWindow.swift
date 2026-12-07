import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  private var isFloatingOnTop: Bool = true
  private var currentMode: String = "studio" // Starts directly in full studio mode so user immediately sees the full 3D studio
  private var studioFrame: NSRect = .zero
  private var channel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.delegate = self
    
    let screenRect = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    
    // Save studio deskboard dimensions
    let deskboardWidth: CGFloat = 450
    let deskboardHeight: CGFloat = 760
    let studioOriginX = max(40, screenRect.maxX - deskboardWidth - 30)
    let studioOriginY = max(40, screenRect.minY + 40)
    self.studioFrame = NSRect(x: studioOriginX, y: studioOriginY, width: deskboardWidth, height: deskboardHeight)

    // Direct Pure Frameless Companion Size & Position
    let petWidth: CGFloat = 240
    let petHeight: CGFloat = 340
    let petOriginX = screenRect.maxX - petWidth - 30
    let petOriginY = screenRect.minY + 40
    let petFrame = NSRect(x: petOriginX, y: petOriginY, width: petWidth, height: petHeight)
    
    flutterViewController.backgroundColor = .clear
    self.contentViewController = flutterViewController
    self.setFrame(studioFrame, display: true)

    // 100% Frameless Transparent Desktop Avatar Styling
    self.title = "🎀 Doremi AI"
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.styleMask.insert(.titled)
    self.styleMask.insert(.closable)
    self.styleMask.insert(.miniaturizable)
    self.styleMask.insert(.resizable)
    
    // Pure transparency and borderless configuration
    self.isMovableByWindowBackground = true
    self.level = .floating
    self.backgroundColor = NSColor.clear
    self.isOpaque = false
    self.hasShadow = false

    // Hide window titlebar buttons so DoreMi floats purely without frames
    self.standardWindowButton(.closeButton)?.isHidden = true
    self.standardWindowButton(.miniaturizeButton)?.isHidden = true
    self.standardWindowButton(.zoomButton)?.isHidden = true

    // Register Flutter Generated Plugins
    RegisterGeneratedPlugins(registry: flutterViewController)

    // Setup Native MethodChannel Bridge
    setupNativeMethodChannel(controller: flutterViewController)

    // Activate Application in foreground
    NSApp.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
    self.makeKeyAndOrderFront(nil)

    super.awakeFromNib()
  }

  // Intercept window close so closing pops the avatar out onto desktop!
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if self.currentMode == "studio" {
      self.switchToPetMode()
      return false
    }
    return true
  }

  // Intercept window minimize so minimizing pops the avatar out onto desktop!
  override func miniaturize(_ sender: Any?) {
    if self.currentMode == "studio" {
      self.switchToPetMode()
    } else {
      super.miniaturize(sender)
    }
  }

  func windowWillMiniaturize(_ notification: Notification) {
    if self.currentMode == "studio" {
      self.switchToPetMode()
    }
  }

  func switchToPetMode() {
    if self.currentMode == "studio" {
      self.studioFrame = self.frame
    }
    self.currentMode = "pet"
    let screenRect = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let petWidth: CGFloat = 240
    let petHeight: CGFloat = 340
    
    // Position at bottom right
    let petOriginX = screenRect.maxX - petWidth - 30
    let petOriginY = screenRect.minY + 40
    let petFrame = NSRect(x: petOriginX, y: petOriginY, width: petWidth, height: petHeight)

    self.isOpaque = false
    self.backgroundColor = NSColor.clear
    self.hasShadow = false
    self.level = .floating

    // Hide standard titlebar buttons so floating pet is completely frameless
    self.standardWindowButton(.closeButton)?.isHidden = true
    self.standardWindowButton(.miniaturizeButton)?.isHidden = true
    self.standardWindowButton(.zoomButton)?.isHidden = true

    self.setFrame(petFrame, display: true, animate: true)
    
    self.channel?.invokeMethod("onModeChanged", arguments: ["mode": "pet"])
  }

  func switchToStudioMode() {
    self.currentMode = "studio"
    self.isOpaque = false
    self.backgroundColor = NSColor.clear
    self.hasShadow = true
    self.level = self.isFloatingOnTop ? .floating : .normal

    // Restore standard titlebar buttons
    self.standardWindowButton(.closeButton)?.isHidden = false
    self.standardWindowButton(.miniaturizeButton)?.isHidden = false
    self.standardWindowButton(.zoomButton)?.isHidden = false

    let targetFrame = (self.studioFrame.width > 100 && self.studioFrame.height > 100) ? self.studioFrame : NSRect(x: 100, y: 100, width: 450, height: 760)
    self.setFrame(targetFrame, display: true, animate: true)
    
    self.channel?.invokeMethod("onModeChanged", arguments: ["mode": "studio"])
  }

  private func setupNativeMethodChannel(controller: FlutterViewController) {
    let methodChannel = FlutterMethodChannel(
      name: "com.doremi.ai/native_bridge",
      binaryMessenger: controller.engine.binaryMessenger
    )
    self.channel = methodChannel

    methodChannel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
      guard let self = self else {
        result(FlutterError(code: "UNAVAILABLE", message: "Window unavailable", details: nil))
        return
      }

      switch call.method {
      case "setWindowMode":
        if let args = call.arguments as? [String: Any],
           let mode = args["mode"] as? String {
          if mode == "pet" {
            self.switchToPetMode()
          } else {
            self.switchToStudioMode()
          }
          result(["success": true, "mode": self.currentMode])
        } else {
          result(FlutterError(code: "INVALID_ARGUMENTS", message: "mode required", details: nil))
        }

      case "toggleWindowMode":
        if self.currentMode == "studio" {
          self.switchToPetMode()
        } else {
          self.switchToStudioMode()
        }
        result(["success": true, "mode": self.currentMode])

      case "popOutAvatar":
        self.switchToPetMode()
        result(["success": true, "mode": "pet"])

      case "expandToStudio":
        self.switchToStudioMode()
        result(["success": true, "mode": "studio"])

      case "setWindowFloating":
        if let args = call.arguments as? [String: Any],
           let isFloating = args["isFloating"] as? Bool {
          self.isFloatingOnTop = isFloating
          self.level = isFloating ? .floating : .normal
          result(["success": true, "isFloating": self.isFloatingOnTop])
        } else {
          result(FlutterError(code: "INVALID_ARGUMENTS", message: "isFloating required", details: nil))
        }

      case "toggleFloating":
        self.isFloatingOnTop.toggle()
        self.level = self.isFloatingOnTop ? .floating : .normal
        result(["success": true, "isFloating": self.isFloatingOnTop])

      case "bringToFront":
        NSApp.activate(ignoringOtherApps: true)
        self.makeKeyAndOrderFront(nil)
        result(["success": true])

      case "minimizeWindow":
        // Instead of hiding into dock, seamlessly pop avatar out onto desktop!
        self.switchToPetMode()
        result(["success": true, "mode": "pet"])

      case "closeWindow":
        // Pop avatar out onto desktop!
        self.switchToPetMode()
        result(["success": true, "mode": "pet"])

      case "terminateApp":
        let task = Process()
        task.launchPath = "/usr/bin/killall"
        task.arguments = ["afplay"]
        try? task.run()
        NSApp.terminate(nil)
        result(["success": true])

      case "moveWindowTo":
        if let args = call.arguments as? [String: Any],
           let targetX = args["x"] as? CGFloat,
           let targetY = args["y"] as? CGFloat,
           let duration = args["duration"] as? Double {
          NSAnimationContext.runAnimationGroup({ context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            self.animator().setFrameOrigin(NSPoint(x: targetX, y: targetY))
          }, completionHandler: {
            result(["success": true])
          })
        } else {
          result(FlutterError(code: "INVALID_ARGUMENTS", message: "x, y, duration required", details: nil))
        }

      case "getScreenBounds":
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        result([
          "minX": screen.minX,
          "minY": screen.minY,
          "maxX": screen.maxX,
          "maxY": screen.maxY,
          "width": screen.width,
          "height": screen.height
        ])

      case "getWindowPosition":
        result([
          "x": self.frame.origin.x,
          "y": self.frame.origin.y,
          "width": self.frame.width,
          "height": self.frame.height
        ])

      case "getSystemInfo":
        var sysInfo: [String: Any] = [:]
        sysInfo["osVersion"] = ProcessInfo.processInfo.operatingSystemVersionString
        sysInfo["hostName"] = ProcessInfo.processInfo.hostName
        sysInfo["activeProcessors"] = ProcessInfo.processInfo.activeProcessorCount
        sysInfo["physicalMemoryMB"] = Int(ProcessInfo.processInfo.physicalMemory / (1024 * 1024))
        sysInfo["isFloating"] = self.isFloatingOnTop
        sysInfo["currentMode"] = self.currentMode
        result(sysInfo)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
