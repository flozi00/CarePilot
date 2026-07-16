import 'package:flutter/material.dart';

class CarePilotMark extends StatelessWidget {
  const CarePilotMark({this.size = 88, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'CarePilot',
    child: Image.asset(
      'assets/branding/images/carepilot_mark.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
    ),
  );
}
