import 'package:flutter/material.dart';

import 'tokens.dart';

/// The launcher icon drawn with widgets: a row of dots with a volt pill and
/// a white marker (a heart rate sitting in its zone).
class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 96, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final u = size / 192;
    Widget dot() => Container(
      width: 16 * u,
      height: 16 * u,
      margin: EdgeInsets.symmetric(horizontal: 3 * u),
      decoration: const BoxDecoration(
        color: Color(0xFF3A4047),
        shape: BoxShape.circle,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF121417),
        borderRadius: BorderRadius.circular(44 * u),
        border: Border.all(color: const Color(0xFF2B3036), width: 3 * u),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              dot(),
              dot(),
              Container(
                width: 52 * u,
                height: 24 * u,
                margin: EdgeInsets.symmetric(horizontal: 6 * u),
                decoration: BoxDecoration(
                  color: AppColors.volt,
                  borderRadius: BorderRadius.circular(12 * u),
                ),
              ),
              dot(),
              dot(),
            ],
          ),
          Transform.translate(
            offset: Offset(10 * u, 0),
            child: Container(
              width: 7 * u,
              height: 76 * u,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F4F5),
                borderRadius: BorderRadius.circular(3.5 * u),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
