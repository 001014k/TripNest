import 'package:supabase_flutter/supabase_flutter.dart';

/// 서버 내부 응답이나 계정 존재 여부를 그대로 화면에 노출하지 않습니다.
String authErrorMessage(Object error) {
  if (error is AuthException) {
    if (error.statusCode == '429' ||
        error.code == 'over_request_rate_limit' ||
        error.code == 'over_email_send_rate_limit') {
      return '요청이 많아요. 잠시 후 다시 시도해 주세요.';
    }
    if (error.code == 'weak_password') {
      return '더 긴 비밀번호를 사용하고 영문과 숫자를 함께 포함해 주세요.';
    }
    if (error.code == 'captcha_failed') {
      return '보안 인증을 완료한 후 다시 시도해 주세요.';
    }
    return '인증을 마치지 못했어요. 입력한 정보와 이메일 인증 상태를 확인해 주세요.';
  }
  return '연결을 확인한 후 다시 시도해 주세요.';
}
