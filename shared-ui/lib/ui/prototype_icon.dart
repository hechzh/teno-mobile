import 'package:flutter/material.dart';

/// Original Lucide outlines shared by the recording library and Halo screens.
class PrototypeIcon extends StatelessWidget {
  const PrototypeIcon(this.name, {super.key, this.size = 16, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ImageIcon(
    AssetImage('assets/outline-icons/$name.png', package: 'teno_mobile'),
    size: size,
    color: color,
  );
}
