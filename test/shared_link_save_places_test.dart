import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/markers/place_keywords.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_detail_viewmodel.dart';

void main() {
  SharedLinkModel place(int n) => SharedLinkModel(
      id: '$n',
      userId: 'user',
      url: 'https://example.test',
      platform: 'Instagram',
      createdAt: DateTime(2026),
      placeTitle: '장소$n',
      placeAddress: '강원 강릉시 $n',
      placeLatitude: 37.7,
      placeLongitude: 128.9,
      storedAddress: 'google-place:place-id-$n');

  test('Google 장소 분류를 저장용 키워드로 맞춘다', () {
    expect(placeKeywordFromGoogle(['cafe', 'store'], '커피숍'), '카페');
    expect(placeKeywordFromGoogle(['korean_restaurant'], '한식당'), '음식점');
    expect(placeKeywordFromGoogle(['amusement_park'], '놀이공원'), '체험');
    expect(placeKeywordFromGoogle(['national_park'], '국립공원'), '자연');
    expect(placeKeywordFromGoogle(['parking'], '주차장'), '기타');
    expect(placeKeywordFromGoogle(const [], null), '기타');
  });

  test('고른 장소를 한 번에 저장하고 실패한 장소는 저장됨으로 표시하지 않는다', () async {
    final vm = SharedLinkDetailViewModel(place(0),
        ratingLoader: (_) async => {
              'types': ['cafe'],
              'primaryTypeDisplayName': {'text': '카페'}
            });
    addTearDown(vm.dispose);
    final titles = <String>[];
    final keywords = <String>[];
    final saved = await vm.savePlaces([place(0), place(1), place(2)], (
        {required title,
        required address,
        required position,
        required keyword}) async {
      titles.add(title);
      keywords.add(keyword);
      return !title.endsWith('-1');
    });
    expect(saved, 2);
    // Google에서 받은 이름 대신 장소 ID 표기를 저장합니다.
    expect(titles.first, 'google-place:place-id-0');
    expect(keywords, ['카페', '카페', '카페']);
    expect(vm.isSaved(place(0)), isTrue);
    expect(vm.isSaved(place(1)), isFalse);
    expect(vm.isSaved(place(2)), isTrue);
  });
}
