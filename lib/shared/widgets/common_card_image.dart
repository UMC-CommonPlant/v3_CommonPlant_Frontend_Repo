import 'package:flutter/material.dart';

class CommonCardImage extends StatelessWidget {
  const CommonCardImage({
    super.key,
    required this.image,
    required this.placeholder,
    this.loadedImageBuilder,
  });
  final ImageProvider<Object>? image;
  final Widget placeholder;
  final Widget Function(Widget)? loadedImageBuilder;

  @override
  Widget build(BuildContext context) {
    final source = image;
    if (source == null) return placeholder;
    return Image(
      image: source,
      fit: BoxFit.cover,
      frameBuilder: loadedImageBuilder == null
          ? null
          : (_, child, frame, _) =>
                frame == null ? child : loadedImageBuilder!(child),
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
