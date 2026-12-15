/// The floating chatbot: FAB (pulse halo) + bottom-sheet panel with the
/// header gradient, bubbles, typing dots, FAQ chips and input — matching
/// chatbot.css. Uses the real /api/chat/ endpoints (no provider keys here).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_i18n.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../models/app_models.dart';
import '../providers/providers.dart';
import 'rich_text_view.dart';

class ChatbotFab extends ConsumerStatefulWidget {
  const ChatbotFab({super.key});

  @override
  ConsumerState<ChatbotFab> createState() => _ChatbotFabState();
}

class _ChatbotFabState extends ConsumerState<ChatbotFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final scale = 1.0 + _pulse.value * 0.8;
        final opacity = 0.45 * (1 - _pulse.value);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: DcColors.primary.withValues(alpha: opacity.clamp(0.0, 1.0)),
                    width: 2,
                  ),
                ),
                transform: Matrix4.identity()..scaleByDouble(scale, scale, scale, 1.0),
              ),
            ),
            Material(
              elevation: 0,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _openPanel(context),
                child: Ink(
                  width: 60,
                  height: 60,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [DcColors.primary, DcColors.primaryDark],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x730D9488),
                        offset: Offset(0, 12),
                        blurRadius: 30,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openPanel(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      useSafeArea: true,
      builder: (_) => const ChatPanel(),
    );
  }
}

/// Full chat panel (bottom sheet, 88vh on mobile like the site).
class ChatPanel extends StatelessWidget {
  const ChatPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: const ChatView(),
    );
  }
}

/// The chat surface itself: gradient header, bubbles, typing dots, FAQ chips
/// and input — the real /api/chat/ endpoints. Used by the bottom-sheet panel
/// AND embedded (no header of its own) under the app bar in the Assistant
/// navigation tab.
class ChatView extends ConsumerStatefulWidget {
  const ChatView({super.key, this.embedded = false});

  /// Embedded mode: no gradient header of its own (the host screen provides
  /// the top chrome) and full-height layout.
  final bool embedded;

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
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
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
    } catch (e) {
      setState(() {
        _error = e.toString();
        _sending = false;
      });
      _scrollDown();
    }
  }

  Future<void> _clear() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) return;
    try {
      await ref.read(chatServiceProvider).clear(token: auth.token!);
      setState(_messages.clear);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final t = (k, v) => T.of(context, k, v);

    final Widget list = Column(
      children: [
          // Header — teal gradient like chatbot.css (sheet mode only).
          if (!widget.embedded)
          Container(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 10,
              left: 16,
              right: 12,
              bottom: 12,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [DcColors.primary, DcColors.primaryDark],
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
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
                        'DermaCheckerBD Assistant',
                        style: DcType.body(
                          size: 15,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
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
                          Text(
                            auth.isAuthed
                                ? 'Online · Your dashboard'
                                : 'Online · Public information',
                            style: DcType.xs(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (auth.isAuthed)
                  IconButton(
                    onPressed: _clear,
                    icon: const Icon(Icons.restart_alt_rounded,
                        color: Colors.white, size: 20),
                    tooltip: t('chat.clear', 'Clear conversation'),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.white, size: 20),
                ),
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
                      itemCount: _messages.length + (_messages.isEmpty ? 1 : 0) + (_sending ? 1 : 0) + (_error != null ? 1 : 0),
                      itemBuilder: (context, i) {
                        final welcomeIdx = _messages.isEmpty ? 0 : -1;
                        if (i == welcomeIdx) {
                          return _Bubble(
                            isUser: false,
                            child: RichTextView(
                              _welcomeText(auth),
                              baseStyle:
                                  DcType.body(size: 14, color: DcColors.text),
                            ),
                          );
                        }
                        final idx = i - (_messages.isEmpty ? 1 : 0);
                        if (idx < _messages.length) {
                          final m = _messages[idx];
                          return _Bubble(
                            isUser: m.isUser,
                            child: m.isUser
                                ? Text(m.content,
                                    style: DcType.body(size: 14, color: Colors.white))
                                : RichTextView(
                                    m.content,
                                    baseStyle: DcType.body(
                                        size: 14, color: DcColors.text),
                                  ),
                          );
                        }
                        final afterMessages = idx - _messages.length;
                        if (_sending && afterMessages == 0) {
                          return const Align(
                            alignment: Alignment.centerLeft,
                            child: _Bubble(
                              isUser: false,
                              child: TypingDots(),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            _error!,
                            style: DcType.small(color: DcColors.danger),
                          ),
                        );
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
          // FAQ chips.
          if (_faqs.isNotEmpty && _messages.length <= 1)
            Container(
              height: 42,
              color: Colors.white,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _faqs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => ActionChip(
                  label: Text(
                    _faqs[i].question,
                    style: DcType.xs(color: DcColors.primaryDark),
                  ),
                  backgroundColor: DcColors.primarySoft,
                  side: BorderSide(color: DcColors.primary.withValues(alpha: 0.5)),
                  onPressed: () => _send(faqId: _faqs[i].id),
                ),
              ),
            ),
          // Input row. Sheet mode pads by the keyboard inset itself; the
          // embedded (Assistant tab) mode sits in a resizing Scaffold that
          // already keeps the body above the keyboard.
          Container(
            color: Colors.white,
            padding: EdgeInsets.only(
              left: 14,
              right: 10,
              top: 8,
              bottom: widget.embedded
                  ? 10
                  : MediaQuery.of(context).viewInsets.bottom + 10,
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

    if (widget.embedded) return list;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: list,
    );
  }

  Widget _sendButton() {
    return InkWell(
      onTap: _send,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(
          color: DcColors.primary,
          shape: BoxShape.circle,
        ),
        child: _sending
            ? const Padding(
                padding: EdgeInsets.all(9),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
      ),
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
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isUser ? DcColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isUser ? 14 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 14),
          ),
          border: isUser
              ? null
              : Border.all(color: DcColors.border),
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
