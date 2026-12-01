import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 24,
  });

  final String name;
  final String? photoUrl;
  final double radius;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Color get _backgroundColor {
    const palette = [
      Color(0xFF128C7E),
      Color(0xFF075E54),
      Color(0xFF1B8A6B),
      Color(0xFF2E7D32),
      Color(0xFF00838F),
      Color(0xFF3949AB),
      Color(0xFF6D4C41),
    ];
    final hash = name.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return palette[hash % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl != null &&
        photoUrl!.trim().isNotEmpty &&
        (photoUrl!.startsWith('http://') || photoUrl!.startsWith('https://'));

    if (hasPhoto) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: AppTheme.dividerColor,
        backgroundImage: NetworkImage(photoUrl!),
        onBackgroundImageError: (_, _) {},
        child: null,
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: _backgroundColor,
      child: Text(
        _initials,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: radius * 0.72,
        ),
      ),
    );
  }
}
