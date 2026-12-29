class ScheduleModel {
  final int revision;
  final String id;
  final String userId;
  final String title;
  final DateTime startTime;
  final DateTime endTime;
  final String? placeId;
  final double? latitude;
  final double? longitude;
  final int colorValue;
  final List<String>? collaboratorIds; // 친구 협업 용

  ScheduleModel({
    this.revision = 1,
    required this.id,
    required this.userId,
    required this.title,
    required this.startTime,
    required this.endTime,
    this.placeId,
    this.latitude,
    this.longitude,
    required this.colorValue,
    this.collaboratorIds,
  });

  factory ScheduleModel.fromJson(Map<String, dynamic> j) => ScheduleModel(
        revision: (j['revision'] as num?)?.toInt() ?? 1,
        id: j['id'],
        userId: j['user_id'],
        title: j['title'],
        startTime: DateTime.parse(j['start_time']),
        endTime: DateTime.parse(j['end_time']),
        placeId: j['place_id'],
        // JSON에서 정수 좌표(예: 37)는 int로 오므로 num으로 받아 변환합니다.
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        colorValue: (j['color_value'] as num).toInt(),
        collaboratorIds:
            (j['collaborator_ids'] as List?)?.map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'start_time': startTime.toUtc().toIso8601String(),
        'end_time': endTime.toUtc().toIso8601String(),
        'place_id': placeId,
        'latitude': latitude,
        'longitude': longitude,
        'color_value': colorValue,
        'collaborator_ids': collaboratorIds,
      };
}

/// 시작·종료 시간만 바꾼 일정을 만듭니다. 나머지 값과 revision은 그대로 둡니다.
ScheduleModel scheduleWithTimes(
        ScheduleModel item, DateTime start, DateTime end) =>
    ScheduleModel(
        id: item.id,
        userId: item.userId,
        title: item.title,
        startTime: start,
        endTime: end,
        revision: item.revision,
        placeId: item.placeId,
        latitude: item.latitude,
        longitude: item.longitude,
        colorValue: item.colorValue,
        collaboratorIds: item.collaboratorIds);
