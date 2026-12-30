import 'package:flutter/material.dart';

/// Google에서 받은 별점·리뷰 수 등의 옆에 적는 출처입니다.
///
/// Google 정책에 따라 12~16 크기, 기본 굵기로 적고 번역하거나 줄을 바꾸지
/// 않습니다. 색은 흰색, #1F1F1F, #5E5E5E 중에서만 고릅니다.
class GoogleMapsText extends StatelessWidget {
  const GoogleMapsText({super.key, this.onDark = false});

  /// 어두운 사진 위라면 흰색으로 적습니다.
  final bool onDark;

  @override
  Widget build(BuildContext context) => Text('Google Maps',
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          letterSpacing: 0,
          color: onDark ? Colors.white : const Color(0xFF5E5E5E)));
}
