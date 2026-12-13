/// Page scaffolding: max-width container (col-56rem equivalent ≈ 560px on
/// phones), consistent paddings, error banner + the chatbot FAB overlay.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'chatbot.dart';

class DcPage extends StatelessWidget {
  const DcPage({
    super.key,
    required this.children,
    this.maxWidth = 560,
    this.withChatbot = true,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 32),
    this.slivers = false,
  });

  final List<Widget> children;
  final double maxWidth;
  final bool withChatbot;
  final EdgeInsetsGeometry padding;
  final bool slivers;

  @override
  Widget build(BuildContext context) {
    Widget content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
    if (withChatbot) {
      content = Stack(
        children: [
          Positioned.fill(child: content),
          const Positioned(
            right: 16,
            bottom: 24,
            child: ChatbotFab(),
          ),
        ],
      );
    }
    return content;
  }
}

/// Loading / error bodies used by every data-driven screen.
class DcLoading extends StatelessWidget {
  const DcLoading({super.key, this.label = 'Loading…'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(label, style: DcType.small()),
          ],
        ),
      ),
    );
  }
}

class DcError extends StatelessWidget {
  const DcError({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: DcColors.bgSoft,
          borderRadius: BorderRadius.circular(DcRadii.md),
          border: Border.all(color: DcColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                color: DcColors.textMuted, size: 28),
            const SizedBox(height: 10),
            Text(
              message,
              style: DcType.small(),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tracker timeline (tracker.css): left rail, teal dots with halo, cards.
class DcTimeline extends StatelessWidget {
  const DcTimeline({required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 20,
                  child: Column(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.only(top: 18),
                        decoration: BoxDecoration(
                          color: DcColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: DcColors.primarySoft,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      if (i < items.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: DcColors.borderStrong,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: items[i]),
              ],
            ),
          ),
      ],
    );
  }
}
