import 'package:flutter/material.dart';

import '../home_style.dart';

/// A photo from the server (an http address) or one bundled with the app.
class Photo extends StatelessWidget {
  const Photo(
    this.source, {
    super.key,
    this.width,
    this.height,
    this.label,
    this.icon = Icons.restaurant_outlined,
  });
  final String source;
  final double? width, height;
  final String? label;

  /// Shown when the photo cannot be loaded.
  final IconData icon;

  @override
  Widget build(BuildContext context) => Image(
    image: source.startsWith('http')
        ? NetworkImage(source)
        : AssetImage(source) as ImageProvider,
    width: width,
    height: height,
    fit: BoxFit.cover,
    semanticLabel: label,
    errorBuilder: (_, _, _) => SizedBox(
      width: width,
      height: height,
      child: Icon(icon, color: HomeStyle.muted),
    ),
  );
}
