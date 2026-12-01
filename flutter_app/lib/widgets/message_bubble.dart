import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_theme.dart';
import '../models/message_model.dart';
import 'message_status_icon.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.isFirstInGroup = true,
  });

  final MessageModel message;
  final bool isMine;
  final bool isFirstInGroup;

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.of(context).size.width * 0.76;
    final timeFormatted = DateFormat('HH:mm').format(message.createdAt);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth.clamp(190.0, 520.0),
          minWidth: 82.0,
        ),
        child: Container(
          margin: EdgeInsets.only(
            left: isMine ? 48 : 10,
            right: isMine ? 10 : 48,
            top: isFirstInGroup ? 5 : 2,
            bottom: 2,
          ),
          padding: const EdgeInsets.fromLTRB(11, 7, 9, 5),
          decoration: BoxDecoration(
            color: isMine ? AppTheme.sentBubble : AppTheme.receivedBubble,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(!isMine && isFirstInGroup ? 2 : 11),
              topRight: Radius.circular(isMine && isFirstInGroup ? 2 : 11),
              bottomLeft: const Radius.circular(11),
              bottomRight: const Radius.circular(11),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(
                  message.message,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.32,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    timeFormatted,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 3),
                    MessageStatusIcon(status: message.status, size: 15),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
