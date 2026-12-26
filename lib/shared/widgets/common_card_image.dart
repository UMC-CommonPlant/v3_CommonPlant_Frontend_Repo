import 'package:flutter/material.dart';

class CommonCardImage extends StatelessWidget {
  const CommonCardImage({
    super.key,
    required this.image,
    required this.placeholder,
  });
  final ImageProvider<Object>? image;
  final Widget placeholder;

  @override
  Widget build(BuildContext context) {
    final source = image;
    if (source == null) return placeholder;
    return Image(
      image: source,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
