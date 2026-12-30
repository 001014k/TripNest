# 장소 조회 통합

홈/리스트 썸네일의 AddressPhotoPreviewService와 상세 화면의 PlacesService는
PlaceLookupRepository.shared를 사용한다. 주소와 장소명을 결합한 검색어의 쉼표,
공백, 영문 대소문자를 정규화해 앱 실행 중 최대 256개 Place ID를 공유한다.
다른 이름/주소를 같은 장소라고 추측하여 합치지는 않는다.

상세 화면은 저장된 이름·주소 로딩 이후 사진을 포함한 Place Details를 한 번 요청한다.
사진 위젯은 그 응답의 photos를 기다리며 별도의 사진용 Text Search를 하지 않는다.
최초 이름만으로 사진을 조회하고 주소 로딩 후 다시 검색하던 경로도 제거했다.

외부 요청 예상 횟수 (사진 1장, 캐시 미스, 성공 경로):
- 기존 상세 진입: Text Search 2회 + Place Details 1회 + Photos 1회
- 최초 상세 진입: Text Search 1회 + Place Details 1회 + Photos 1회
- 이미 식별한 장소 재진입: Text Search 0회 + Place Details 1회 + Photos 1회
이는 모델 테스트/코드 경로 기준이며 실제 청구액 측정값이 아니다.

같은 ID·필드·언어의 진행 중 Details 요청을 합친다. 전체 상세 정보 요청이 진행
중이면 사진 전용 조회도 그 결과를 사용한다. 완료된 응답을 새로운 장기 캐시에
저장하지 않으며, 각 화면은 화면 수명 동안 현재 응답을 사용한다. Photos 미디어의
진행 중 동일 URL 병합은 기존 PlacePhotoResolver가 담당한다. 재진입 사진 다운로드
URL 요청 자체를 0회로 만들지는 않는다. 사진 참조 크기는 공통 600으로 맞춘다.

ID가 404를 반환하면 검색을 한 번 갱신한다. 재검색도 같은 ID이면 반복하지 않는다.
403/네트워크 오류는 정상 결과로 저장하지 않는다. 앱 재시작 시 ID 목록은 사라진다.

정책 확인 결과 Place ID와 Places 콘텐츠의 보관 규칙이 다르므로, 기존 썸네일의
45분 캐시/Hive 저장 기간은 이번 변경에서 확대하지 않았다. 전체 앱의 기존 사진
저장·출처 표기 정책을 검증하거나 Google Cloud 키 제한을 수정한 작업은 아니다.
참고: https://developers.google.com/maps/documentation/places/web-service/policies

검증:
flutter test test/place_lookup_repository_test.dart test/place_photo_requests_test.dart test/place_details_data_test.dart

## 요금 절약 (2026-12-30)
- 장소 검색은 `places.id`만, 사진 목록은 `id,photos`만 요청한다. 둘 다 무료 항목이며 다른 필드를 추가하면 유료가 된다.
- 최초 사진 조회는 ID 검색 1회 + 사진 목록 1회(무료) + 사진 1장(유료)이다.
- 48pt 이하 칸은 사진 대신 `PlaceKeywordThumbnail`을 쓰고, 별점은 홈에서 요청하지 않는다.

## Google 정책에 맞춘 저장 방식 (2026-12-30)
- 이름·주소 칸에는 Google에서 받은 글자 대신 `google-place:<장소 ID>`(검색한 장소) 또는 `google-address:<장소 ID>`(지도에서 찍은 위치의 주소)를 저장한다. 사용자가 직접 쓴 이름은 그대로 저장한다.
- 화면에 보여 줄 때 `PlaceTextResolver`가 이름·주소로 바꾼다. 받은 내용은 30분 동안 메모리에만 둔다. 원래 표기는 `칸이름_ref`에 남으므로, 다시 저장할 때는 반드시 그 값을 쓴다.
- 지도 핀, 리스트 대표 사진, 저장 여부 비교는 이름이 필요 없어 조회하지 않는다.
- 좌표는 `google-place-maintenance` 함수가 7일마다 새로 받는다(보관 한도 30일).
- 적용 순서: 마이그레이션 `20261230100000_google_place_references.sql` → 함수 배포 → `supabase/operations/enable_google_place_refresh_schedule.sql` → `{"mode":"convert"}`로 개수 확인 → `{"mode":"convert","apply":true}`.
- 별점은 저장하지 않으며, 표시할 때는 옆에 `Google Maps`를 적는다.
