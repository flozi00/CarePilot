import 'package:flutter/material.dart';

class CapiMark extends StatelessWidget {
  const CapiMark({this.size = 88, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Capi',
    child: Image.asset(
      'assets/branding/images/capi_mark.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
    ),
  );
}
