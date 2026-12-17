import 'package:flutter/material.dart';
import '../../services/ai/ai_usage_repository.dart';

class AiUsageScreen extends StatefulWidget {
  const AiUsageScreen({super.key, this.repository});
  final AiUsageRepository? repository;
  @override
  State<AiUsageScreen> createState() => _AiUsageScreenState();
}

class _AiUsageScreenState extends State<AiUsageScreen> {
  late final _repository = widget.repository ?? AiUsageRepository();
  String? _category;
  int _revision = 0;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  final _rows = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _rows.clear();
    });
    try {
      final rows =
          await _repository.requests(category: _category, offset: _rows.length);
      if (!mounted || revision != _revision) return;
      setState(() {
        _rows.addAll(rows);
        _hasMore = rows.length == 50;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _error = '사용량을 불러오지 못했어요.';
      });
    }
  }

  static String _tokens(dynamic value) => value == null ? '미확인' : '$value';
  static String _categoryName(dynamic value) => switch (value) {
        'recommendation' => '여행 추천',
        'instagram_extraction' => '인스타 추출',
        'link_extraction' => '기타 링크 추출',
        _ => '이전 앱 · 구분 없음',
      };
  static String _date(dynamic value) =>
      DateTime.parse(value as String).toLocal().toString().split('.').first;
  static String _menu(dynamic value) => switch (value) {
        'theme' => '테마',
        'nearby' => '주변',
        'stay' => '숙소',
        'companion' => '동행',
        'history' => '저장 기록',
        'freeform' => '자유 질문',
        _ => '',
      };
  static String _status(dynamic value) => switch (value) {
        'recorded' => '수신한 호출 집계 완료',
        'recording' => '기록 중',
        'unknown' => '최종 사용량 미확인',
        _ => '일부 사용량 미확인',
      };

  Future<void> _details(Map<String, dynamic> row) async {
    final future = _repository.calls(row['request_id'] as String);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
          child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .65,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('호출 내역을 불러오지 못했어요.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(padding: const EdgeInsets.all(20), children: [
              Text('요청별 Gemini 호출',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              SelectableText('요청 ID: ${row['request_id']}'),
              for (final (index, call) in snapshot.data!.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                      '${index + 1}번째 호출 · ${_tokens(call['total_tokens'])} 토큰'),
                  subtitle: Text(
                      '${call['model']}\n${_date(call['started_at'])}\n'
                      '입력 ${_tokens(call['prompt_tokens'])} · 출력 ${_tokens(call['output_tokens'])} · 사고 ${_tokens(call['thinking_tokens'])}\n'
                      '${call['status'] == 'completed' ? '사용량 수신' : '미확인 또는 실패'}'),
                ),
            ]);
          },
        ),
      )),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('AI 사용량'), actions: [
          IconButton(
              tooltip: '새로고침',
              onPressed: () => _load(reset: true),
              icon: const Icon(Icons.refresh)),
        ]),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                const Text(
                    '서버에 기록된 Gemini 사용량이에요. 추천 한 번에 여러 번 호출한 것도 합쳐서 세고, 캐시를 다시 쓴 경우와 Gemini를 쓰지 않는 주변 추천은 빼고 세요.'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: 'all',
                  decoration: const InputDecoration(labelText: '기능'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('전체')),
                    DropdownMenuItem(
                        value: 'recommendation', child: Text('여행 추천')),
                    DropdownMenuItem(
                        value: 'instagram_extraction', child: Text('인스타 추출')),
                    DropdownMenuItem(
                        value: 'link_extraction', child: Text('기타 링크 추출'))
                  ],
                  onChanged: (value) {
                    _category = value == 'all' ? null : value;
                    _load(reset: true);
                  },
                ),
              ])),
          Expanded(
              child: ListView(children: [
            for (final row in _rows)
              ListTile(
                title: Text(
                    '${_categoryName(row['category'])} ${_menu(row['menu'])} · ${row['model_calls']}회 호출'),
                subtitle: Text(
                    '${_date(row['started_at'])}\n합계 ${_tokens(row['total_tokens'])} 토큰 · ${_status(row['status'])}'),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _details(row),
              ),
            if (!_loading && _error == null && _rows.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(24), child: Text('아직 기록된 사용량이 없어요.')),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (_error != null)
              TextButton(
                  onPressed: () => _load(), child: Text('$_error 다시 시도')),
            if (!_loading && _error == null && _hasMore && _rows.isNotEmpty)
              TextButton(onPressed: () => _load(), child: const Text('더 보기')),
          ])),
        ]),
      );
}
