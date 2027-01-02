import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// 서버가 금지어 때문에 저장을 막았을 때의 안내입니다. 다른 오류면 null입니다.
String? blockedWordMessage(Object error) =>
    error is PostgrestException && error.message.contains('BLOCKED_WORD')
        ? '욕설이나 불쾌한 표현이 들어 있어요. 표현을 바꿔 주세요.'
        : null;
