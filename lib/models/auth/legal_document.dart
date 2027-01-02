/// 가입할 때 확인하거나 동의받는 항목입니다.
///
/// [version]을 바꾸면 이전 버전에만 동의한 사람에게 다음 실행 때 다시 묻습니다.
/// 출시할 때 시행일로 바꿔 주세요. 내용은 assets/legal에 있습니다.
enum LegalDocument {
  age('만 18세 이상이에요', version: '18'),
  terms('이용약관', version: 'draft-2', file: 'terms'),
  privacy('개인정보 수집·이용 동의', version: 'draft-2', file: 'privacy_consent'),
  location('위치기반서비스 이용약관',
      version: 'draft-2', file: 'location_terms', required: false);

  const LegalDocument(this.title,
      {required this.version, this.file, this.required = true});

  final String title, version;
  final bool required;

  /// 읽을 내용이 없는 항목(나이 확인)은 null입니다.
  final String? file;
}

/// 동의와 별개로 언제든 볼 수 있어야 하는 개인정보처리방침입니다.
const privacyPolicyTitle = '개인정보처리방침';
const privacyPolicyFile = 'privacy_policy';
