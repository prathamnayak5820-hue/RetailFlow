
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../services/api_service.dart';
import '../theme/app_tokens.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final controller = TextEditingController();
  final focusNode = FocusNode();
  final scrollController = ScrollController();
  final List<_ChatMessage> messages = [];

  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isListening = false;
  bool _speakNextReply = false;
  bool loading = false;
  bool _showScrollToBottom = false;

  @override
  void initState() {
    super.initState();
    scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);

    _speech.stop();
    _tts.stop();

    controller.dispose();
    focusNode.dispose();
    scrollController.dispose();

    super.dispose();
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;

    final distanceFromBottom =
        scrollController.position.maxScrollExtent -
        scrollController.offset;

    final shouldShow = distanceFromBottom > 120;

    if (shouldShow != _showScrollToBottom) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  // ---------------- VOICE INPUT ----------------

Future<void> _startListening() async {
  if (loading) return;

  await _tts.stop();

  if (!mounted) return;

  try {
    final available = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;

        if (status == 'notListening' || status == 'done') {
          setState(() => _isListening = false);
        }
      },
      onError: (error) {
        if (!mounted) return;

        setState(() => _isListening = false);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Speech recognition failed. Please try again.',
            ),
          ),
        );
      },
    );

    if (!mounted) return;

    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Speech recognition is not available.',
          ),
        ),
      );
      return;
    }

    setState(() => _isListening = true);

    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;

        final words = result.recognizedWords.trim();

        controller.value = TextEditingValue(
          text: words,
          selection: TextSelection.collapsed(
            offset: words.length,
          ),
        );

        if (result.finalResult && words.isNotEmpty) {
          setState(() => _isListening = false);

          _speakNextReply = true;

          _speech.stop();
          ask(words, true);
        }
      },
      listenOptions: SpeechListenOptions(
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
      ),
    );
  } catch (e) {
    if (!mounted) return;

    setState(() => _isListening = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Unable to start voice input. Please try again.',
        ),
      ),
    );
  }
}




  Future<void> _stopListening() async {
    await _speech.stop();

    if (mounted) {
      setState(() => _isListening = false);
    }
  }

  // ---------------- VOICE OUTPUT ----------------

  Future<void> _speakAnswer(String answer) async {
    try {
      await _tts.setLanguage('en-IN');
      await _tts.setSpeechRate(0.48);
      await _tts.speak(answer);
    } catch (_) {
      // The text response remains available if speech output fails.
    }
  }

  // ---------------- AI ASSISTANT ----------------

  Future<void> ask([
    String? prompt,
    bool fromSuggestion = false,
  ]) async {
    final question = (prompt ?? controller.text).trim();

    if (question.isEmpty || loading) return;

    if (fromSuggestion) {
      FocusManager.instance.primaryFocus?.unfocus();
    }

    AppFeedback.tap();

    controller.clear();

    setState(() {
      messages.add(_ChatMessage(question, true));
      loading = true;
    });

    _scrollToEnd();

    try {
      final reply = await ApiService.askAssistant(question);

      if (mounted) {
        setState(
          () => messages.add(
            _ChatMessage(
              reply.answer,
              false,
              sourceLabel: reply.isGemini
                  ? 'Gemini Â· database tools'
                  : 'Store data fallback',
            ),
          ),
        );

        if (_speakNextReply) {
          _speakNextReply = false;
          await _speakAnswer(reply.answer);
        }
      }
    } catch (error) {
      _speakNextReply = false;

      if (mounted) {
        setState(
          () => messages.add(
            _ChatMessage(
              'I could not reach the store records. Please check the connection and try again.\n$error',
              false,
              isError: true,
              retryPrompt: question,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
        _scrollToEnd();
      }
    }
  }

  // ---------------- CLEAR CONVERSATION ----------------

  Future<void> _confirmClear() async {
    if (messages.isEmpty || loading) return;

    if (messages.length < 2) {
      AppFeedback.tap();

      setState(() {
        messages.clear();
        _showScrollToBottom = false;
      });

      return;
    }

    final confirmed = await showSmoothDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(
              Icons.delete_outline_rounded,
              color: AppTokens.error,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text('Clear conversation?'),
            ),
          ],
        ),
        content: const Text(
          'Remove all messages from this chat session?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      AppFeedback.confirm();

      setState(() {
        messages.clear();
        _showScrollToBottom = false;
      });
    }
  }

  // ---------------- AUTO SCROLL ----------------

  void _scrollToEnd({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;

      final max = scrollController.position.maxScrollExtent;

      final nearBottom = max - scrollController.offset < 220;

      if (!force && !nearBottom && messages.length > 2) return;

      final duration = AppMotion.resolve(
        context,
        AppMotion.normal,
      );

      if (duration == Duration.zero) {
        scrollController.jumpTo(max);
      } else {
        scrollController.animateTo(
          max,
          duration: duration,
          curve: AppMotion.curve,
        );
      }
    });
  }

  // ---------------- USER INTERFACE ----------------

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTokens.background,
    appBar: AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppTokens.indigoSoft,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: AppTokens.indigoBorder,
              ),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppTokens.indigo,
              size: 16,
            ),
          ),
          const SizedBox(width: 9),
          const Flexible(
            child: Text(
              'Store assistant',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Clear conversation',
          onPressed: messages.isEmpty || loading
              ? null
              : _confirmClear,
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              if (messages.isEmpty)
                ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.pagePadding,
                    14,
                    AppTokens.pagePadding,
                    14,
                  ),
                  children: [
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: AppTokens.heroCard(),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -28,
                            top: -32,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTokens.indigoMuted.withValues(
                                  alpha: 0.24,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.auto_awesome_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'RETAILFLOW INTELLIGENCE',
                                            style: TextStyle(
                                              color: Color(0xFFCBD5F2),
                                              fontSize: 9.5,
                                              letterSpacing: 0.9,
                                              fontWeight:
                                                  FontWeight.w700,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Retail insights, on demand',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 18,
                                              fontWeight:
                                                  FontWeight.w800,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Ask about recorded sales, expenses, profit, best sellers, and live inventory levels.',
                                  style: TextStyle(
                                    color: Color(0xFFE0E7FF),
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 13),
                                const Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _WelcomeTopic(label: 'Sales'),
                                    _WelcomeTopic(label: 'Profit'),
                                    _WelcomeTopic(label: 'Inventory'),
                                    _WelcomeTopic(label: 'Expenses'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionHeader(
                      title: 'Suggested questions',
                      subtitle:
                          'Powered by your real PostgreSQL store data',
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: AppTokens.surfaceCard(),
                      child: Column(
                        children: [
                          _Suggestion(
                            icon: Icons.warning_amber_rounded,
                            text: 'Which products are low in stock?',
                            onTap: () => ask(
                              'Which products are low in stock?',
                              true,
                            ),
                          ),
                          const Divider(
                            indent: 52,
                            endIndent: 12,
                          ),
                          _Suggestion(
                            icon: Icons.trending_up_rounded,
                            text: 'Which products sell the most?',
                            onTap: () => ask(
                              'Which products sell the most?',
                              true,
                            ),
                          ),
                          const Divider(
                            indent: 52,
                            endIndent: 12,
                          ),
                          _Suggestion(
                            icon:
                                Icons.account_balance_wallet_outlined,
                            text:
                                'What is my total revenue and estimated profit?',
                            onTap: () => ask(
                              'What is my total revenue and estimated profit?',
                              true,
                            ),
                          ),
                          const Divider(
                            indent: 52,
                            endIndent: 12,
                          ),
                          _Suggestion(
                            icon: Icons.history_rounded,
                            text: 'Show my recent sales history',
                            onTap: () => ask(
                              'Show my recent sales history',
                              true,
                            ),
                          ),
                          const Divider(
                            indent: 52,
                            endIndent: 12,
                          ),
                          _Suggestion(
                            icon: Icons.receipt_long_outlined,
                            text: 'How much have I spent on expenses?',
                            onTap: () => ask(
                              'How much have I spent on expenses?',
                              true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                ListView(
                  controller: scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.pagePadding,
                    14,
                    AppTokens.pagePadding,
                    14,
                  ),
                  children: [
                    for (final entry in messages.indexed)
                      _AnimatedBubble(
                        key: ValueKey('msg-${entry.$1}'),
                        child: _Bubble(
                          message: entry.$2,
                          onRetry:
                              entry.$2.retryPrompt == null || loading
                                  ? null
                                  : () => ask(
                                      entry.$2.retryPrompt,
                                      true,
                                    ),
                        ),
                      ),
                    if (loading)
                      const _AnimatedBubble(
                        key: ValueKey('msg-loading'),
                        child: _LoadingBubble(),
                      ),
                  ],
                ),
              if (messages.isNotEmpty && _showScrollToBottom)
                Positioned(
                  right: 14,
                  bottom: 10,
                  child: Material(
                    color: AppTokens.surface,
                    elevation: 3,
                    shape: const CircleBorder(
                      side: BorderSide(
                        color: AppTokens.border,
                      ),
                    ),
                    child: IconButton(
                      tooltip: 'Jump to latest message',
                      onPressed: () {
                        AppFeedback.tap();
                        _scrollToEnd(force: true);
                      },
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppTokens.navy,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // ---------------- INPUT BAR ----------------

        Container(
          decoration: BoxDecoration(
            color: AppTokens.surface,
            border: const Border(
              top: BorderSide(color: AppTokens.border),
            ),
            boxShadow: AppTokens.barShadow,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                12,
                10,
                12,
                10,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => ask(),
                      decoration: InputDecoration(
                        hintText: 'Ask about your storeâ€¦',
                        filled: true,
                        fillColor: AppTokens.background,
                        contentPadding:
                            const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: AppTokens.border,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: AppTokens.indigo,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // MICROPHONE BUTTON
                  SizedBox(
                    height: 44,
                    width: 44,
                    child: IconButton.filled(
                      tooltip: _isListening
                          ? 'Stop listening'
                          : 'Start voice input',
                      onPressed: loading
                          ? null
                          : (_isListening
                              ? _stopListening
                              : _startListening),
                      style: IconButton.styleFrom(
                        backgroundColor: _isListening
                            ? Colors.red
                            : AppTokens.indigo,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(13),
                        ),
                      ),
                      icon: Icon(
                        _isListening
                            ? Icons.stop_rounded
                            : Icons.mic_rounded,
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // SEND BUTTON
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      final hasText =
                          value.text.trim().isNotEmpty;

                      final enabled = !loading && hasText;

                      return SizedBox(
                        height: 44,
                        width: 44,
                        child: IconButton.filled(
                          tooltip: 'Send question',
                          onPressed: enabled ? () => ask() : null,
                          style: IconButton.styleFrom(
                            backgroundColor: AppTokens.navy,
                            disabledBackgroundColor: loading
                                ? AppTokens.navyLight
                                : AppTokens.surfaceMuted,
                            foregroundColor: Colors.white,
                            disabledForegroundColor: loading
                                ? Colors.white
                                : AppTokens.inkSubtle,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(13),
                            ),
                          ),
                          icon: AnimatedSwitcher(
                            duration: AppMotion.resolve(
                              context,
                              AppMotion.fast,
                            ),
                            child: loading
                                ? const SizedBox(
                                    key: ValueKey('sending'),
                                    width: 17,
                                    height: 17,
                                    child:
                                        CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    key: ValueKey('send'),
                                    size: 19,
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------------- CHAT MESSAGE MODEL ----------------

class _ChatMessage {
  const _ChatMessage(
    this.text,
    this.fromUser, {
    this.sourceLabel,
    this.isError = false,
    this.retryPrompt,
  });

  final String text;
  final bool fromUser;
  final String? sourceLabel;
  final bool isError;
  final String? retryPrompt;
}

// ---------------- ANIMATED MESSAGE ----------------

class _AnimatedBubble extends StatelessWidget {
  const _AnimatedBubble({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(
      context,
      AppMotion.normal,
    );

    if (duration == Duration.zero) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: AppMotion.curve,
      builder: (context, t, inner) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 8),
          child: inner,
        ),
      ),
      child: child,
    );
  }
}

// ---------------- LOADING BUBBLE ----------------

class _LoadingBubble extends StatefulWidget {
  const _LoadingBubble();

  @override
  State<_LoadingBubble> createState() => _LoadingBubbleState();
}

class _LoadingBubbleState extends State<_LoadingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        liveRegion: true,
        label: 'Checking store records',
        child: Container(
          margin: const EdgeInsets.only(
            bottom: 10,
            left: 35,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 10,
          ),
          decoration: AppTokens.surfaceCard(radius: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (_, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (index) {
                    final phase =
                        (_controller.value + index * 0.22) % 1.0;

                    final scale = 0.65 +
                        0.35 *
                            (0.5 +
                                0.5 *
                                    math.sin(
                                      phase * 2 * math.pi,
                                    ));

                    return Padding(
                      padding: EdgeInsets.only(
                        right: index == 2 ? 0 : 4,
                      ),
                      child: Transform.scale(
                        scale: scale,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppTokens.indigo,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox(
                            width: 6,
                            height: 6,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 9),
              const Flexible(
                child: Text(
                  'Checking store recordsâ€¦',
                  style: TextStyle(
                    color: AppTokens.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- CHAT BUBBLE ----------------

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    this.onRetry,
  });

  final _ChatMessage message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final assistant = !message.fromUser;

    final screenWidth = MediaQuery.sizeOf(context).width;

    final maxWidth = math.min(
      screenWidth * (assistant ? 0.78 : 0.82),
      560.0,
    );

    final bubbleColor = message.isError
        ? AppTokens.errorSoft
        : message.fromUser
            ? AppTokens.navy
            : AppTokens.surface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        mainAxisAlignment: message.fromUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (assistant)
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(
                right: 7,
                bottom: 2,
              ),
              decoration: BoxDecoration(
                color: message.isError
                    ? AppTokens.errorChip
                    : AppTokens.indigoSoft,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: message.isError
                      ? const Color(0xFFF3C5C1)
                      : AppTokens.indigoBorder,
                ),
              ),
              child: Icon(
                message.isError
                    ? Icons.cloud_off_outlined
                    : Icons.auto_awesome_rounded,
                size: 15,
                color: message.isError
                    ? AppTokens.error
                    : AppTokens.indigo,
              ),
            ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(
                    message.fromUser ? 16 : 5,
                  ),
                  bottomRight: Radius.circular(
                    message.fromUser ? 5 : 16,
                  ),
                ),
                border: message.fromUser
                    ? null
                    : Border.all(
                        color: message.isError
                            ? const Color(0xFFF3C5C1)
                            : AppTokens.border,
                      ),
                boxShadow: message.fromUser
                    ? null
                    : AppTokens.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.isError) ...[
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 15,
                          color: AppTokens.error,
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Connection issue',
                            style: TextStyle(
                              color: AppTokens.error,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (message.sourceLabel != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.indigoSoft,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: AppTokens.indigoBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            message.sourceLabel!.startsWith('Gemini')
                                ? Icons.auto_awesome_rounded
                                : Icons.storage_outlined,
                            size: 12.5,
                            color: AppTokens.indigo,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              message.sourceLabel!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTokens.navy,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _MessageBody(
                    text: message.text,
                    color: message.fromUser
                        ? Colors.white
                        : message.isError
                            ? const Color(0xFF7A271A)
                            : AppTokens.inkPrimary,
                  ),
                  if (message.isError &&
                      message.retryPrompt != null) ...[
                    const SizedBox(height: 9),
                    TextButton.icon(
                      onPressed: onRetry,
                      style: TextButton.styleFrom(
                        foregroundColor: AppTokens.error,
                        backgroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                          side: const BorderSide(
                            color: Color(0xFFF3C5C1),
                          ),
                        ),
                      ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        size: 15,
                      ),
                      label: const Text(
                        'Retry',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- MESSAGE BODY ----------------

class _MessageBody extends StatelessWidget {
  const _MessageBody({
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      height: 1.5,
      fontSize: 13.5,
      color: color,
    );

    if (!text.contains('\n')) {
      return Text(text, style: style);
    }

    final lines = text
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in lines.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: entry.$1 == 0 ? 0 : 4,
            ),
            child: Text(
              entry.$2,
              style: style,
            ),
          ),
      ],
    );
  }
}

// ---------------- WELCOME TOPIC ----------------

class _WelcomeTopic extends StatelessWidget {
  const _WelcomeTopic({
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.18),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

// ---------------- SUGGESTION ----------------

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppTokens.indigoSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: AppTokens.indigo,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: AppTokens.inkPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: AppTokens.inkSubtle,
                ),
              ],
            ),
          ),
        ),
      );
}
