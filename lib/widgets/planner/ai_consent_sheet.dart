import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../services/auth/auth_service.dart';
import '../../services/auth/consent_service.dart';
import '../common/app_overlays.dart';
import '../common/app_snack.dart';

/// AI에 정보를 보내기 전에 동의했는지 확인하고, 안 했으면 안내 창을 엽니다.
/// true일 때만 AI 기능을 이어서 쓸 수 있습니다.
Future<bool> ensureAiConsent(BuildContext context,
    {ConsentService? service, String? userId}) async {
  final id = userId ?? AuthService().currentUser?.id;
  // 로그인하지 않았으면 서버가 AI 요청을 받지 않아 나가는 정보가 없습니다.
  if (id == null) return true;
  final consents = service ?? ConsentService();
  try {
    if (await consents.isAiAgreed(id)) return true;
  } catch (error) {
    // 기록을 읽지 못했으면 동의한 것으로 보지 않고 다시 묻습니다.
    debugPrint('AI 동의 확인 실패: ${error.runtimeType}');
  }
  if (!context.mounted) return false;
  // 질문을 쓰다가 열리면 작은 화면에서 안내가 가려지므로 키보드를 먼저 닫습니다.
  FocusManager.instance.primaryFocus?.unfocus();
  final agreed = await showAppSheet<bool>(
      context: context, builder: (_) => const AiConsentSheet(agreed: false));
  if (agreed != true || !context.mounted) return false;
  return _save(consents, id, true, context);
}

/// MY 화면에서 안내를 다시 보고 동의를 바꿉니다.
Future<void> manageAiConsent(BuildContext context,
    {ConsentService? service, String? userId}) async {
  final id = userId ?? AuthService().currentUser?.id;
  if (id == null) return;
  final consents = service ?? ConsentService();
  final bool current;
  try {
    current = await consents.isAiAgreed(id);
  } catch (error) {
    debugPrint('AI 동의 확인 실패: ${error.runtimeType}');
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('동의 상태를 불러오지 못했어요. 다시 시도해 주세요.'));
    }
    return;
  }
  if (!context.mounted) return;
  final choice = await showAppSheet<bool>(
      context: context, builder: (_) => AiConsentSheet(agreed: current));
  if (choice == null || choice == current || !context.mounted) return;
  if (await _save(consents, id, choice, context) && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(appSnackBar(
        choice ? 'AI 기능을 쓸 수 있어요.' : '동의를 거뒀어요. AI 기능을 쓸 때 다시 물어볼게요.',
        kind: AppSnackKind.success));
  }
}

Future<bool> _save(ConsentService consents, String userId, bool agreed,
    BuildContext context) async {
  try {
    await consents.saveAi(userId, agreed: agreed);
    return true;
  } catch (error) {
    debugPrint('AI 동의 저장 실패: ${error.runtimeType}');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar('동의 내용을 저장하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.'));
    }
    return false;
  }
}

class AiConsentSheet extends StatelessWidget {
  const AiConsentSheet({super.key, required this.agreed});

  /// 이미 동의한 상태면 동의를 거두는 버튼을 보여 줍니다.
  final bool agreed;

  static const _items = [
    (
      Icons.business_rounded,
      '받는 곳',
      'Google의 AI 서비스 Gemini (미국 등 Google 시설이 있는 국가)'
    ),
    (
      Icons.chat_bubble_outline_rounded,
      '보내는 정보',
      '입력한 질문과 이어진 대화, 고른 지역과 조건. 현재 위치를 고르면 약 1km 단위로 줄인 위치'
    ),
    (
      Icons.auto_awesome_outlined,
      '쓰는 이유',
      '여행 추천 답변을 만들고, 공유한 링크에서 장소를 찾기 위해서예요.'
    ),
    (
      Icons.schedule_rounded,
      '보관',
      '대화는 최근 11개까지 TripNest에 저장돼요. '
          'Google은 보낸 내용을 자기 제품을 개선하는 데 쓰지 않아요. 잘못된 사용을 찾거나 법을 지키기 위해 일정 기간 보관할 수 있어요.'
    ),
    (
      Icons.link_rounded,
      '공유한 링크',
      '링크를 공유하면 장소를 찾기 위해 그 게시물의 글이 Google AI로 전달돼요.'
    ),
  ];

  @override
  Widget build(BuildContext context) => AppSheet(
        title: 'TripNest는 Google AI를 사용해요',
        subtitle: '아래 정보를 보내도 괜찮은지 확인해 주세요.',
        footer: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(agreed ? '확인' : '동의하고 시작하기'))),
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                  foregroundColor: agreed ? TN.error : TN.onSurfaceVariant,
                  minimumSize: const Size(48, 44)),
              child: Text(agreed ? '동의 거두기' : '동의하지 않기')),
        ]),
        children: [
          for (final (icon, title, body) in _items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 22, color: TN.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title, style: TN.titleMd),
                      const SizedBox(height: 2),
                      Text(body, style: TN.bodyMd),
                    ])),
              ]),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Text(
                '주민등록번호나 비밀번호 같은 민감한 정보는 입력하지 마세요. AI 답변은 틀릴 수 있어요.\n'
                '동의하지 않아도 다른 기능은 그대로 쓸 수 있고, MY에서 언제든 바꿀 수 있어요.',
                style: TN.bodySm),
          ),
        ],
      );
}
