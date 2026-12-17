# lib 구조와 MVVM 배치 기준

MVVM 계층을 먼저 구분하고, 각 계층 내부를 기능별로 나눕니다.
동일 기능의 화면과 뷰모델은 같은 하위 폴더명을 사용합니다.

```text
lib/
  main.dart                  앱 시작, Provider 등록, 라우트 연결
  config.dart                기존 앱 설정
  env.dart                   비밀 설정 (기존 위치 유지)
  firebase_options.dart      Firebase 생성 설정 (기존 위치 유지)
  models/<기능>/             데이터 모델과 직렬화
  views/<기능>/              화면과 사용자 상호작용
  viewmodels/<기능>/         화면 상태와 사용자 작업 처리
  services/<기능>/           API, 저장소, 기기 기능 접근
  widgets/<기능>/            기능 전용 UI 구성 요소
  widgets/common/            여러 기능에서 공유하는 UI
  widgets/navigation/        공통 헤더와 하단 내비게이션
  navigation/                라우트 전환 및 탭 상태
  design/                    공통 디자인 값과 지도 스타일
  mappers/                   데이터 모델과 지도 표현 사이 변환
```

## 기능별 위치

| 폴더 | 담당 기능 |
| --- | --- |
| auth | 로그인, 회원가입, 비밀번호 재설정, 초기 진입 |
| home | 홈 대시보드와 홈 섹션 |
| map | 지도 표시, 검색 마커, 방문 순서 |
| markers | 저장 장소, 마커 생성·상세·삭제 |
| places | 장소 검색, 주소·좌표, 사진, 영업시간 |
| lists | 여행 리스트, 협업자, 리스트 권한 |
| community | 여행 이야기, 주변 게시물, 게시물 장소 저장 |
| friends | 친구 목록, 친구 요청, 친구 프로필 |
| shared_links | 공유 수신, 플랫폼 분류, 게시물 추출·저장 |
| schedule | 일정 조회·등록·편집 |
| notifications | 알림 목록·상세·설정, 푸시 연결 |
| profile | MY, 사용자 정보, 로그인 및 보안 |
| planner | AI 여행 플래너 화면과 상태 |
| weather | 날씨 서비스·모델·주간 예보 UI |
| ai | 여러 기능에서 사용하는 Gemini 서비스 |
| infrastructure | 연결 상태, 로컬 DB, Supabase 연결 |

## 파일 추가와 수정 원칙

- 화면은 `views`, 화면 상태는 `viewmodels`, 외부 데이터 접근은 `services`에 둡니다.
- 새 기능의 여러 계층에는 동일한 기능 폴더명을 사용합니다.
- 재사용 위젯은 기능 폴더에 먼저 두고, 실제 여러 기능에서 공유할 때 `common`으로 옮깁니다.
- `marker_info_view`는 여행 리스트 상세 화면이므로 `lists`에 둡니다.
- `story_marker_flow`는 화면 이동을 포함하는 UI 흐름이므로 `widgets/community`에 둡니다.
- 생성 파일(`*.g.dart`)은 원본 모델과 같은 폴더에 둡니다.
- 파일을 이동할 때 `lib`뿐 아니라 `test`, `integration_test`의 import도 함께 갱신합니다.
- 서비스·모델에서 화면을 새로 참조하지 않도록 합니다. 화면이 서비스를 직접 호출하는 기존 부분은 별도 리팩터링 시 뷰모델로 이동합니다.

이번 정리는 파일 배치와 참조 경로를 변경하는 작업입니다. 기존 화면 안에 남아 있는
DB 호출이나 상태 처리까지 모두 분리한 것은 아니며, 클래스명·라우트명과 실행 동작은 유지합니다.
