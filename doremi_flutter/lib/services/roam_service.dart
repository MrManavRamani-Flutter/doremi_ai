import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'native_bridge.dart';
import 'backend_service.dart';

class AutonomousRoamService {
  static final AutonomousRoamService _instance = AutonomousRoamService._internal();
  factory AutonomousRoamService() => _instance;
  AutonomousRoamService._internal();

  final ValueNotifier<bool> isRoamingEnabledNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> isMovingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isFacingLeftNotifier = ValueNotifier<bool>(false);

  Timer? _roamTimer;
  final Random _rng = Random();

  void start() {
    _scheduleNextRoam();
  }

  void stop() {
    _roamTimer?.cancel();
  }

  void toggleRoaming() {
    isRoamingEnabledNotifier.value = !isRoamingEnabledNotifier.value;
    if (isRoamingEnabledNotifier.value) {
      _scheduleNextRoam();
    } else {
      _roamTimer?.cancel();
    }
  }

  void _scheduleNextRoam() {
    _roamTimer?.cancel();
    if (!isRoamingEnabledNotifier.value) return;

    // Pick random roam interval between 16 to 36 seconds
    final delaySeconds = 16 + _rng.nextInt(20);
    _roamTimer = Timer(Duration(seconds: delaySeconds), () async {
      await _executeAutonomousRoamStep();
      _scheduleNextRoam();
    });
  }

  Future<void> _executeAutonomousRoamStep() async {
    if (!isRoamingEnabledNotifier.value) return;

    final backend = BackendService();
    final currentState = backend.statsNotifier.value.state;

    // Do not roam while Sir is talking or while DoreMi is thinking/speaking
    if (currentState != 'idle') {
      return;
    }

    if (isMovingNotifier.value) return;

    try {
      final bounds = await NativeBridge.getScreenBounds();
      final currentPos = await NativeBridge.getWindowPosition();

      final currentX = currentPos['x'] ?? 100.0;
      final currentY = currentPos['y'] ?? 100.0;

      final minX = bounds['minX']! + 30.0;
      final maxX = bounds['maxX']! - 260.0;
      final minY = bounds['minY']! + 30.0;
      final maxY = bounds['minY']! + 260.0; // Graceful bottom desktop exploration band

      if (maxX <= minX) return;

      // Pick an organic new coordinate
      final targetX = minX + _rng.nextDouble() * (maxX - minX);
      final targetY = minY + _rng.nextDouble() * (maxY - minY);

      final deltaX = targetX - currentX;
      final deltaY = targetY - currentY;
      final distance = sqrt(deltaX * deltaX + deltaY * deltaY);

      if (distance < 70.0) {
        // Too close, skip this step
        return;
      }

      // Determine facing direction (look left if moving left)
      isFacingLeftNotifier.value = deltaX < 0;

      // Calculate smooth walking duration (around 80-110 pixels per second)
      final duration = (distance / 90.0).clamp(2.0, 5.2);

      isMovingNotifier.value = true;
      backend.avatarPoseNotifier.value = 'walking';

      await NativeBridge.moveWindowTo(targetX, targetY, duration);

      // Settle down after reaching target
      await Future.delayed(const Duration(milliseconds: 250));

      backend.avatarPoseNotifier.value = 'idle';
      isMovingNotifier.value = false;
    } catch (e) {
      debugPrint('Error in autonomous roam: $e');
      isMovingNotifier.value = false;
    }
  }

  /// Manually command DoreMi to roam to a new spot immediately
  Future<void> forceRoamNow() async {
    _roamTimer?.cancel();
    await _executeAutonomousRoamStep();
    _scheduleNextRoam();
  }

  /// Manually command DoreMi to walk back to home corner (bottom right)
  Future<void> walkHome() async {
    try {
      final bounds = await NativeBridge.getScreenBounds();
      final currentPos = await NativeBridge.getWindowPosition();

      final targetX = bounds['maxX']! - 270.0;
      final targetY = bounds['minY']! + 40.0;

      final currentX = currentPos['x'] ?? 100.0;
      isFacingLeftNotifier.value = targetX < currentX;

      final backend = BackendService();
      isMovingNotifier.value = true;
      backend.avatarPoseNotifier.value = 'walking';

      await NativeBridge.moveWindowTo(targetX, targetY, 2.5);
      await Future.delayed(const Duration(milliseconds: 200));

      backend.avatarPoseNotifier.value = 'idle';
      isMovingNotifier.value = false;
    } catch (e) {
      debugPrint('Error returning home: $e');
      isMovingNotifier.value = false;
    }
  }
}
