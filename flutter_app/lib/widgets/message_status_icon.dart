import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/message_model.dart';

class MessageStatusIcon extends StatelessWidget {
  const MessageStatusIcon({
    super.key,
    required this.status,
    this.size = 16,
  });

  final MessageStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case MessageStatus.sent:
        return Icon(
          Icons.done,
          size: size,
          color: AppTheme.textSecondary,
        );
      case MessageStatus.delivered:
        return Icon(
          Icons.done_all,
          size: size,
          color: AppTheme.textSecondary,
        );
      case MessageStatus.read:
        return Icon(
          Icons.done_all,
          size: size,
          color: AppTheme.readTickBlue,
        );
    }
  }
}
