import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'backend_service.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.doremi.ai/native_bridge');

  // Callback notifier for mode changes initiated from window manager (window close/minimize)
  static final ValueNotifier<String> windowModeNotifier = ValueNotifier<String>('studio');

  static void initialize() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onModeChanged') {
        final mode = call.arguments?['mode'] as String? ?? 'pet';
        windowModeNotifier.value = mode;
      }
    });
  }

  static Future<bool> setWindowFloating(bool isFloating) async {
    try {
      final res = await _channel.invokeMethod<Map>('setWindowFloating', {'isFloating': isFloating});
      return res?['isFloating'] ?? isFloating;
    } on PlatformException catch (e) {
      debugPrint('NativeBridge setWindowFloating error: $e');
      return false;
    }
  }

  static Future<bool> toggleFloating() async {
    try {
      final res = await _channel.invokeMethod<Map>('toggleFloating');
      return res?['isFloating'] ?? true;
    } on PlatformException catch (e) {
      debugPrint('NativeBridge toggleFloating error: $e');
      return true;
    }
  }

  static Future<void> popOutAvatar() async {
    try {
      await _channel.invokeMethod('popOutAvatar');
      windowModeNotifier.value = 'pet';
    } on PlatformException catch (e) {
      debugPrint('NativeBridge popOutAvatar error: $e');
    }
  }

  static Future<void> expandToStudio() async {
    try {
      await _channel.invokeMethod('expandToStudio');
      windowModeNotifier.value = 'studio';
    } on PlatformException catch (e) {
      debugPrint('NativeBridge expandToStudio error: $e');
    }
  }

  static Future<void> toggleWindowMode() async {
    try {
      final res = await _channel.invokeMethod<Map>('toggleWindowMode');
      final newMode = res?['mode'] as String? ?? (windowModeNotifier.value == 'studio' ? 'pet' : 'studio');
      windowModeNotifier.value = newMode;
    } on PlatformException catch (e) {
      debugPrint('NativeBridge toggleWindowMode error: $e');
    }
  }

  static Future<void> bringToFront() async {
    try {
      await _channel.invokeMethod('bringToFront');
    } on PlatformException catch (e) {
      debugPrint('NativeBridge bringToFront error: $e');
    }
  }

  static Future<void> minimizeWindow() async {
    try {
      await _channel.invokeMethod('minimizeWindow');
      windowModeNotifier.value = 'pet';
    } on PlatformException catch (e) {
      debugPrint('NativeBridge minimizeWindow error: $e');
    }
  }

  static Future<void> closeWindow() async {
    try {
      await _channel.invokeMethod('closeWindow');
      windowModeNotifier.value = 'pet';
    } on PlatformException catch (e) {
      debugPrint('NativeBridge closeWindow error: $e');
    }
  }

  static Future<void> terminateApp() async {
    try {
      // 1. Immediately request backend to stop all audio playback
      BackendService().sendAction({'action': 'app_quit'});
    } catch (_) {}
    try {
      await _channel.invokeMethod('terminateApp');
    } on PlatformException catch (e) {
      debugPrint('NativeBridge terminateApp error: $e');
    }
  }

  static Future<bool> moveWindowTo(double x, double y, double durationSeconds) async {
    try {
      final res = await _channel.invokeMethod<Map>('moveWindowTo', {
        'x': x,
        'y': y,
        'duration': durationSeconds,
      });
      return res?['success'] == true;
    } on PlatformException catch (e) {
      debugPrint('NativeBridge moveWindowTo error: $e');
      return false;
    }
  }

  static Future<Map<String, double>> getScreenBounds() async {
    try {
      final res = await _channel.invokeMethod<Map>('getScreenBounds');
      if (res != null) {
        return {
          'minX': (res['minX'] as num?)?.toDouble() ?? 0.0,
          'minY': (res['minY'] as num?)?.toDouble() ?? 0.0,
          'maxX': (res['maxX'] as num?)?.toDouble() ?? 1440.0,
          'maxY': (res['maxY'] as num?)?.toDouble() ?? 900.0,
          'width': (res['width'] as num?)?.toDouble() ?? 1440.0,
          'height': (res['height'] as num?)?.toDouble() ?? 900.0,
        };
      }
    } on PlatformException catch (e) {
      debugPrint('NativeBridge getScreenBounds error: $e');
    }
    return {'minX': 0, 'minY': 0, 'maxX': 1440, 'maxY': 900, 'width': 1440, 'height': 900};
  }

  static Future<Map<String, double>> getWindowPosition() async {
    try {
      final res = await _channel.invokeMethod<Map>('getWindowPosition');
      if (res != null) {
        return {
          'x': (res['x'] as num?)?.toDouble() ?? 0.0,
          'y': (res['y'] as num?)?.toDouble() ?? 0.0,
          'width': (res['width'] as num?)?.toDouble() ?? 240.0,
          'height': (res['height'] as num?)?.toDouble() ?? 320.0,
        };
      }
    } on PlatformException catch (e) {
      debugPrint('NativeBridge getWindowPosition error: $e');
    }
    return {'x': 0, 'y': 0, 'width': 240, 'height': 320};
  }

  static Future<Map<String, dynamic>> getSystemInfo() async {
    try {
      final res = await _channel.invokeMethod<Map>('getSystemInfo');
      if (res != null) {
        return Map<String, dynamic>.from(res);
      }
    } on PlatformException catch (e) {
      debugPrint('NativeBridge getSystemInfo error: $e');
    }
    return {};
  }
}
