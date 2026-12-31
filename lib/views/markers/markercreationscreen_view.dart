import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/markers/markercreationscreen_viewmodel.dart';
import '../../services/places/place_reference.dart';
import '../../services/places/place_tags.dart';
import '../../widgets/places/address_photo_preview.dart';
import '../../widgets/places/place_tag_field.dart';
import '../../widgets/places/static_map_preview.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/places/place_keyword_icon.dart';
import '../../widgets/common/app_overlays.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class MarkerCreationScreen extends StatelessWidget {
  final LatLng initialLatLng;
  final String? initialTitle;
  final String? initialAddress;

  /// 이미 알고 있는 Google 장소 ID입니다. 없으면 이름·주소로 찾습니다.
  final String? initialPlaceId;

  /// 테스트에서 가짜 ViewModel을 넣을 때 씁니다.
  final MarkerCreationScreenViewModel Function()? createViewModel;
  const MarkerCreationScreen(
      {required this.initialLatLng,
      this.initialTitle,
      this.initialAddress,
      this.initialPlaceId,
      this.createViewModel,
      super.key});

  // 장소를 저장할 때마다 새로 만들고, 화면을 닫으면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => (createViewModel ?? MarkerCreationScreenViewModel.new)(),
        child: _MarkerCreationBody(
            initialLatLng: initialLatLng,
            initialTitle: initialTitle,
            initialAddress: initialAddress,
            initialPlaceId: initialPlaceId),
      );
}

class _MarkerCreationBody extends StatefulWidget {
  final LatLng initialLatLng;
  final String? initialTitle;
  final String? initialAddress;
  final String? initialPlaceId;
  const _MarkerCreationBody(
      {required this.initialLatLng,
      this.initialTitle,
      this.initialAddress,
      this.initialPlaceId});
  @override
  State<_MarkerCreationBody> createState() => _MarkerCreationScreenState();
}

class _MarkerCreationScreenState extends State<_MarkerCreationBody> {
  late final TextEditingController _title;
  final _memo = TextEditingController();
  final _tagInput = TextEditingController();
  final List<String> _tags = [];
  final _scroll = ScrollController();
  int _step = 0;
  String? _keyword;
  String? _listId;
  String _address = '주소 불러오는 중…';
  bool _loadingLists = true;
  bool _listError = false;
  bool _creating = false;
  bool _saving = false;

  /// 지도에서 직접 찍은 위치의 주소 ID입니다.
  String? _pinAddressId;

  String get _suggestedTitle => widget.initialTitle?.trim() ?? '';

  /// 이름이 정해진 장소는 고칠 수 없습니다. 지도에서 위치만 골라 이름이 없을 때만 입력받습니다.
  bool get _titleLocked => _suggestedTitle.isNotEmpty;

  /// 입력칸의 글자를 태그로 옮깁니다. 추가하지 못한 글자가 있으면 알리고 false를 돌려줍니다.
  bool _addTags() {
    final rejected = <String>[];
    String? message;
    setState(() {
      for (final tag in PlaceTags.parse(_tagInput.text)) {
        if (_tags.contains(tag)) continue;
        if (tag.characters.length > PlaceTags.maxLength) {
          message = '태그는 ${PlaceTags.maxLength}자까지 입력할 수 있어요.';
          rejected.add(tag);
        } else if (_tags.length >= PlaceTags.maxCount) {
          message = '태그는 ${PlaceTags.maxCount}개까지 추가할 수 있어요.';
        } else {
          _tags.add(tag);
        }
      }
      final rest = rejected.join(' ');
      _tagInput.value = TextEditingValue(
          text: rest, selection: TextSelection.collapsed(offset: rest.length));
    });
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(message!));
    }
    return rejected.isEmpty;
  }

  /// 검색·공유로 들어온 장소면 그 Google 장소 ID입니다.
  Future<String?> _findPlaceId() async {
    if (widget.initialPlaceId != null) return widget.initialPlaceId;
    if (_suggestedTitle.isEmpty) return null;
    return context
        .read<MarkerCreationScreenViewModel>()
        .findPlaceId(_suggestedTitle, widget.initialAddress?.trim() ?? '');
  }

  /// 태그가 늘어 입력칸이 밀려도 아래 버튼에 가리지 않도록 끝까지 내립니다.
  void _showTags() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: TN.surfaceEnter, curve: TN.enterCurve);
      });

  /// Google에서 받은 이름·주소 대신 장소 ID를 돌려줍니다.
  /// 사용자가 직접 입력한 이름은 그대로 저장합니다.
  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final typed = _title.text.trim();
    final String? placeId;
    try {
      placeId = await _findPlaceId();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('장소를 확인하지 못했어요. 다시 시도해 주세요.'));
      return;
    }
    if (!mounted) return;
    final pinAddressId = _pinAddressId;
    Navigator.pop(context, <String, dynamic>{
      'title': placeId != null && typed == _suggestedTitle
          ? PlaceReference.place(placeId)
          : typed,
      'displayTitle': typed,
      'snippet': PlaceTags.join(_memo.text, _tags),
      'keyword': _keyword,
      'image': null,
      'listId': _listId,
      'address': placeId != null
          ? PlaceReference.place(placeId)
          : pinAddressId != null
              ? PlaceReference.address(pinAddressId)
              : widget.initialAddress?.trim() ?? '',
    });
  }

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initialTitle ?? '');
    _address = widget.initialAddress?.trim() ?? '';
    _loadAddress();
    _loadLists();
  }

  Future<void> _loadAddress() async {
    if (_address.isNotEmpty) return;
    final vm = context.read<MarkerCreationScreenViewModel>();
    final address = await vm.getAddressFromCoordinates(
        widget.initialLatLng.latitude, widget.initialLatLng.longitude);
    if (!mounted) return;
    setState(() {
      _address = address?.address ?? '주소 정보를 불러올 수 없어요';
      _pinAddressId = address?.placeId;
    });
  }

  Future<void> _loadLists() async {
    setState(() {
      _loadingLists = true;
      _listError = false;
    });
    try {
      await context.read<MarkerCreationScreenViewModel>().fetchUserLists();
    } catch (_) {
      if (mounted) setState(() => _listError = true);
    } finally {
      if (mounted) setState(() => _loadingLists = false);
    }
  }

  void _next() {
    if (_step == 0 && _title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('장소 이름을 입력해 주세요.'));
      return;
    }
    // 추가 버튼을 누르지 않고 남겨 둔 태그도 함께 저장합니다.
    if (_step == 0 && !_addTags()) return;
    if (_step == 1 && _keyword == null) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar('카테고리를 선택해 주세요.'));
      return;
    }
    FocusScope.of(context).unfocus();
    if (_step < 2) {
      setState(() => _step++);
      _scroll.jumpTo(0);
    } else {
      _finish();
    }
  }

  Future<void> _createList() async {
    final name = await showDialog<String>(
        context: context,
        builder: (_) => const AppTextInputDialog(
            title: '새 리스트 만들기',
            subtitle: '새로운 여행 계획을 시작해 보세요.',
            label: '리스트 이름',
            hint: '리스트 이름을 입력해 주세요',
            submitLabel: '만들기',
            icon: Icons.create_new_folder_outlined));
    if (!mounted || name == null || name.trim().isEmpty) return;
    setState(() => _creating = true);
    try {
      final id = await context
          .read<MarkerCreationScreenViewModel>()
          .createList(name.trim());
      if (!mounted) return;
      setState(() => _listId = id);
      await _loadLists();
      if (mounted) await context.read<ListViewModel>().loadLists();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('리스트를 만들지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _memo.dispose();
    _tagInput.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _previous() {
    if (_step == 0) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step--);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  static const _tones = [
    (TN.secondaryContainer, TN.primaryContainer),
    (Color(0xFFEFE4D6), Color(0xFF634119)),
    (Color(0xFFE8E8E9), TN.onSurfaceVariant),
  ];

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MarkerCreationScreenViewModel>();
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _previous();
      },
      child: Scaffold(
        backgroundColor: TN.canvas,
        appBar: AppBar(
          backgroundColor: TN.canvas,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: const Text('장소 추가',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: TN.onSurface)),
          leading: IconButton(
              tooltip: _step == 0 ? '닫기' : '이전 단계',
              color: TN.onSurface,
              icon: Icon(
                  _step == 0
                      ? Icons.close_rounded
                      : Icons.arrow_back_ios_new_rounded,
                  size: _step == 0 ? 22 : 20),
              onPressed: _previous),
          actions: [
            SizedBox(
              width: 56,
              child: Center(
                child: Semantics(
                  label: '${_step + 1}단계 중 3단계',
                  excludeSemantics: true,
                  child: Text('${_step + 1}/3',
                      style: TN.monoMd(color: TN.onSurfaceVariant)
                          .copyWith(fontSize: 13)),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
              color: TN.canvas,
              border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  TN.pageMargin, 12, TN.pageMargin, 12),
              child: FilledButton(
                  onPressed: _creating || _saving ? null : _next,
                  style: FilledButton.styleFrom(
                      backgroundColor: TN.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFE8E8E9),
                      disabledForegroundColor: TN.outline,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TN.radiusMd))),
                  child: Text(_step == 2 ? '저장하기' : '다음',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600))),
            ),
          ),
        ),
        body: Column(children: [
          // 진행 막대: 지난 단계를 누르면 그 단계로 돌아가요.
          Padding(
            padding:
                const EdgeInsets.fromLTRB(TN.pageMargin, 4, TN.pageMargin, 0),
            child: Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    button: i < _step,
                    label: '${['기본 정보', '카테고리', '저장할 리스트'][i]} 단계',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: i < _step
                          ? () {
                              setState(() => _step = i);
                              if (_scroll.hasClients) _scroll.jumpTo(0);
                            }
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: AnimatedContainer(
                          duration: TN.surfaceEnter,
                          curve: TN.enterCurve,
                          height: 4,
                          decoration: BoxDecoration(
                              color: i <= _step
                                  ? TN.primary
                                  : const Color(0xFFE8E8E9),
                              borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
          ),
          Expanded(
              child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(
                      TN.pageMargin, 16, TN.pageMargin, 24),
                  children: [
                if (_step == 0) ...[
                  _heading('기본 정보', '선택한 위치에 새 장소를 저장할 수 있어요.'),
                  StaticMapPreview(position: widget.initialLatLng),
                  const SizedBox(height: 20),
                  _label('장소 이름'),
                  if (_titleLocked)
                    _readOnly(Icons.lock_outline_rounded, _suggestedTitle)
                  else
                    TextField(
                        controller: _title,
                        textInputAction: TextInputAction.next,
                        style:
                            const TextStyle(fontSize: 15, color: TN.onSurface),
                        decoration: _input('장소 이름을 입력해 주세요.')),
                  const SizedBox(height: 20),
                  _label('주소'),
                  _readOnly(Icons.location_on_outlined,
                      _address.isEmpty ? '주소 불러오는 중…' : _address),
                  const SizedBox(height: 20),
                  _label('설명', optional: true),
                  TextField(
                      controller: _memo,
                      minLines: 3,
                      maxLines: 5,
                      style: const TextStyle(
                          fontSize: 15, height: 22 / 15, color: TN.onSurface),
                      decoration: _input('이 장소에 대한 소개나 메모를 남겨주세요.')),
                  const SizedBox(height: 20),
                  _label('태그', optional: true),
                  PlaceTagField(
                      controller: _tagInput,
                      tags: _tags,
                      decoration: _input('예: 데이트, 야경'),
                      onAdd: () {
                        _addTags();
                        _showTags();
                      },
                      onRemove: (tag) => setState(() => _tags.remove(tag))),
                ],
                if (_step == 1) ...[
                  _heading('카테고리 선택', '이 장소에 가장 잘 맞는 카테고리를 선택해 주세요.'),
                  GridView.count(
                    crossAxisCount:
                        MediaQuery.textScalerOf(context).scale(1) > 1.4 ? 2 : 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.08,
                    children: vm.keywords.map((keyword) {
                      final on = _keyword == keyword;
                      return Semantics(
                        selected: on,
                        button: true,
                        child: Material(
                          color: on ? TN.secondaryContainer : Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TN.radiusLg),
                              side: BorderSide(
                                  color: on ? TN.primary : TN.outlineVariant,
                                  width: on ? 1.5 : 1)),
                          child: InkWell(
                            onTap: () => setState(() => _keyword = keyword),
                            borderRadius: BorderRadius.circular(TN.radiusLg),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(placeKeywordIcon(keyword),
                                      size: 28, color: TN.primary),
                                  const SizedBox(height: 8),
                                  Text(keyword == '호텔' ? '숙소' : keyword,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: on
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: TN.onSurface)),
                                ]),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(
                        color: TN.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(TN.radiusMd)),
                    child: Row(children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(TN.radiusMd),
                          child: SizedBox(
                              width: 40,
                              height: 40,
                              child: AddressPhotoPreview(
                                  keyword: _keyword,
                                  address: _address,
                                  title: _title.text,
                                  size: 40))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_title.text.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TN.labelLg),
                              Text(_address,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TN.bodySm),
                            ]),
                      ),
                    ]),
                  ),
                ],
                if (_step == 2) ...[
                  _heading('저장할 리스트 선택', '이 장소를 어떤 리스트에 저장할까요?'),
                  if (_loadingLists)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(
                          color: TN.primary,
                          backgroundColor: Color(0xFFE8E8E9)),
                    )
                  else if (_listError)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                          onPressed: _loadLists,
                          style: TextButton.styleFrom(
                              foregroundColor: TN.primary),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('리스트 다시 불러오기')),
                    )
                  else if (vm.lists.isNotEmpty) ...[
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: TN.card(),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(children: [
                          for (var i = 0; i < vm.lists.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Color(0xFFE8E8E9)),
                            _listRow(vm.lists[i], i),
                          ],
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _NewListButton(
                      busy: _creating, onTap: _creating ? null : _createList),
                  const SizedBox(height: 12),
                  _optionCard(
                    selected: _listId == null,
                    onTap: () => setState(() => _listId = null),
                    leading: Icons.map_outlined,
                    title: '리스트 없이 저장',
                    subtitle: '내 지도에만 장소를 저장해요.',
                  ),
                ],
              ])),
        ]),
      ),
    );
  }

  Widget _radio(bool selected) => AnimatedContainer(
        duration: TN.stateChange,
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: selected ? TN.primary : TN.outline,
              width: selected ? 7 : 1.5),
        ),
      );

  Widget _listRow(Map<String, dynamic> list, int index) {
    final bookmarks = list['list_bookmarks'] as List? ?? [];
    final id = list['id']?.toString();
    final selected = _listId != null && _listId == id;
    final tone = _tones[index % _tones.length];
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: () => setState(() => _listId = id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: tone.$1,
                  borderRadius: BorderRadius.circular(TN.radiusMd)),
              child: Icon(Icons.bookmark_outline_rounded,
                  size: 22, color: tone.$2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(list['name']?.toString() ?? '여행 리스트',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text('${bookmarks.length}개 장소', style: TN.bodySm),
                  ]),
            ),
            const SizedBox(width: 8),
            _radio(selected),
          ]),
        ),
      ),
    );
  }

  Widget _optionCard(
          {required bool selected,
          required VoidCallback onTap,
          required IconData leading,
          required String title,
          String? subtitle}) =>
      Semantics(
        selected: selected,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: TN.card(),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: TN.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(TN.radiusMd)),
                    child: Icon(leading, size: 20, color: TN.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: TN.titleMd),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(subtitle, style: TN.bodySm),
                          ],
                        ]),
                  ),
                  const SizedBox(width: 8),
                  _radio(selected),
                ]),
              ),
            ),
          ),
        ),
      );

  /// 고칠 수 없는 값을 보여 주는 회색 칸입니다.
  Widget _readOnly(IconData icon, String text) => Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(children: [
          Icon(icon, size: 20, color: TN.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 15, color: TN.onSurface))),
        ]),
      );

  InputDecoration _input(String hint) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        borderSide: BorderSide(color: color, width: width));
    return InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: border(TN.outlineVariant, 1),
        focusedBorder: border(TN.primary, 1.5),
        disabledBorder: border(const Color(0xFFE8E8E9), 1),
        border: border(TN.outlineVariant, 1));
  }

  Widget _label(String text, {bool optional = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(TextSpan(
          text: text,
          style: const TextStyle(
              fontSize: 13,
              height: 18 / 13,
              fontWeight: FontWeight.w600,
              color: TN.onSurface),
          children: [
            if (optional)
              const TextSpan(
                  text: ' (선택)',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: TN.onSurfaceVariant)),
          ])));

  Widget _heading(String title, String subtitle) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TN.headlineMd),
        const SizedBox(height: 4),
        Text(subtitle, style: TN.bodyMd),
      ]));
}

/// 점선 테두리의 "새 리스트에 저장하기" 버튼입니다.
class _NewListButton extends StatelessWidget {
  const _NewListButton({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashedBorderPainter(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(TN.radiusLg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: TN.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(TN.radiusMd)),
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(11),
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: TN.primary))
                      : const Icon(Icons.create_new_folder_outlined,
                          size: 20, color: TN.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(busy ? '리스트 만드는 중…' : '새 리스트에 저장하기',
                      style: TN.titleMd.copyWith(color: TN.primary)),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(TN.radiusLg));
    canvas.drawRRect(rrect, Paint()..color = Colors.white);
    final path = Path()..addRRect(rrect.deflate(.5));
    final paint = Paint()
      ..color = TN.outlineVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
