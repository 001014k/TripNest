import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../widgets/navigation/tripnest_navigation.dart';

class AppTabController extends ChangeNotifier {
  static const routes = [
    '/home',
    '/map',
    '/schedule',
    '/community',
    '/profile'
  ];
  String current = '/home';
  Route<dynamic>? shellRoute;

  /// 지도에서 장소 패널이 열려 있는 동안 탭 바를 숨기고,
  /// 뒤로 가기를 누르면 이 함수로 패널부터 닫습니다.
  VoidCallback? get closeOverlay => _closeOverlay;
  VoidCallback? _closeOverlay;

  void setOverlay(VoidCallback? close) {
    if (_closeOverlay == close) return;
    _closeOverlay = close;
    notifyListeners();
  }

  /// 화면이 사라지는 중이라 알림 없이 값만 비울 때 씁니다.
  void forgetOverlay() => _closeOverlay = null;

  void select(String route) {
    if (!routes.contains(route) || current == route) return;
    current = route;
    _closeOverlay = null;
    notifyListeners();
  }

  static Future<void> open(BuildContext context, String route) async {
    final controller = context.read<AppTabController?>();
    final shell = controller?.shellRoute;
    if (controller != null && shell != null && shell.isActive) {
      FocusScope.of(context).unfocus();
      Navigator.of(context)
          .popUntil((candidate) => identical(candidate, shell));
      controller.select(route);
    } else {
      await Navigator.pushNamed(context, route);
    }
  }
}

/// 자리는 그대로 둔 채 아래로 내려 숨기는 탭 바입니다.
/// 자리를 없애면 뒤에 있는 지도 여백이 바뀌어 지도가 튀어요.
class HideableTabBar extends StatelessWidget {
  const HideableTabBar({super.key, required this.hidden, required this.child});
  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: hidden,
        child: ExcludeFocus(
          excluding: hidden,
          child: ExcludeSemantics(
            excluding: hidden,
            child: AnimatedSlide(
              offset: hidden ? const Offset(0, 1.3) : Offset.zero,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: child,
            ),
          ),
        ),
      );
}

/// 유지 중인 탭이 다시 보이면 하위 위젯에서 가벼운 데이터를 갱신할 수 있습니다.
class AppTabVisibility extends InheritedWidget {
  const AppTabVisibility(
      {super.key, required this.active, required super.child});
  final bool active;
  static AppTabVisibility? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppTabVisibility>();
  @override
  bool updateShouldNotify(AppTabVisibility oldWidget) =>
      active != oldWidget.active;
}

class AppTabShell extends StatefulWidget {
  const AppTabShell(
      {super.key,
      required this.controller,
      required this.builders,
      this.initialRoute = '/home'});
  final AppTabController controller;
  final Map<String, WidgetBuilder> builders;
  final String initialRoute;
  @override
  State<AppTabShell> createState() => _AppTabShellState();
}

class _AppTabShellState extends State<AppTabShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 200), value: 1);
  late final Animation<double> _opacity =
      _fade.drive(CurveTween(curve: Curves.easeInOut));
  final Map<String, Widget> _pages = {};
  late String _current;
  String? _previous;
  Route<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    _current = widget.initialRoute;
    widget.controller.current = _current;
    widget.controller.addListener(_select);
    _fade.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && _previous != null) {
        setState(() => _previous = null);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    widget.controller.shellRoute = _route;
    if (MediaQuery.disableAnimationsOf(context) && _fade.isAnimating) {
      _fade.value = 1;
    }
  }

  void _select() {
    if (_current == widget.controller.current) return;
    setState(() {
      _previous = _current;
      _current = widget.controller.current;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _previous = null;
      _fade.value = 1;
    } else {
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_select);
    if (identical(widget.controller.shellRoute, _route)) {
      widget.controller.shellRoute = null;
    }
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _pages.putIfAbsent(
        _current, () => Builder(builder: widget.builders[_current]!));
    return PopScope(
      canPop: _current == '/home',
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final closeOverlay = widget.controller.closeOverlay;
        if (closeOverlay != null) {
          closeOverlay();
        } else {
          widget.controller.select('/home');
        }
      },
      child: Scaffold(
        extendBody: true,
        bottomNavigationBar: ListenableBuilder(
          listenable: widget.controller,
          builder: (_, child) => HideableTabBar(
              hidden: widget.controller.closeOverlay != null, child: child!),
          child: TripNestNavigation(
              currentRoute: _current, onSelect: widget.controller.select),
        ),
        body: Stack(fit: StackFit.expand, children: [
          for (final entry in _pages.entries)
            Offstage(
              key: ValueKey(entry.key),
              offstage: entry.key != _current && entry.key != _previous,
              child: AppTabVisibility(
                active: entry.key == _current,
                child: TickerMode(
                  enabled: entry.key == _current,
                  child: HeroMode(
                    enabled: entry.key == _current,
                    child: ExcludeSemantics(
                      excluding: entry.key != _current,
                      child: IgnorePointer(
                        ignoring: entry.key != _current,
                        child: FadeTransition(
                          opacity: entry.key == _current
                              ? _opacity
                              : ReverseAnimation(_opacity),
                          child: entry.value,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
