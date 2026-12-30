import 'package:flutter/material.dart';

/// 작은 사진과 그 옆의 [PhotoCredit]을 이어 줍니다.
///
/// 폭이 좁아 사진 위에 'Google Maps' 출처를 넣을 수 없을 때, 이 범위 안에
/// 있으면 아이콘 대신 사진을 보여 주고 출처는 [PhotoCredit] 자리에 적습니다.
/// 출처를 누르면 그 사진의 작성자를 열므로 사진 한 장마다 하나씩 감쌉니다.
/// 따라서 이 위젯으로 감싼 곳에는 반드시 [PhotoCredit]을 함께 넣어야 합니다.
class PhotoCreditScope extends StatefulWidget {
  const PhotoCreditScope({super.key, required this.child});
  final Widget child;

  static PhotoCreditScopeState? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_PhotoCreditInherited>()
      ?.state;

  @override
  State<PhotoCreditScope> createState() => PhotoCreditScopeState();
}

class PhotoCreditScopeState extends State<PhotoCreditScope> {
  final _credits = ValueNotifier<Map<Object, VoidCallback>>(const {});

  /// [openSource]가 null이면 [owner]의 출처를 지웁니다.
  void setCredit(Object owner, VoidCallback? openSource) {
    if (!mounted || (openSource != null) == _credits.value.containsKey(owner)) {
      return;
    }
    _credits.value = {
      for (final entry in _credits.value.entries)
        if (entry.key != owner) entry.key: entry.value,
      if (openSource != null) owner: openSource,
    };
  }

  @override
  void dispose() {
    _credits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PhotoCreditInherited(state: this, child: widget.child);
}

class _PhotoCreditInherited extends InheritedWidget {
  const _PhotoCreditInherited({required this.state, required super.child});
  final PhotoCreditScopeState state;
  @override
  bool updateShouldNotify(_PhotoCreditInherited old) => old.state != state;
}

/// 작은 Google 사진 옆에 적는 출처입니다. 누르면 사진과 작성자 정보를 엽니다.
class PhotoCredit extends StatelessWidget {
  const PhotoCredit({super.key, this.reserveSpace = true});

  /// 사진이 늦게 떠도 목록이 밀리지 않도록 글자 자리를 미리 비워 둡니다.
  final bool reserveSpace;

  @override
  Widget build(BuildContext context) {
    final scope = PhotoCreditScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
        valueListenable: scope._credits,
        builder: (context, credits, _) {
          final visible = credits.isNotEmpty;
          if (!visible && !reserveSpace) return const SizedBox.shrink();
          return Visibility(
              visible: visible,
              maintainSize: true,
              maintainState: true,
              maintainAnimation: true,
              child: InkWell(
                  onTap: credits.length == 1 ? credits.values.first : null,
                  child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 2),
                      // 출처는 줄바꿈하거나 말줄임표로 자르지 않습니다.
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('Google Maps',
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: 0,
                                  color: Color(0xFF5E5E5E)))))));
        });
  }
}
