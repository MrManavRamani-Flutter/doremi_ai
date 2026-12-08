import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppUi {
  static Timer? _snackTimer;

  static void showSnack(
    BuildContext context,
    String message, {
    bool isError = false,
    String? actionLabel,
    VoidCallback? onAction,
    int seconds = 3,
  }) {
    if (!context.mounted) return;
    _snackTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        backgroundColor:
            isError ? Colors.redAccent.shade700 : null,
        content: Text(message),
        duration: Duration(seconds: seconds),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: AppColors.gwenCyan,
                onPressed: onAction,
              )
            : null,
      ),
    );
    // Guarantee SnackBar auto-closes even when an action button is present
    _snackTimer = Timer(Duration(seconds: seconds), () {
      try {
        controller.close();
      } catch (_) {}
    });
  }

  static Future<bool> confirmDialog(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Confirm',
    bool isDestructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: isDestructive
                ? FilledButton.styleFrom(backgroundColor: Colors.redAccent)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmText),
          ),
        ],
      ),
    );
    return result == true;
  }
}
