/// The AI Skin Assistant chat surface — embedded under the shell's app bar
/// as the Assistant bottom-navigation tab (there is no floating chat
/// button). Real /api/chat/ endpoints (Gemini → Groq → OpenRouter fallback
/// lives server-side), conversation history for signed-in users, FAQ chips,
/// typing indicator and a Clear Chat action (server-backed for signed-in
/// users, local for guests).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_i18n.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../models/app_models.dart';
import '../providers/providers.dart';
import 'rich_text_view.dart';

/// The chat surface: identity toolbar, bubbles, typing dots, FAQ chips and
/// input — fills the Assistant tab body (the shell's app bar + bottom nav
/// provide the rest of the chrome; the Scaffold keeps the input above the
/// keyboard).
class ChatView extends ConsumerStatefulWidget {
  const ChatView({super.key});

  @override
  ConsumerState<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends ConsumerState<ChatView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  List<ChatFaq> _faqs = const [];
  bool _loading = true;
  bool _sending = false;
  bool _offline = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final faqResp = await ref.read(chatServiceProvider).faqs();
      final auth = ref.read(authProvider);
      if (mounted && auth.isAuthed) {
        final hist = await ref
            .read(chatServiceProvider)
            .history(token: auth.token!);
        _messages.addAll(hist.messages);
      }
      if (mounted) {
        setState(() {
          _faqs = faqResp.faqs;
          _offline = false;
          _loading = false;
        });
        _scrollDown();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = T.of(context, 'chat.error_load',
              'The assistant could not be loaded right now. Please check your internet and try again.');
          _loading = false;
        });
      }
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send({String? faqId}) async {
    final text = _input.text.trim();
    if ((text.isEmpty && faqId == null) || _sending) return;
    final auth = ref.read(authProvider);
    setState(() {
      _sending = true;
      _error = null;
    });
    // Optimistic user bubble for free text.
    if (text.isNotEmpty) {
      _messages.add(ChatMessage(role: 'user', content: text));
      _input.clear();
      _scrollDown();
    }
    setState(() {});
    try {
      final lang = InheritedLangScopeLang.of(context);
      final reply = await ref.read(chatServiceProvider).send(
            token: auth.isAuthed ? auth.token : null,
            message: text.isEmpty ? null : text,
            faqId: faqId,
            language: lang,
            history: [
              for (final m in _messages.take(6))
                {'role': m.role, 'content': m.content},
            ],
          );
      setState(() {
        _offline = reply.offline;
        _faqs = reply.faqs.isNotEmpty ? reply.faqs : _faqs;
        _messages.add(ChatMessage(
          role: 'model',
          content: reply.reply,
          provider: reply.provider,
        ));
        _sending = false;
      });
      _scrollDown();
    } catch (_) {
      setState(() {
        _error = T.of(context, 'chat.error_send',
            'The message could not be sent right now. Please try again.');
        _sending = false;
      });
      _scrollDown();
    }
  }

  /// Clear Chat: confirm first, then wipe the conversation — from the
  /// account (signed-in) and always from this screen. Guests get the same
  /// action on the local view so nothing ever looks stuck.
  Future<void> _clearChat() async {
    final auth = ref.read(authProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this conversation?'),
        content: Text(
          auth.isAuthed
              ? 'The conversation is deleted from your account and from this '
                  'screen, so you can start fresh.'
              : 'This clears the conversation on this screen so you can '
                  'start fresh.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: const Text('Clear chat'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    var serverOk = true;
    if (auth.isAuthed) {
      try {
        await ref.read(chatServiceProvider).clear(token: auth.token!);
      } catch (_) {
        serverOk = false;
      }
    }
    if (!mounted) return;
    setState(() {
      _messages.clear();
      _error = null;
      _offline = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          serverOk
              ? 'Conversation cleared.'
              : 'Cleared on this screen — the server could not be reached.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final t = (k, v) => T.of(context, k, v);

    return Column(
      children: [
        // Identity toolbar — bot avatar, live status and Clear Chat.
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: DcColors.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              const SizedBox(width: 6),
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [DcColors.primary, DcColors.primaryDark],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.smart_toy_outlined,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('chat.title', 'AI Skin Assistant'),
                      style: DcType.body(
                          size: 15, weight: FontWeight.w700),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: DcColors.chatOnline,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Flexible: the status line must shrink/ellipsis
                        // instead of pushing the row past its box on
                        // narrow screens or long localised labels.
                        Expanded(
                          child: Text(
                            auth.isAuthed
                                ? 'Online · Your dashboard'
                                : 'Online · Public information',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DcType.xs(color: DcColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Labeled (not icon-only) so the Clear action is obvious.
              TextButton.icon(
                onPressed: _clearChat,
                icon: const Icon(Icons.restart_alt_rounded, size: 17),
                label: Text(t('chat.clear', 'Clear'), style: DcType.xs()),
                style: TextButton.styleFrom(
                  foregroundColor: DcColors.danger,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
        // Messages area.
        Expanded(
          child: Container(
            color: DcColors.bgSoft,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(14),
                    itemCount: _messages.length +
                        (_messages.isEmpty ? 1 : 0) +
                        (_sending ? 1 : 0) +
                        (_error != null ? 1 : 0),
                    itemBuilder: (context, i) {
                      final welcomeIdx = _messages.isEmpty ? 0 : -1;
                      if (i == welcomeIdx) {
                        return _BotRow(
                          child: _Bubble(
                            isUser: false,
                            child: RichTextView(
                              _welcomeText(auth),
                              baseStyle:
                                  DcType.body(size: 14, color: DcColors.text),
                            ),
                          ),
                        );
                      }
                      final idx = i - (_messages.isEmpty ? 1 : 0);
                      if (idx < _messages.length) {
                        final m = _messages[idx];
                        return m.isUser
                            ? _Bubble(
                                isUser: true,
                                child: Text(m.content,
                                    style: DcType.body(
                                        size: 14, color: Colors.white)),
                              )
                            : _BotRow(
                                child: _Bubble(
                                  isUser: false,
                                  child: RichTextView(
                                    m.content,
                                    baseStyle: DcType.body(
                                        size: 14, color: DcColors.text),
                                  ),
                                ),
                              );
                      }
                      final afterMessages = idx - _messages.length;
                      if (_sending && afterMessages == 0) {
                        return const _BotRow(
                          child: _Bubble(
                            isUser: false,
                            child: TypingDots(),
                          ),
                        );
                      }
                      return _errorCard();
                    },
                  ),
          ),
        ),
        // Offline note.
        if (_offline)
          Container(
            width: double.infinity,
            color: DcColors.secondarySoft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              t('chat.offline',
                  'Offline mode: the AI provider is not configured on the backend. Replies are pre-written.'),
              style: DcType.xs(color: DcColors.secondary),
            ),
          ),
        // FAQ chips — suggested-question cards. Each card gets a bounded
        // width (62% of the screen) with 2-line wrapping instead of the
        // old unbounded ActionChip, which clipped long (especially
        // localised) questions inside the fixed 42px strip.
        if (_faqs.isNotEmpty && _messages.length <= 1)
          Container(
            height: 54,
            color: Colors.white,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              itemCount: _faqs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                return Center(
                  child: Material(
                    color: DcColors.primarySoft,
                    shape: StadiumBorder(
                      side: BorderSide(
                          color: DcColors.primary.withValues(alpha: 0.5)),
                    ),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => _send(faqId: _faqs[i].id),
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.62,
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        child: Text(
                          _faqs[i].question,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: DcType.xs(
                            size: 11.5,
                            weight: FontWeight.w600,
                            color: DcColors.primaryDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        // Input row.
        Container(
          color: Colors.white,
          padding: const EdgeInsets.only(
            left: 14,
            right: 10,
            top: 8,
            bottom: 10,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  maxLength: 600,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: DcType.body(size: 14),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: t('chat.placeholder',
                        'Ask about confidence, reliability, image quality…'),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide:
                          const BorderSide(color: DcColors.borderStrong),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide:
                          const BorderSide(color: DcColors.borderStrong),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: DcColors.primary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _sendButton(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorCard() {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: DcColors.dangerSoft,
        borderRadius: BorderRadius.circular(DcRadii.sm),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 16, color: DcColors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style:
                  DcType.xs(size: 11.5, color: const Color(0xFFB91C1C)),
            ),
          ),
        ],
      ),
    );
  }

  /// Send button with a live enabled/disabled state (empty input = muted).
  Widget _sendButton() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _input,
      builder: (context, value, _) {
        final canSend = value.text.trim().isNotEmpty && !_sending;
        return InkWell(
          onTap: canSend ? _send : null,
          customBorder: const CircleBorder(),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: canSend
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [DcColors.primary, DcColors.primaryDark],
                    )
                  : null,
              color: canSend ? null : DcColors.bgSoft,
              shape: BoxShape.circle,
              boxShadow: canSend ? DcShadows.primaryBtn : null,
            ),
            child: _sending
                ? const Padding(
                    padding: EdgeInsets.all(9),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    Icons.send_rounded,
                    color: canSend ? Colors.white : DcColors.textLight,
                    size: 18,
                  ),
          ),
        );
      },
    );
  }

  String _welcomeText(AuthState auth) {
    final t = (k, v) => T.of(context, k, v);
    if (auth.isAuthed) {
      return t(
        'chat.welcome.authed',
        '<p>Hi! I can explain your predictions, confidence scores, image-quality '
        'checks, reliability metrics and the lesion tracker. Ask me anything '
        'about how DermaCheckerBD works.</p>',
      );
    }
    return t(
      'chat.welcome.guest',
      '<p>Welcome! I can answer general questions about DermaCheckerBD. '
      '<b>Sign in</b> to ask about your own predictions and dashboard.</p>',
    );
  }
}

/// Bot message row: small brand avatar beside the bubble (model answers,
/// the welcome card and the typing indicator all use it).
class _BotRow extends StatelessWidget {
  const _BotRow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(top: 2),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [DcColors.primary, DcColors.primaryDark],
            ),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.smart_toy_outlined,
              color: Colors.white, size: 14),
        ),
        const SizedBox(width: 8),
        Flexible(child: child),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, required this.isUser});

  final Widget child;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          gradient: isUser
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [DcColors.primary, DcColors.primaryDark],
                )
              : null,
          color: isUser ? null : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isUser ? 14 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 14),
          ),
          border: isUser
              ? null
              : Border.all(color: DcColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A0F172A),
              offset: Offset(0, 1),
              blurRadius: 2,
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
        ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: DcColors.textLight
                      .withValues(alpha: 0.5 + 0.5 * _wave(i)),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        );
      },
    );
  }

  double _wave(int i) {
    final t = (_c.value * 3 - i * 0.2) % 1.0;
    return (t < 0.5 ? t * 2 : 2 - t * 2).abs();
  }
}

/// Reads the current language from the InheritedLang scope.
class InheritedLangScopeLang {
  static String of(BuildContext context) =>
      switch (InheritedLang.of(context)) {
        AppLanguage.bn => 'bn',
        _ => 'en',
      };
}
