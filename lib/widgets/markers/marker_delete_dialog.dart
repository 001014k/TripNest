import 'package:fluttertrip/widgets/places/photo_credit.dart';
import '../../models/places/place_photo.dart';
import '../common/app_overlays.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../places/address_photo_preview.dart';

/// 장소 삭제(또는 리스트에서 빼기) 확인 다이얼로그입니다.
/// 공용 [AppConfirmDialog]에 대상 장소 카드를 붙여 보여줘요.
class MarkerDeleteDialog extends StatelessWidget {
  const MarkerDeleteDialog(
      {super.key,
      required this.title,
      required this.address,
      this.imageUrl,
      this.removeFromList = false,
      this.tags = const []});
  final bool removeFromList;
  final String title, address;
  final String? imageUrl;

  /// 예전 화면과의 호환을 위해 남겨 둔 값이에요. 새 디자인에서는 표시하지 않아요.
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    Widget photo() =>
        AddressPhotoPreview(address: address, title: title, size: 44);
    final thumb = imageUrl?.isNotEmpty == true && !isGooglePhotoUrl(imageUrl!)
        ? CachedNetworkImage(
            imageUrl: imageUrl!,
            fit: BoxFit.cover,
            placeholder: (_, __) => const ColoredBox(color: Color(0xFFE8E8E9)),
            errorWidget: (_, __, ___) => photo())
        : photo();
    return AppConfirmDialog(
      icon: removeFromList
          ? Icons.playlist_remove_rounded
          : Icons.delete_outline_rounded,
      destructive: !removeFromList,
      title: removeFromList ? '리스트에서 장소를 뺄까요?' : '장소를 삭제할까요?',
      message: removeFromList
          ? '이 리스트에서만 빠져요.\n장소와 사진·메모는 그대로 남고, 다시 추가할 수 있어요.'
          : '장소와 사진·메모가 함께 사라져요.\n삭제하면 되돌릴 수 없어요.',
      confirmLabel: removeFromList ? '리스트에서 빼기' : '삭제하기',
      detail: PhotoCreditScope(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AppDialogDetail(
              leading: thumb,
              title: title,
              subtitle: address.isEmpty ? '주소 정보 없음' : address,
            ),
            const PhotoCredit(reserveSpace: false),
          ],
        ),
      ),
    );
  }
}
