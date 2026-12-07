import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../models/system_stats.dart';
import '../services/backend_service.dart';

class InputDock extends StatefulWidget {
  const InputDock({super.key});

  @override
  State<InputDock> createState() => _InputDockState();
}

class _InputDockState extends State<InputDock> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    BackendService().sendMessage(text);
    _controller.clear();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backend = BackendService();

    return ValueListenableBuilder<SystemStats>(
      valueListenable: backend.statsNotifier,
      builder: (context, stats, _) {
        final isListening = stats.state == 'listening';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
            border: Border(
              top: BorderSide(color: AppColors.border.withValues(alpha: 0.5), width: 1),
            ),
          ),
          child: Row(
            children: [
              // Big Mic Button with Pulsing Halo
              GestureDetector(
                onTap: () {
                  backend.toggleMic();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: isListening ? AppColors.listeningGradient : AppColors.amberGradient,
                    boxShadow: [
                      BoxShadow(
                        color: (isListening ? AppColors.rose : AppColors.amber).withValues(alpha: isListening ? 0.6 : 0.3),
                        blurRadius: isListening ? 12 : 6,
                        spreadRadius: isListening ? 3 : 0,
                      ),
                    ],
                  ),
                  child: Icon(
                    isListening ? Icons.mic : Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Text Field Input
              Expanded(
                child: Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _focusNode.hasFocus ? AppColors.borderGlow : AppColors.border,
                      width: 1.2,
                    ),
                  ),
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    onSubmitted: (_) => _send(),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12.5,
                    ),
                    decoration: const InputDecoration(
                      hintText: "कमांड या मैसेज टाइप करें (Enter दबाएँ)...",
                      hintStyle: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      isDense: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Send Button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _send,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_upward_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
