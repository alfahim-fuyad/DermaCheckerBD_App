/// Renders the Image Quality Checker (photo guide) and the assistant chat
/// surface headlessly so their layouts can be verified:
///   flutter test test/photo_chat_golden_test.dart --update-goldens
import 'package:derma_checker_bd/core/network/api_client.dart';
import 'package:derma_checker_bd/models/app_models.dart';
import 'package:derma_checker_bd/providers/providers.dart';
import 'package:derma_checker_bd/screens/photo_guide/photo_guide_screen.dart';
import 'package:derma_checker_bd/services/chat_service.dart';
import 'package:derma_checker_bd/widgets/chatbot.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChatService extends ChatService {
  _FakeChatService() : super(ApiClient());

  @override
  Future<({List<ChatFaq> faqs, String language})> faqs() async {
    return (
      faqs: const [
        ChatFaq(
            id: 'faq-1',
            question:
                'How reliable is the prediction when the image is slightly blurry?'),
        ChatFaq(id: 'faq-2', question: 'What does the stability score mean?'),
        ChatFaq(
            id: 'faq-3',
            question: 'Can I use the app without creating an account?'),
        ChatFaq(id: 'faq-4', question: 'How do I get a PDF report?'),
      ],
      language: 'en',
    );
  }
}

void main() {
  testWidgets('photo guide (image quality checker) renders clean empty state',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: PhotoGuideScreen()),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await expectLater(
      find.byType(PhotoGuideScreen),
      matchesGoldenFile('goldens/photo_guide.png'),
    );
  });

  testWidgets('chat suggestion cards render with wrapping, no overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [chatServiceProvider.overrideWithValue(_FakeChatService())],
      child: const MaterialApp(home: Scaffold(body: ChatView())),
    ));
    // faqs() resolves immediately; pump a few frames.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(
        find.text(
            'How reliable is the prediction when the image is slightly blurry?'),
        findsOneWidget);
    await expectLater(
      find.byType(ChatView),
      matchesGoldenFile('goldens/chat_faq_cards.png'),
    );
  });
}
