import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/message_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/chat_wallpaper.dart';
import '../widgets/message_bubble.dart';
import '../widgets/user_avatar.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherUser,
  });

  final int conversationId;
  final UserModel otherUser;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _quickEmojis = [
    '😀',
    '😂',
    '😍',
    '👍',
    '🙏',
    '🔥',
    '❤️',
    '🎉',
    '😎',
    '🤔',
    '😢',
    '👏',
  ];

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocusNode = FocusNode();

  ChatProvider? _chatProvider;
  int _lastKnownMessageCount = 0;
  bool _showEmojiPicker = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final currentUser = context.read<AuthProvider>().currentUser;
      if (currentUser == null) return;

      _chatProvider = context.read<ChatProvider>();
      _chatProvider!.addListener(_onChatUpdated);
      await _chatProvider!.openConversation(
        conversationId: widget.conversationId,
        currentUserId: currentUser.id,
      );
      _scrollToBottom(jump: true);
    });
  }

  void _onChatUpdated() {
    if (!mounted || _chatProvider == null) return;
    final count = _chatProvider!.messages.length;
    if (count > _lastKnownMessageCount) {
      _lastKnownMessageCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  void _scrollToBottom({bool jump = false}) {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (jump) {
      _scrollController.jumpTo(maxScroll);
    } else {
      _scrollController.animateTo(
        maxScroll,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _chatProvider == null) return;

    _messageController.clear();
    _inputFocusNode.requestFocus();

    final sent = await _chatProvider!.sendMessage(text);
    if (!sent && mounted) {
      _messageController.text = text;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _chatProvider?.errorMessage ?? 'Erro ao enviar mensagem.',
          ),
        ),
      );
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  void _insertEmoji(String emoji) {
    final text = _messageController.text;
    final selection = _messageController.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final updated = text.replaceRange(start, end, emoji);
    _messageController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  @override
  void dispose() {
    _chatProvider?.removeListener(_onChatUpdated);
    _chatProvider?.closeConversation();
    _messageController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _showContactDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            UserAvatar(
              name: widget.otherUser.name,
              photoUrl: widget.otherUser.profilePhoto,
              radius: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.otherUser.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Telefone: ${widget.otherUser.phone}'),
            const SizedBox(height: 6),
            Text('E-mail: ${widget.otherUser.email}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  bool _isDifferentDay(DateTime a, DateTime b) {
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }

  String _formatDayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) return 'Hoje';
    if (diff == 1) return 'Ontem';
    return DateFormat('dd/MM/yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chat = context.watch<ChatProvider>();
    final currentUserId = auth.currentUser?.id ?? 0;
    final messages = chat.messages;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 34,
        titleSpacing: 0,
        title: InkWell(
          onTap: _showContactDialog,
          child: Row(
            children: [
              UserAvatar(
                name: widget.otherUser.name,
                photoUrl: widget.otherUser.profilePhoto,
                radius: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.otherUser.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      widget.otherUser.phone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'info') {
                _showContactDialog();
              } else if (value == 'refresh' && currentUserId > 0) {
                chat.openConversation(
                  conversationId: widget.conversationId,
                  currentUserId: currentUserId,
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'info', child: Text('Dados do contato')),
              PopupMenuItem(value: 'refresh', child: Text('Atualizar conversa')),
            ],
          ),
        ],
      ),
      body: ChatWallpaper(
        child: Column(
          children: [
            if (chat.errorMessage != null)
              MaterialBanner(
                backgroundColor: const Color(0xFFFFEBEE),
                content: Text(
                  chat.errorMessage!,
                  style: const TextStyle(color: Color(0xFFB71C1C), fontSize: 13),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      if (currentUserId > 0) {
                        chat.openConversation(
                          conversationId: widget.conversationId,
                          currentUserId: currentUserId,
                        );
                      }
                    },
                    child: const Text('Recarregar'),
                  ),
                ],
              ),
            Expanded(
              child: chat.isLoading && messages.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.primaryDark,
                      ),
                    )
                  : messages.isEmpty
                      ? Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 28),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF3C4),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                            child: const Text(
                              'As mensagens são sincronizadas em tempo real. Envie um "Olá!" para começar.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF54656F),
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final MessageModel msg = messages[index];
                            final prev = index > 0 ? messages[index - 1] : null;
                            final showDateHeader = prev == null ||
                                _isDifferentDay(prev.createdAt, msg.createdAt);
                            final isFirstInGroup = prev == null ||
                                showDateHeader ||
                                prev.senderId != msg.senderId;

                            return Column(
                              children: [
                                if (showDateHeader)
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF7F8FA),
                                        borderRadius: BorderRadius.circular(8),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.06),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        _formatDayLabel(msg.createdAt),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                MessageBubble(
                                  message: msg,
                                  isMine: msg.senderId == currentUserId,
                                  isFirstInGroup: isFirstInGroup,
                                ),
                              ],
                            );
                          },
                        ),
            ),
            if (_showEmojiPicker)
              Container(
                color: const Color(0xFFF0F2F5),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _quickEmojis
                      .map(
                        (e) => InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _insertEmoji(e),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(e, style: const TextStyle(fontSize: 22)),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 3,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: 'Emojis',
                              icon: Icon(
                                _showEmojiPicker
                                    ? Icons.keyboard
                                    : Icons.emoji_emotions_outlined,
                                color: AppTheme.textSecondary,
                              ),
                              onPressed: () {
                                setState(
                                  () => _showEmojiPicker = !_showEmojiPicker,
                                );
                              },
                            ),
                            Expanded(
                              child: Focus(
                                onKeyEvent: (_, event) {
                                  if (event is KeyDownEvent &&
                                      event.logicalKey ==
                                          LogicalKeyboardKey.enter &&
                                      !HardwareKeyboard
                                          .instance.isShiftPressed) {
                                    _send();
                                    return KeyEventResult.handled;
                                  }
                                  return KeyEventResult.ignored;
                                },
                                child: TextField(
                                  controller: _messageController,
                                  focusNode: _inputFocusNode,
                                  minLines: 1,
                                  maxLines: 5,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  onTap: () {
                                    if (_showEmojiPicker) {
                                      setState(() => _showEmojiPicker = false);
                                    }
                                  },
                                  decoration: const InputDecoration(
                                    hintText: 'Mensagem',
                                    hintStyle: TextStyle(
                                      color: AppTheme.textSecondary,
                                    ),
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: EdgeInsets.fromLTRB(
                                      0,
                                      12,
                                      14,
                                      12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Material(
                      color: AppTheme.primary,
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: chat.isSending ? null : _send,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: chat.isSending
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
