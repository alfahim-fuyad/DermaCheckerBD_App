/// Chatbot service — /api/chat/… (faqs, message, history, clear).
/// The provider cascade (OpenRouter → Groq → Gemini) runs server-side;
/// the app never touches provider API keys.
library;

import '../core/network/api_client.dart';
import '../models/app_models.dart';

class ChatService {
  ChatService(this._client);

  final ApiClient _client;

  /// GET /api/chat/faqs/ — public, 7 fixed FAQs.
  Future<({List<ChatFaq> faqs, String language})> faqs() async {
    final data = await _client.get('/api/chat/faqs/');
    final map = data as Map;
    return (
      faqs: (map['faqs'] as List? ?? const [])
          .map(ChatFaq.fromJson)
          .toList(growable: false),
      language: (map['language'] ?? 'en').toString(),
    );
  }

  /// POST /api/chat/message/ — token optional. Authenticated free text runs
  /// the real provider cascade; anonymous callers get FAQ answers.
  Future<ChatReply> send({
    String? token,
    String? message,
    String? faqId,
    String language = 'en',
    List<Map<String, String>> history = const [],
  }) async {
    final data = await _client.post(
      '/api/chat/message/',
      token: token,
      data: {
        if (message != null && message.isNotEmpty) 'message': message,
        if (faqId != null && faqId.isNotEmpty) 'faq_id': faqId,
        'language': language,
        if (history.isNotEmpty) 'history': history,
      },
    );
    return ChatReply.fromJson(data);
  }

  /// GET /api/chat/history/ — chronological (server reverses newest-first).
  Future<({List<ChatMessage> messages, bool truncated})> history({
    required String token,
  }) async {
    final data = await _client.get('/api/chat/history/', token: token);
    final map = data as Map;
    return (
      messages: (map['messages'] as List? ?? const [])
          .map(ChatMessage.fromJson)
          .toList(growable: false),
      truncated: map['truncated'] == true,
    );
  }

  /// POST /api/chat/clear/.
  Future<void> clear({required String token}) async {
    await _client.post('/api/chat/clear/', token: token);
  }
}
