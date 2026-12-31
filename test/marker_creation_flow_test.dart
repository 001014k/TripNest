import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:fluttertrip/services/places/place_tags.dart';
import 'package:fluttertrip/views/markers/markercreationscreen_view.dart';
import 'package:fluttertrip/viewmodels/markers/markercreationscreen_viewmodel.dart';

class FakeCreationModel extends MarkerCreationScreenViewModel {
  @override
  Future<void> fetchUserLists() async {}
  @override
  Future<String?> findPlaceId(String title, String address) async => null;
  @override
  List<Map<String, dynamic>> get lists => [
        {'id': 'list-1', 'name': '서울 여행', 'list_bookmarks': <dynamic>[]}
      ];
}

void main() {
  testWidgets(
      'Three steps preserve edits and return the selected category and list',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Map<String, dynamic>? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await Navigator.push<Map<String, dynamic>>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const MarkerCreationScreen(
                                  initialLatLng: LatLng(37.5, 127),
                                  initialTitle: '테스트 장소',
                                  initialAddress: '서울 성동구',
                                  createViewModel: FakeCreationModel.new)));
                    },
                    child: const Text('열기'))))));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    // 이름은 읽기 전용이라 입력칸은 설명과 태그 두 개뿐이에요.
    expect(find.text('테스트 장소'), findsOneWidget);
    expect(find.widgetWithText(TextField, '테스트 장소'), findsNothing);
    // 장소 이름이 주소보다 먼저 나와요.
    expect(tester.getTopLeft(find.text('장소 이름')).dy,
        lessThan(tester.getTopLeft(find.text('주소')).dy));
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).first, '창가 자리가 좋아요');
    await tester.enterText(find.byType(TextField).last, '#데이트 야경, 데이트 ');
    await tester.pumpAndSettle();
    expect(find.text('#데이트'), findsOneWidget);
    expect(find.text('#야경'), findsOneWidget);
    // 태그는 입력칸 위에 있고, 둘 다 아래 버튼에 가리지 않아요.
    final field = tester.getRect(find.byType(TextField).last);
    expect(tester.getRect(find.text('#야경')).bottom, lessThan(field.top));
    expect(
        field.bottom,
        lessThanOrEqualTo(
            tester.getTopLeft(find.widgetWithText(FilledButton, '다음')).dy));
    await tester.tap(find.byTooltip('야경 태그 삭제'));
    await tester.pumpAndSettle();
    expect(find.text('#야경'), findsNothing);
    // 추가를 누르지 않은 태그도 다음으로 넘어갈 때 함께 담겨요.
    await tester.enterText(find.byType(TextField).last, '조용한');
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('카테고리 선택'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pump();
    expect(find.text('카테고리를 선택해 주세요.'), findsOneWidget);
    await tester.tap(find.text('카페'));
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('저장할 리스트 선택'), findsOneWidget);
    await tester.tap(find.text('서울 여행'));
    // 위쪽 '이전 단계' 버튼으로 기본 정보 단계까지 돌아가요.
    await tester.tap(find.byTooltip('이전 단계'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('이전 단계'));
    await tester.pumpAndSettle();
    expect(find.text('테스트 장소'), findsOneWidget);
    expect(find.text('#조용한'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '저장하기'));
    await tester.pumpAndSettle();
    expect(result?['title'], '테스트 장소');
    expect(result?['snippet'], '창가 자리가 좋아요\n#데이트 #조용한');
    expect(result?['keyword'], '카페');
    expect(result?['listId'], 'list-1');
    expect(result?['address'], '서울 성동구');
    expect(tester.takeException(), isNull);
  });

  testWidgets('이름 없는 위치는 이름을 입력받고, 너무 긴 태그는 넘어가지 않는다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
        home: MarkerCreationScreen(
            initialLatLng: LatLng(37.5, 127),
            initialAddress: '서울 성동구',
            createViewModel: FakeCreationModel.new)));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byWidgetPredicate((w) =>
            w is TextField && w.decoration?.hintText == '장소 이름을 입력해 주세요.'),
        '우리만의 장소');
    final tag = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == '예: 데이트, 야경');
    await tester.scrollUntilVisible(tag, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(tag, '가' * 21);
    await tester.tap(find.text('다음'));
    await tester.pump();
    expect(find.text('태그는 20자까지 입력할 수 있어요.'), findsOneWidget);
    expect(find.text('카테고리 선택'), findsNothing);
    await tester.enterText(tag, '산책');
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('카테고리 선택'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('태그 줄은 설명에서 빼고 문장 속 태그와 예전 메모는 그대로 둔다', () {
    final memo = PlaceTags.join(' 좋아요 ', ['데이트', '야경']);
    expect(memo, '좋아요\n#데이트 #야경');
    expect(PlaceTags.of(memo), ['데이트', '야경']);
    expect(PlaceTags.withoutTagLine(memo), '좋아요');
    expect(PlaceTags.withoutTagLine('#야경'), '');
    expect(PlaceTags.withoutTagLine('여기 #야경 최고'), '여기 #야경 최고');
    expect(PlaceTags.join('', const []), '');
  });
}
