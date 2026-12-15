/// Assistant tab — the AI Skin Assistant as a full navigation destination.
///
/// Embeds the ChatView surface under the shell's app bar and bottom
/// navigation: identity toolbar with the Clear Chat action, /api/chat/
/// endpoints (Gemini → Groq → OpenRouter fallback lives server-side), and
/// the same conversation history for signed-in users.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../widgets/chatbot.dart';

class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Full-height chat under the shell's app bar; the input row sits above
    // the keyboard via the resizing Scaffold and above the nav bar.
    return Scaffold(
      backgroundColor: DcColors.bgSoft,
      body: const ChatView(),
    );
  }
}
