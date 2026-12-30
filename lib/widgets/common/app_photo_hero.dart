import 'package:flutter/material.dart';
import '../../navigation/app_tab_shell.dart';
import '../places/google_maps_text.dart';

/// 화면 전환 때 사진이 이어져 움직이게 합니다.
///
/// 기본 Hero는 전환하는 동안 원래 사진 위젯을 없앴다가 새로 만들고, 움직이는
/// 사진도 따로 하나 더 만듭니다. 그러면 상세 화면에 다녀올 때마다 유료 사진을
/// 다시 요청하므로, 원래 사진은 그대로 숨겨 두고 이미 받은 이미지만 움직입니다.
class AppPhotoHero extends StatefulWidget {
  const AppPhotoHero({super.key, required this.tag, required this.child});
  final Object? tag;
  final Widget child;

  @override
  State<AppPhotoHero> createState() => _AppPhotoHeroState();
}

/// 화면에 떠 있는 사진 위젯이 전환용으로 자신의 이미지를 알려 주는 곳입니다.
class PhotoHeroSource {
  ({ImageProvider image, BoxFit fit, bool isGoogle})? _shown;
  Object? _owner;

  static PhotoHeroSource? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PhotoHeroScope>()?.source;

  void show(Object owner, ImageProvider image, BoxFit fit,
      {required bool isGoogle}) {
    _owner = owner;
    _shown = (image: image, fit: fit, isGoogle: isGoogle);
  }

  void clear(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _shown = null;
  }
}

class _PhotoHeroScope extends InheritedWidget {
  const _PhotoHeroScope({required this.source, required super.child});
  final PhotoHeroSource source;
  @override
  bool updateShouldNotify(_PhotoHeroScope old) => old.source != source;
}

/// Hero 안의 내용입니다. 전환용 화면이 [source]와 원래 위젯을 꺼내 씁니다.
class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({super.key, required this.source, required this.child});
  final PhotoHeroSource source;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      _PhotoHeroScope(source: source, child: child);
}

class _AppPhotoHeroState extends State<AppPhotoHero> {
  // 숨겨진 자리로 옮겨도 사진 상태가 유지되도록 같은 키를 씁니다.
  final _photoKey = GlobalKey();
  final _source = PhotoHeroSource();

  static Widget _shuttle(BuildContext context, Animation<double> animation,
      HeroFlightDirection direction, BuildContext from, BuildContext to) {
    // 새로 로딩 중인 상세 화면 대신, 이미 표시된 목록 쪽 사진을 움직입니다.
    final hero = (direction == HeroFlightDirection.push
        ? from.widget
        : to.widget) as Hero;
    final content = hero.child;
    if (content is! _HeroPhoto) {
      return Material(type: MaterialType.transparency, child: content);
    }
    final shown = content.source._shown;
    return Material(
        type: MaterialType.transparency,
        child: shown != null
            ? Stack(fit: StackFit.expand, children: [
                Image(
                    image: shown.image,
                    fit: shown.fit,
                    excludeFromSemantics: true,
                    gaplessPlayback: true),
                // 움직이는 동안에도 Google 사진에는 출처가 보여야 합니다.
                if (shown.isGoogle)
                  Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: Align(
                          alignment: Alignment.bottomLeft,
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: DecoratedBox(
                                  decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(20)),
                                  child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 6),
                                      child: GoogleMapsText(onDark: true)))))),
              ])
            // 아직 받은 사진이 없으면 자리만 보여 주고 새로 요청하지 않습니다.
            : AppTabVisibility(active: false, child: content.child));
  }

  @override
  Widget build(BuildContext context) {
    final photo =
        _HeroPhoto(key: _photoKey, source: _source, child: widget.child);
    if (widget.tag == null || MediaQuery.disableAnimationsOf(context)) {
      return photo;
    }
    return Hero(
      tag: widget.tag!,
      transitionOnUserGestures: true,
      placeholderBuilder: (context, size, child) => SizedBox.fromSize(
          size: size,
          child: Offstage(child: TickerMode(enabled: false, child: child))),
      flightShuttleBuilder: _shuttle,
      child: photo,
    );
  }
}
