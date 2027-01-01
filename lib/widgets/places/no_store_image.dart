import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../models/places/place_photo.dart';
import '../common/app_photo_hero.dart';

/// 현재 사진 위젯과 그 출처 창에서만 공유하는 표시용 상태입니다.
/// 전역/파일 캐시로 등록하지 않으며 소유 위젯 종료 시 해제합니다.
class PhotoDisplaySession {
  /// [bytes]를 주면 앞 화면에서 이미 받은 사진을 이어서 쓰고 내려받지 않습니다.
  PhotoDisplaySession(this.url, {this.clientFactory, Uint8List? bytes})
      : _bytes = bytes,
        _pending = bytes == null ? null : Future.value(bytes);
  final String url;
  final http.Client Function()? clientFactory;
  Future<Uint8List>? _pending;
  Uint8List? _bytes;
  http.Client? _client;
  bool _disposed = false;
  Uint8List? get bytes => _bytes;
  Future<Uint8List> load() => _pending ??= _fetch();
  Future<Uint8List> _fetch() async {
    if (_disposed) throw StateError('Photo display closed');
    final client = _client = (clientFactory ?? http.Client.new)();
    try {
      final response = await client.get(Uri.parse(url), headers: {
        'Cache-Control': 'no-store'
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200 || _disposed) {
        throw StateError('Photo unavailable');
      }
      return _bytes = response.bodyBytes;
    } catch (_) {
      _pending = null;
      rethrow;
    } finally {
      client.close();
    }
  }

  void dispose() {
    _disposed = true;
    _client?.close();
    if (_bytes != null) {
      PaintingBinding.instance.imageCache.evict(MemoryImage(_bytes!));
    }
    _bytes = null;
    _pending = null;
  }
}

/// 파일 캐시 없이 표시 중인 이미지 바이트만 유지합니다.
class NoStoreImage extends StatefulWidget {
  const NoStoreImage(
      {super.key,
      required this.url,
      required this.placeholder,
      this.fit = BoxFit.cover,
      this.onReady,
      this.clientFactory,
      this.session});
  final String url;
  final PhotoDisplaySession? session;
  final Widget placeholder;
  final BoxFit fit;
  final VoidCallback? onReady;
  final http.Client Function()? clientFactory;
  @override
  State<NoStoreImage> createState() => _NoStoreImageState();
}

class _NoStoreImageState extends State<NoStoreImage> {
  http.Client? _client;
  Uint8List? _bytes;
  int _revision = 0;
  bool _reported = false;
  PhotoHeroSource? _hero;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hero = PhotoHeroSource.maybeOf(context);
    if (identical(hero, _hero)) return;
    _hero?.clear(this);
    _hero = hero;
    _shareWithHero();
  }

  /// 화면 전환 때 다시 내려받지 않도록 지금 표시 중인 이미지를 알려 줍니다.
  void _shareWithHero() {
    final bytes = _bytes;
    if (bytes != null) {
      _hero?.show(this, MemoryImage(bytes), widget.fit,
          isGoogle: isGooglePhotoUrl(widget.url));
    }
  }

  @override
  void didUpdateWidget(covariant NoStoreImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.session != widget.session) {
      _release();
      _reported = false;
      _load();
    }
  }

  void _ready() {
    if (_reported) return;
    _reported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReady?.call();
    });
  }

  Future<void> _load() async {
    final revision = ++_revision;
    if (widget.session != null) {
      try {
        final bytes = await widget.session!.load();
        if (mounted && revision == _revision) {
          setState(() => _bytes = bytes);
          _shareWithHero();
        }
      } catch (_) {
        if (mounted && revision == _revision) setState(_ready);
      }
      return;
    }
    final client = _client = (widget.clientFactory ?? http.Client.new)();
    try {
      final response = await client.get(Uri.parse(widget.url), headers: {
        'Cache-Control': 'no-store'
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw StateError('Photo download failed');
      if (mounted && revision == _revision) {
        setState(() => _bytes = response.bodyBytes);
        _shareWithHero();
      }
    } catch (_) {
      if (mounted && revision == _revision) setState(_ready);
    } finally {
      client.close();
    }
  }

  void _release() {
    _hero?.clear(this);
    _client?.close();
    final bytes = _bytes;
    if (bytes != null && widget.session == null) {
      PaintingBinding.instance.imageCache.evict(MemoryImage(bytes));
    }
    _bytes = null;
  }

  @override
  void dispose() {
    _revision++;
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _bytes == null
      ? widget.placeholder
      : Image.memory(_bytes!,
          fit: widget.fit,
          width: double.infinity,
          height: double.infinity, frameBuilder: (_, child, frame, __) {
          if (frame != null) _ready();
          return frame == null ? widget.placeholder : child;
        }, errorBuilder: (_, __, ___) {
          _ready();
          return widget.placeholder;
        });
}
