import '../../widgets/places/address_photo_preview.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/lists/add_markers_to_list_viewmodel.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';
import '../../design/tripnest_tokens.dart';

/// 리스트에 장소 추가 (Clean Minimal)
///
/// 저장한 장소를 검색하고 여러 곳을 골라 한 번에 담습니다.
/// 이미 리스트에 있는 장소는 체크된 상태로 잠겨 있어요.
class AddMarkersToListPage extends StatelessWidget {
  final String listId;

  const AddMarkersToListPage({super.key, required this.listId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AddMarkersToListViewModel()
        ..loadMarkers()
        ..loadMarkersInList(listId),
      child: _AddMarkersBody(listId: listId),
    );
  }
}

class _AddMarkersBody extends StatefulWidget {
  const _AddMarkersBody({required this.listId});
  final String listId;

  @override
  State<_AddMarkersBody> createState() => _AddMarkersBodyState();
}

class _AddMarkersBodyState extends State<_AddMarkersBody> {
  final _selected = <String>{};
  String _query = '';
  bool _saving = false;

  bool _matches(Marker marker) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return (marker.infoWindow.title ?? '').toLowerCase().contains(query) ||
        (marker.infoWindow.snippet ?? '').toLowerCase().contains(query);
  }

  Future<void> _addSelected(AddMarkersToListViewModel vm) async {
    if (_saving || _selected.isEmpty) return;
    setState(() => _saving = true);
    final targets =
        vm.markers.where((m) => _selected.contains(m.markerId.value)).toList();
    final (:added, :failure) =
        await vm.addMarkersToList(targets, widget.listId);
    if (!mounted) return;
    // 담긴 장소는 선택에서 빼고, 못 담은 장소만 남겨 다시 시도할 수 있게 합니다.
    _selected.removeWhere((id) => targets.any(
        (m) => m.markerId.value == id && vm.isMarkerInList(m, widget.listId)));
    setState(() => _saving = false);
    final messenger = ScaffoldMessenger.of(context);
    if (failure == null) {
      messenger.showSnackBar(appSnackBar(added == 1
          ? '${targets.first.infoWindow.title ?? "장소"}을(를) 리스트에 추가했어요.'
          : '$added개 장소를 리스트에 추가했어요.'));
      Navigator.pop(context, true);
    } else {
      // 일부만 담겼다면 담긴 개수와 실패 이유를 함께 알려 주고 화면에 남아요.
      messenger.showSnackBar(appSnackBar(
          added > 0 ? '$added개는 추가했지만 일부를 담지 못했어요. $failure' : failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AddMarkersToListViewModel>();
    final markers = vm.markers.toList();
    final shown = markers.where(_matches).toList();
    return Scaffold(
      backgroundColor: TN.canvas,
      appBar: AppBar(
        backgroundColor: TN.canvas,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        toolbarHeight: 56,
        foregroundColor: TN.onSurface,
        leading: IconButton(
            tooltip: '뒤로 가기',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
        title: const Text('장소 추가', style: TN.headlineSm),
      ),
      bottomNavigationBar: markers.isEmpty
          ? null
          : Container(
              decoration: const BoxDecoration(
                  color: TN.canvas,
                  border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      TN.pageMargin, 12, TN.pageMargin, 12),
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _selected.isEmpty || _saving
                          ? null
                          : () => _addSelected(vm),
                      style: FilledButton.styleFrom(
                          backgroundColor: TN.primary,
                          foregroundColor: TN.onPrimary,
                          disabledBackgroundColor:
                              TN.primary.withValues(alpha: .38),
                          disabledForegroundColor: TN.onPrimary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TN.radiusMd)),
                          textStyle: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: TN.onPrimary))
                          : Text(_selected.isEmpty
                              ? '추가할 장소를 골라 주세요'
                              : '${_selected.length}개 장소 추가'),
                    ),
                  ),
                ),
              ),
            ),
      body: Builder(builder: (context) {
        if (vm.isLoading) {
          return const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: TN.primary)),
              SizedBox(height: 16),
              Text('장소를 불러오고 있어요', style: TN.bodyMd),
            ]),
          );
        }
        // 목록을 아예 못 불러왔을 때만 오류 화면을 보여 줘요.
        // (담기 실패는 스낵바로 알리고 목록은 그대로 둡니다.)
        if (vm.error != null && markers.isEmpty) {
          return _Message(
            icon: Icons.error_outline_rounded,
            title: '장소를 불러오지 못했어요',
            message: '연결을 확인하고 다시 시도해 주세요.',
            actionLabel: '다시 시도',
            onAction: () {
              vm.loadMarkers();
              vm.loadMarkersInList(widget.listId);
            },
          );
        }
        if (markers.isEmpty) {
          return const _Message(
            icon: Icons.location_off_outlined,
            title: '아직 저장한 장소가 없어요',
            message: '지도에서 새로운 장소를 추가해 보세요',
          );
        }
        return ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(
              TN.pageMargin, 12, TN.pageMargin, TN.sectionGap),
          children: [
            Semantics(
                header: true,
                child: const Text('리스트에 추가할 장소를 선택하세요', style: TN.headlineMd)),
            const SizedBox(height: 4),
            Text('장소 ${markers.length}곳 중에서 고를 수 있어요', style: TN.bodyMd),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              style: TN.bodyLg,
              decoration: InputDecoration(
                hintText: '저장한 장소 검색',
                hintStyle:
                    const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
                prefixIcon: const Icon(Icons.search_rounded,
                    size: 22, color: TN.onSurfaceVariant),
                filled: true,
                fillColor: TN.surface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: TN.hairline),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide:
                        const BorderSide(color: TN.primary, width: 1.5)),
              ),
            ),
            const SizedBox(height: 20),
            Row(children: [
              const Expanded(child: Text('저장한 장소', style: TN.labelMd)),
              if (_selected.isNotEmpty)
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: TN.secondaryContainer,
                      borderRadius: BorderRadius.circular(999)),
                  child: Text('${_selected.length}개 선택됨',
                      style: TN.labelMd.copyWith(color: TN.primaryContainer)),
                ),
            ]),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text('검색 결과가 없어요.',
                    textAlign: TextAlign.center, style: TN.bodyMd),
              )
            else
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: TN.card(),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(children: [
                    for (var i = 0; i < shown.length; i++) ...[
                      if (i > 0)
                        const Divider(
                            height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
                      _placeRow(vm, shown[i]),
                    ],
                  ]),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _placeRow(AddMarkersToListViewModel vm, Marker marker) {
    final id = marker.markerId.value;
    final inList = vm.isMarkerInList(marker, widget.listId);
    final checked = inList || _selected.contains(id);
    final busy = vm.isAdding(marker, widget.listId);
    final title = marker.infoWindow.title ?? '제목 없음';
    final address = marker.infoWindow.snippet ?? '';
    return Semantics(
      checked: checked,
      enabled: !inList && !_saving,
      label: '$title${inList ? ', 이미 리스트에 있어요' : ''}',
      excludeSemantics: true,
      child: InkWell(
        // 이미 포함된 장소는 체크된 채로 잠가 다시 추가 요청을 보내지 않아요.
        onTap: inList || _saving || busy
            ? null
            : () => setState(() => _selected.contains(id)
                ? _selected.remove(id)
                : _selected.add(id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(TN.radiusMd),
              child: SizedBox(
                width: 44,
                height: 44,
                child: AddressPhotoPreview(
                    key: ValueKey(id),
                    address: address,
                    title: marker.infoWindow.title,
                    size: 44),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TN.titleMd),
                  if (inList || address.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(inList ? '이미 리스트에 있어요' : address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (busy)
              const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: TN.primary))
            else
              AnimatedContainer(
                duration: TN.stateChange,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: checked
                      ? (inList ? TN.outlineVariant : TN.primary)
                      : TN.surface,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                      color: checked
                          ? (inList ? TN.outlineVariant : TN.primary)
                          : TN.outline,
                      width: 1.5),
                ),
                child: checked
                    ? const Icon(Icons.check_rounded,
                        size: 16, color: TN.onPrimary)
                    : null,
              ),
          ]),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(
      {required this.icon,
      required this.title,
      required this.message,
      this.actionLabel,
      this.onAction});
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                  color: TN.secondaryContainer, shape: BoxShape.circle),
              child: Icon(icon, size: 28, color: TN.primaryContainer),
            ),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: TN.headlineSm),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: TN.bodyMd),
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                      backgroundColor: TN.primary,
                      foregroundColor: TN.onPrimary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TN.radiusMd))),
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: Text(actionLabel!),
                ),
              ),
            ],
          ]),
        ),
      );
}
