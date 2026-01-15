import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AvatarWidget extends StatelessWidget {
  final String? imageUrl;
  final String? assetPath;
  final String? initials;
  final String? name;
  final double radius;
  final double? size;
  final Color? borderColor;

  const AvatarWidget({
    super.key,
    this.imageUrl,
    this.assetPath,
    this.initials,
    this.name,
    this.radius = 24,
    this.size,
    this.borderColor,
  });

  String _getInitials() {
    if (initials != null && initials!.isNotEmpty) return initials!;
    if (name != null && name!.isNotEmpty) {
      final parts = name!.split(' ');
      if (parts.length >= 2) {
        return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      }
      return name![0].toUpperCase();
    }
    return '?';
  }

  double get _actualRadius => size != null ? size! / 2 : radius;

  @override
  Widget build(BuildContext context) {
    Widget inner;
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      String resolved = imageUrl!;
      if (!resolved.startsWith('http')) {
        if (resolved.startsWith('file:///')) {
          resolved = resolved.replaceFirst('file://', '');
        }
        if (!resolved.startsWith('/')) {
          resolved = '/$resolved';
        }
        resolved = ApiService.baseUrl.replaceAll('/api', '') + resolved;
      }
      inner = CircleAvatar(
        radius: _actualRadius,
        backgroundImage: NetworkImage(resolved),
        onBackgroundImageError: (_, __) {},
        child: Text(
          _getInitials(),
          style: TextStyle(fontSize: _actualRadius / 2),
        ),
      );
    } else if (assetPath != null && assetPath!.isNotEmpty) {
      inner = CircleAvatar(
        radius: _actualRadius,
        backgroundImage: AssetImage(assetPath!),
      );
    } else {
      inner = CircleAvatar(
        radius: _actualRadius,
        backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
        child: Text(
          _getInitials(),
          style: TextStyle(
            fontSize: _actualRadius / 1.5,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    if (borderColor != null) {
      return CircleAvatar(
        radius: _actualRadius + 2,
        backgroundColor: borderColor,
        child: ClipOval(child: inner),
      );
    }
    return inner;
  }
}
