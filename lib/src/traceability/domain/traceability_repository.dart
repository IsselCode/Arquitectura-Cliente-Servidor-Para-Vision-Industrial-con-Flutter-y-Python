import 'dart:typed_data';

import 'package:issel_code_widgets/issel_core.dart';

enum TraceVerdict {
  ok('OK'),
  ng('NG'),
  error('ERROR');

  const TraceVerdict(this.apiValue);
  final String apiValue;
}

typedef TraceDay = ({String workspaceKey, String date});
typedef TraceFilters = ({TraceVerdict? verdict, String? scan});

typedef TraceInspection = ({
  int id,
  String? scan,
  String date,
  String time,
  TraceVerdict verdict,
  bool hasImage,
});

typedef TracePage = ({
  int limit,
  int offset,
  int total,
  List<TraceInspection> items,
});

typedef TraceToolResult = ({String type, String status, num? percentage});

typedef TraceDetail = ({
  TraceInspection inspection,
  List<TraceToolResult> tools,
  num? elapsedMs,
});

abstract interface class TraceabilityRepository {
  Future<AppResult<void>> selectDay(TraceDay day);
  Future<AppResult<TracePage>> loadPage(
    TraceDay day, {
    required int offset,
    required TraceFilters filters,
  });
  Future<AppResult<TraceDetail>> loadInspection(TraceDay day, int id);
  Future<AppResult<Uint8List>> loadImage(TraceDay day, int id);
}
