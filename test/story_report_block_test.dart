import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/community/community_post_model.dart';
import 'package:fluttertrip/services/community/community_service.dart';
import 'package:fluttertrip/viewmodels/profile/blocked_users_viewmodel.dart';
import 'package:fluttertrip/views/community/community_post_detail_view.dart';
import 'package:fluttertrip/views/profile/blocked_users_view.dart';
import 'package:fluttertrip/widgets/community/report_sheet.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Service implements CommunityService {
  _Service({this.me = 'me'});
  final String? me;
  bool fail = false, blockFails = false;
  final calls = <String>[];
  final blocked = [(id: 'bad', nickname: '나쁜이')];
  List<Map<String, dynamic>> comments = [
    for (final author in ['bad', 'me'])
      {
        'id': 'comment-$author',
        'content': '$author 댓글',
        'author_id': author,
        'created_at': '2027-01-01T00:00:00Z',
        'profiles': {'nickname': author == 'me' ? '나' : '나쁜이'}
      }
  ];
  @override
  String? get currentUserId => me;
  @override
  Future<List<Map<String, dynamic>>> fetchComments(String postId,
          {required bool newestFirst, Map<String, dynamic>? after}) async =>
      comments;
  @override
  Future<Map<String, dynamic>> fetchPostStats(String postId) async =>
      {'likes': 0, 'comments': comments.length, 'liked': false};
  @override
  Future<void> report(
      {required String type,
      required String id,
      required String reason,
      required String detail}) async {
    if (fail) throw Exception('offline');
    calls.add('report $type $id $reason $detail');
    comments = comments.where((row) => row['id'] != id).toList();
  }

  @override
  Future<void> blockUser(String userId) async {
    if (fail || blockFails) throw Exception('offline');
    calls.add('block $userId');
    comments = comments.where((row) => row['author_id'] != userId).toList();
  }

  @override
  Future<List<({String id, String nickname})>> fetchBlockedUsers() async {
    if (fail) throw Exception('offline');
    return blocked;
  }

  @override
  Future<void> unblockUser(String userId) async {
    if (blockFails) throw Exception('offline');
    calls.add('unblock $userId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CommunityPost _post(String author) => CommunityPost(
    id: 'post',
    title: '산책',
    content: '본문',
    destination: null,
    authorId: author,
    authorNickname: author == 'me' ? '나' : '글쓴이',
    createdAt: DateTime(2027));

Future<void> _open(WidgetTester tester, _Service service,
    {String author = 'writer'}) async {
  tester.view.physicalSize = const Size(390, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                              body: CommunityPostDetailView(
                                  post: _post(author), service: service)))),
                  child: const Text('목록'))))));
  await tester.tap(find.text('목록'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        publishableKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false, detectSessionInUri: false),
        httpClient: MockClient((request) async => http.Response(
            jsonEncode([]), 200,
            request: request, headers: {'content-type': 'application/json'})));
  });

  testWidgets('글을 신고하면 이유가 전달되고 목록으로 돌아간다', (tester) async {
    final service = _Service();
    await _open(tester, service);
    await _tap(tester, find.byTooltip('게시글 관리'));
    expect(find.text('게시글 삭제'), findsNothing);
    await _tap(tester, find.text('글 신고하기'));
    // 이유를 고르기 전에는 보낼 수 없습니다.
    await _tap(tester, find.text('신고하기'));
    expect(service.calls, isEmpty);
    await _tap(tester, find.text(ReportReason.spam.label));
    await _tap(tester, find.text('신고하기'));
    expect(service.calls, ['report post post spam ']);
    expect(find.text('목록'), findsOneWidget);
    expect(find.textContaining('신고를 보냈어요'), findsOneWidget);
  });

  testWidgets('댓글을 신고하며 차단하면 댓글만 사라지고 글은 그대로 본다', (tester) async {
    final service = _Service();
    await _open(tester, service);
    // 내 댓글에는 메뉴가 없습니다.
    expect(find.byTooltip('나님 댓글 메뉴'), findsNothing);
    await _tap(tester, find.byTooltip('나쁜이님 댓글 메뉴'));
    await _tap(tester, find.text('댓글 신고하기'));
    await _tap(tester, find.text(ReportReason.abuse.label));
    await _tap(tester, find.text('나쁜이님도 차단하기'));
    await _tap(tester, find.text('신고하기'));
    expect(service.calls, ['report comment comment-bad abuse ', 'block bad']);
    expect(find.text('bad 댓글'), findsNothing);
    expect(find.text('me 댓글'), findsOneWidget);
  });

  testWidgets('차단은 확인을 받고, 실패하면 화면에 머물며 알려 준다', (tester) async {
    final service = _Service()..fail = true;
    await _open(tester, service);
    Future<void> block() async {
      await _tap(tester, find.byTooltip('게시글 관리'));
      await _tap(tester, find.text('작성자 차단하기'));
    }

    await block();
    await _tap(tester, find.text('취소'));
    expect(service.calls, isEmpty);
    await block();
    await _tap(tester, find.text('차단하기'));
    expect(find.textContaining('차단하지 못했어요'), findsOneWidget);
    expect(find.text('본문'), findsOneWidget);
    service.fail = false;
    await block();
    await _tap(tester, find.text('차단하기'));
    expect(service.calls, ['block writer']);
    expect(find.text('목록'), findsOneWidget);
  });

  testWidgets('내 글에는 신고가 없고, 로그인하지 않으면 메뉴가 없다', (tester) async {
    await _open(tester, _Service(), author: 'me');
    await _tap(tester, find.byTooltip('게시글 관리'));
    expect(find.text('게시글 삭제'), findsOneWidget);
    expect(find.text('글 신고하기'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, _Service(me: null));
    expect(find.byTooltip('게시글 관리'), findsNothing);
    expect(find.byTooltip('나쁜이님 댓글 메뉴'), findsNothing);
  });

  testWidgets('차단 목록에서 풀고, 실패하면 그대로 남는다', (tester) async {
    final service = _Service()..blockFails = true;
    await tester.pumpWidget(MaterialApp(
        home: BlockedUsersView(
            viewModel: BlockedUsersViewModel(service: service))));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('차단 풀기'));
    expect(find.text('나쁜이'), findsOneWidget);
    service.blockFails = false;
    await _tap(tester, find.text('차단 풀기'));
    expect(service.calls, ['unblock bad']);
    expect(find.text('차단한 사용자가 없어요.'), findsOneWidget);
  });

  testWidgets('작은 화면과 큰 글자에서도 신고 창이 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.6),
                viewInsets: const EdgeInsets.only(bottom: 220)),
            child: child!),
        home: const Scaffold(
            body: ReportSheet(target: '댓글', nickname: '아주긴닉네임열글자임'))));
    expect(tester.takeException(), isNull);
  });
}
