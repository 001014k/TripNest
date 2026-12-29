import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../design/tripnest_tokens.dart';

/// 지도에서 고른 위치를 확인 다이얼로그 없이 바로 보여주는 시트입니다.
/// "이 위치에 장소 저장"을 누르면 true 로 닫힙니다.
class PickedLocationSheet extends StatelessWidget {
  const PickedLocationSheet({super.key, required this.latLng, this.address});
  final LatLng latLng;
  final String? address;

  @override
  Widget build(BuildContext context) {
    final title = (address != null && address!.trim().isNotEmpty)
        ? address!.trim()
        : '선택한 위치';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                          color: TN.secondaryContainer,
                          borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.touch_app_outlined,
                            size: 14, color: TN.primaryContainer),
                        const SizedBox(width: 4),
                        Text('지도에서 고른 위치',
                            style: TN.labelMd
                                .copyWith(color: TN.primaryContainer)),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    Text(title,
                        style: TN.headlineSm,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('이 위치에 새 장소를 저장할 수 있어요.',
                        style: TN.bodyMd.copyWith(color: TN.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Text(
                        '${latLng.latitude.toStringAsFixed(5)}, ${latLng.longitude.toStringAsFixed(5)}',
                        style: TN
                            .monoMd(color: TN.outline)
                            .copyWith(fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                tooltip: '닫기',
                style: IconButton.styleFrom(
                    backgroundColor: TN.surfaceContainerLow),
                onPressed: () => Navigator.pop(context, false),
                icon: const Icon(Icons.close_rounded, size: 21),
              ),
            ]),
            const SizedBox(height: 20),
            Row(children: [
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: TN.onSurface,
                      side: TN.hairline,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TN.radiusMd))),
                  child: const Text('다른 위치'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    style: FilledButton.styleFrom(
                        backgroundColor: TN.primary,
                        foregroundColor: TN.onPrimary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(TN.radiusMd))),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                    label: const Text('이 위치에 장소 저장'),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
