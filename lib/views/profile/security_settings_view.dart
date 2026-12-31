import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../viewmodels/profile/security_settings_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/common/tn_parts.dart';

class SecuritySettingsView extends StatefulWidget {
  const SecuritySettingsView({super.key});

  @override
  State<SecuritySettingsView> createState() => _SecuritySettingsViewState();
}

class _SecuritySettingsViewState extends State<SecuritySettingsView> {
  // build()마다 새로 만들지 않도록 화면 수명 동안 한 번만 만듭니다.
  final SecuritySettingsViewModel vm = SecuritySettingsViewModel();

  @override
  Widget build(BuildContext context) {
    final count = vm.connectedCount;
    return Scaffold(
      backgroundColor: TN.canvas,
      body: SafeArea(
        child: Column(children: [
          TNSubAppBar(onBack: () => Navigator.maybePop(context)),
          Expanded(
              child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 32),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const TNPageTitle('로그인 및 보안',
                  subtitle: '연결된 로그인 계정을 확인하세요.'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: TN.card(),
                  child: Row(children: [
                    TNLead(
                        count > 0
                            ? Icons.verified_user_rounded
                            : Icons.shield_outlined,
                        size: 48,
                        background: count > 0
                            ? TN.secondaryContainer
                            : TN.surfaceContainerLow),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('로그인 계정 $count개 연결됨', style: TN.headlineSm),
                          const SizedBox(height: 2),
                          Text(
                              count > 1
                                  ? '어느 계정으로든 로그인할 수 있어요.'
                                  : '연결한 계정으로 로그인할 수 있어요.',
                              style: TN.bodySm),
                        ])),
                  ]),
                ),
              ),
              const Padding(
                  padding: EdgeInsets.fromLTRB(20, 28, 20, 8),
                  child: TNSectionLabel('연결된 로그인 계정')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TNCard(dividerIndent: 16, children: [
                  _AccountRow(
                      title: '이메일',
                      connected: vm.providers.contains('email'),
                      description: '이메일 계정이 연결되어 있어요.',
                      detail: vm.providers.contains('email') ? vm.email : null,
                      icon: const TNLead(Icons.mail_outline_rounded)),
                  _AccountRow(
                      title: 'Google',
                      connected: vm.providers.contains('google'),
                      description: 'Google 계정이 연결되어 있어요.',
                      icon: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                              color: TN.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(TN.radiusMd)),
                          alignment: Alignment.center,
                          child: const SizedBox(
                              width: 22,
                              height: 22,
                              child:
                                  CustomPaint(painter: _GoogleMarkPainter())))),
                  _AccountRow(
                      title: '카카오',
                      connected: vm.providers.contains('kakao'),
                      description: '카카오 계정이 연결되어 있어요.',
                      icon: const TNLead(Icons.chat_bubble_rounded,
                          background: Color(0xFFFEE500),
                          foreground: Color(0xFF191600))),
                ]),
              ),
              const Padding(
                  padding: EdgeInsets.fromLTRB(20, 28, 20, 8),
                  child: TNSectionLabel('계정 보호')),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: TNInner(
                  child: Column(children: [
                    Row(children: [
                      Icon(Icons.devices_outlined, size: 20, color: TN.primary),
                      SizedBox(width: 12),
                      Expanded(
                          child: Text('공용 기기에서는 로그아웃해 주세요.',
                              style: TN.bodyMd)),
                    ]),
                    SizedBox(height: 12),
                    Row(children: [
                      Icon(Icons.gpp_maybe_outlined,
                          size: 20, color: TN.primary),
                      SizedBox(width: 12),
                      Expanded(
                          child: Text('낯선 로그인 내역이 있다면 계정 정보를 확인해 주세요.',
                              style: TN.bodyMd)),
                    ]),
                  ]),
                ),
              ),
            ]),
          )),
        ]),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  final String title;
  final String description;
  final String? detail;
  final bool connected;
  final Widget icon;
  const _AccountRow(
      {required this.title,
      required this.description,
      required this.connected,
      required this.icon,
      this.detail});

  @override
  Widget build(BuildContext context) {
    final badge = TNTag(connected ? '연결됨' : '미연결', primary: connected);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title, style: TN.titleMd),
                const SizedBox(height: 2),
                Text(connected ? description : '연결된 계정이 없어요.',
                    style: TN.bodySm),
                if (detail?.isNotEmpty ?? false)
                  Text(detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TN.bodySm),
                if (largeText) ...[const SizedBox(height: 8), badge],
              ])),
          if (!largeText) ...[const SizedBox(width: 8), badge],
        ]),
      ),
    );
  }
}

/// 로그인 이미지의 어두운 원형 배경 없이 네 가지 색상의 G를 표시합니다.
class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    const rect = Rect.fromLTWH(4, 4, 24, 24);
    for (final segment in [
      (40.0, 95.0, const Color(0xFF34A853)),
      (135.0, 60.0, const Color(0xFFFBBC05)),
      (195.0, 115.0, const Color(0xFFEA4335)),
      (-5.0, 45.0, const Color(0xFF4285F4)),
    ]) {
      canvas.drawArc(rect, segment.$1 * math.pi / 180,
          segment.$2 * math.pi / 180, false, pen..color = segment.$3);
    }
    canvas.drawPath(
        Path()
          ..moveTo(17, 16)
          ..lineTo(29, 16)
          ..lineTo(29, 19),
        pen..color = const Color(0xFF4285F4));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}
