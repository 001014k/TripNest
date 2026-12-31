import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/services/places/place_tags.dart';
import 'package:fluttertrip/viewmodels/markers/markerdetail_viewmodel.dart';
import 'package:fluttertrip/widgets/markers/place_memo_sheet.dart';

class _Service extends MarkerService {
  _Service(this.raw)
      : super(
            client: SupabaseClient('https://example.supabase.co', 'test',
                authOptions: const AuthClientOptions(autoRefreshToken: false)));
  String raw;
  bool updates = true;
  String? saved;
  @override
  String? get currentUserId => 'me';
  @override
  Future<String> loadOwnMemo(String userId, String id) async => raw;
  @override
  Future<bool> updateOwnMemo(String userId, String id, String memo) async {
    if (updates) saved = memo;
    return updates;
  }
}

const _marker = Marker(markerId: MarkerId('m'), position: LatLng(37.5, 127));

void main() {
  test('문장 속 태그는 설명에 두고 마지막 줄 태그만 칩으로 고친다', () async {
    final service = _Service('여기 #야경 최고\n#데이트 #산책');
    final vm = MarkerDetailViewModel(_marker, markerService: service);
    final current = await vm.loadEditableMemo();
    expect(current.memo, '여기 #야경 최고');
    expect(current.tags, ['데이트', '산책']);
    await vm.saveMemo(current.memo, ['산책']);
    expect(service.saved, '여기 #야경 최고\n#산책');
    expect(vm.memo, '여기 #야경 최고');
    expect(vm.tags, ['야경', '산책']);
  });

  test('Google 장소 ID는 설명으로 불러오지 않고, 바뀐 행이 없으면 실패로 본다', () async {
    final service = _Service('google-place:ChIJabcd');
    final vm = MarkerDetailViewModel(_marker, markerService: service);
    expect((await vm.loadEditableMemo()).memo, isEmpty);
    // 주인을 확인하기 전에는 수정 버튼을 보여 주지 않습니다.
    expect(vm.canEditMemo, isFalse);
    service.updates = false;
    await expectLater(vm.saveMemo('메모', []), throwsStateError);
    expect(vm.memo, isNull);
  });

  test('태그는 열 개까지만 담고 너무 긴 태그는 돌려준다', () {
    final full = [for (var i = 0; i < 10; i++) '태그$i'];
    expect(PlaceTags.add(full, '더').tags, full);
    expect(PlaceTags.add(full, '더').message, isNotNull);
    expect(PlaceTags.add([], '가' * 21).rest, '가' * 21);
  });

  Future<List<bool?>> open(WidgetTester tester,
      Future<void> Function(String, List<String>) onSave) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final results = <bool?>[];
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async => results.add(
                        await showModalBottomSheet<bool>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => PlaceMemoSheet(
                                placeTitle: '만월다방',
                                memo: '창가 자리',
                                tags: const ['데이트'],
                                onSave: onSave))),
                    child: const Text('열기'))))));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('실패하면 입력을 지키고 알리며, 다시 누르면 저장하고 닫는다', (tester) async {
    final saves = <(String, List<String>)>[];
    final gate = Completer<void>();
    final results = await open(tester, (memo, tags) async {
      saves.add((memo, tags));
      if (saves.length == 1) throw StateError('offline');
      await gate.future;
    });
    await tester.enterText(find.byType(TextField).first, '창가 자리 추천');
    await tester.tap(find.byTooltip('데이트 태그 삭제'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '야경');
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    expect(find.text('창가 자리 추천'), findsOneWidget);
    expect(find.text('#야경'), findsOneWidget);

    await tester.tap(find.text('저장하기'));
    await tester.pump();
    // 저장하는 동안에는 두 번 누를 수 없어요.
    await tester.tap(find.text('저장하는 중…'), warnIfMissed: false);
    gate.complete();
    await tester.pumpAndSettle();
    expect(saves, hasLength(2));
    expect(saves.last.$1, '창가 자리 추천');
    expect(saves.last.$2, ['야경']);
    expect(results, [true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('바뀐 내용이 없으면 요청하지 않고 닫는다', (tester) async {
    var saves = 0;
    final results = await open(tester, (_, __) async => saves++);
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(results, [false]);
  });
}
