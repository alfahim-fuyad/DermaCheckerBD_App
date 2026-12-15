/// Assistant tab — the AI Skin Assistant as a full navigation destination.
///
/// Embeds the existing ChatPanel surface (ChatView) without its own header,
/// under the shell's app bar and bottom navigation. Same /api/chat/
/// endpoints (Gemini → Groq → OpenRouter fallback lives server-side), same
/// conversation history for signed-in users.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../widgets/chatbot.dart';

class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Full-height chat under the shell's app bar; the input row handles
    // keyboard insets itself and the Scaffold keeps it above the nav bar.
    return Scaffold(
      backgroundColor: DcColors.bgSoft,
      body: const ChatView(embedded: true),
    );
  }
}
