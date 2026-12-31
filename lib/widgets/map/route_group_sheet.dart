import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../services/places/place_text_resolver.dart';
import '../common/tn_parts.dart';
import 'map_place_sheets.dart';

/// 번호가 함께 적힌 핀에서 볼 수 있는 장소 하나입니다.
class RouteGroupPlace {
  const RouteGroupPlace(
      {required this.id,
      required this.number,
      required this.keyword,
      required this.isOwn,
      required this.load});
  final String id, keyword;

  /// 방문 순서입니다. 첫 장소가 1이에요.
  final int number;
  final bool isOwn;
  final Future<PlaceText> Function() load;
}

/// 가까이 모여 핀 하나로 묶인 장소 중 볼 곳을 고르는 시트입니다.
class RouteGroupSheet extends StatelessWidget {
  const RouteGroupSheet(
      {super.key, required this.places, required this.onSelect});
  final List<RouteGroupPlace> places;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                          header: true,
                          child: Text('가까이 모인 장소 ${places.length}곳',
                              style: TN.headlineMd)),
                      const SizedBox(height: 4),
                      const Text('어느 장소를 볼지 골라 주세요.', style: TN.bodyMd),
                    ]),
              ),
              const SizedBox(width: 12),
              IconButton(
                  tooltip: '닫기',
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                      backgroundColor: TN.surfaceContainerLow,
                      foregroundColor: TN.onSurface),
                  icon: const Icon(Icons.close_rounded, size: 24)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: TNCard(dividerIndent: 0, children: [
                for (final place in places)
                  Material(
                    type: MaterialType.transparency,
                    child: MapSavedPlaceRow(
                        key: ValueKey(place.id),
                        number: place.number,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        keyword: place.keyword,
                        isOwn: place.isOwn,
                        load: place.load,
                        onTap: () => onSelect(place.id)),
                  ),
              ]),
            ),
          ),
        ]),
      );
}
