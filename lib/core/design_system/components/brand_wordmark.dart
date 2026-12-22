import 'package:flutter/material.dart';

import '../tokens/brand_tokens.dart';

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 24});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      height: 1,
      letterSpacing: 0.5,
    );

    return Semantics(
      label: 'LIFTRIQ',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'LIFT',
              style: style.copyWith(color: BrandTokens.liftColor),
            ),
            TextSpan(
              text: 'RIQ',
              style: style.copyWith(color: BrandTokens.riqColor),
            ),
          ],
        ),
      ),
    );
  }
}
