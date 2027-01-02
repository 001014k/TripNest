/// 리스트가 없는 사람에게 보여 주는 예시 리스트입니다.
/// 앱에 넣어 둔 글이라 서버나 유료 장소 조회를 쓰지 않습니다.
typedef SamplePlace = ({String name, String note, String keyword});

abstract final class SampleList {
  static const name = '강릉 1박 2일';
  static const List<SamplePlace> places = [
    (name: '경포호수광장', note: '호수를 따라 걷기 좋은 곳', keyword: '자연'),
    (name: '초당 순두부 마을', note: '순두부 가게가 모여 있는 동네', keyword: '음식점'),
    (name: '안목 커피거리', note: '바다를 보며 커피 마시는 거리', keyword: '카페'),
    (name: '강문해변', note: '경포 옆 작은 바닷가', keyword: '자연'),
    (name: '오죽헌', note: '신사임당과 율곡 이이의 옛집', keyword: '관광명소'),
  ];
}
