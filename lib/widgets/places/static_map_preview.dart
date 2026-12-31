import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../design/tripnest_tokens.dart';
import '../../services/infrastructure/server_api_client.dart';

/// 서버 프록시를 거친 정적 지도 이미지 위에 가운데 핀을 올린 미리보기입니다.
/// 로그인 전이면 회색 지도 자리만, 불러오지 못하면 다시 불러오기 버튼을 보여줘요.
class StaticMapPreview extends StatefulWidget {
  const StaticMapPreview(
      {super.key,
      required this.position,
      this.pinIcon = Icons.add_location_rounded,
      this.onTap,
      this.loader});
  final LatLng position;
  final IconData pinIcon;

  /// 지도를 눌렀을 때 할 일입니다. 없으면 보기만 하는 지도예요.
  final VoidCallback? onTap;

  /// 테스트에서 네트워크 대신 쓸 조회 함수입니다. 실패하면 예외를 던져요.
  final Future<Uint8List?> Function(String url)? loader;

  @override
  State<StaticMapPreview> createState() => _StaticMapPreviewState();
}

class _StaticMapPreviewState extends State<StaticMapPreview> {
  // 같은 위치는 앱을 켜 둔 동안 한 번만 요청합니다. 실패한 결과는 남기지 않아요.
  static final _cache = <String, Future<Uint8List?>>{};

  late Future<Uint8List?> _image = _load();

  @override
  void didUpdateWidget(StaticMapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position) _image = _load();
  }

  String get _url {
    final p = widget.position;
    return Uri.https('maps.googleapis.com', '/maps/api/staticmap', {
      'center':
          '${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}',
      'zoom': '16',
      'size': '640x328',
      'scale': '2',
      'format': 'png',
      'style': 'saturation:-75|lightness:20',
      'key': 'server-managed',
    }).toString();
  }

  static Future<Uint8List?> _fetch(String url) async {
    final response = await ServerApiClient()
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('지도 이미지를 불러오지 못했어요.');
    }
    return response.bodyBytes;
  }

  static bool get _signedIn {
    try {
      return Supabase.instance.client.auth.currentSession != null;
    } catch (_) {
      return false; // Supabase를 아직 준비하지 않은 경우입니다.
    }
  }

  Future<Uint8List?> _load() {
    // 로그인 전에는 요청하지 않고, 그 결과를 저장하지도 않습니다.
    if (widget.loader == null && !_signedIn) return Future.value();
    final url = _url;
    final cached = _cache[url];
    if (cached != null) return cached;
    final request = (widget.loader ?? _fetch)(url);
    _cache[url] = request;
    request.then<void>((_) {}, onError: (_) {
      if (identical(_cache[url], request)) _cache.remove(url);
    });
    return request;
  }

  void _retry() {
    final next = _load();
    setState(() {
      _image = next;
    });
  }

  static const _placeholder = ColoredBox(color: Color(0xFFEEF0F1));

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: TN.card(),
        // 모서리의 저작권 글자가 둥근 테두리에 잘리지 않게 안쪽에 여백을 둡니다.
        padding: const EdgeInsets.all(4),
        // 이미지와 같은 비율로 보여줘야 아래쪽 Google 로고가 잘리지 않습니다.
        child: AspectRatio(
          aspectRatio: 640 / 328,
          child: FutureBuilder<Uint8List?>(
            future: _image,
            builder: (context, snapshot) {
              final done = snapshot.connectionState == ConnectionState.done;
              if (done && snapshot.hasError) {
                return Stack(fit: StackFit.expand, children: [
                  _placeholder,
                  Center(
                    child: TextButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      label: const Text('지도 다시 불러오기'),
                    ),
                  ),
                ]);
              }
              return Semantics(
                label: widget.onTap == null ? '선택한 위치 지도' : '지도에서 위치 보기',
                image: widget.onTap == null,
                button: widget.onTap != null,
                child: Stack(fit: StackFit.expand, children: [
                  if (done && snapshot.data != null)
                    Image.memory(snapshot.data!,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => _placeholder)
                  else
                    _placeholder,
                  Center(child: _pin()),
                  if (widget.onTap != null)
                    Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: widget.onTap)),
                ]),
              );
            },
          ),
        ),
      );

  Widget _pin() => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
            color: TN.primary,
            shape: BoxShape.circle,
            border: Border.all(color: TN.surface, width: 2),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x241A1C1D), blurRadius: 6, offset: Offset(0, 2))
            ]),
        child: Icon(widget.pinIcon, color: TN.onPrimary, size: 22),
      );
}
