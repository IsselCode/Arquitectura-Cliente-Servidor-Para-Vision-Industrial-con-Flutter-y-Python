import 'package:issel_code_widgets/issel_core.dart';

typedef PieceCounters = ({int ok, int ng});
typedef PlcStatus = ({bool connected, String? connectedIp});
typedef MachineSettings = ({
  String ip,
  bool externalScanner,
  PieceCounters counters,
  PlcStatus plc,
});

abstract interface class MachineIoRepository {
  Future<AppResult<MachineSettings>> load(String workspace);
  Future<AppResult<PlcStatus>> plcStatus(String workspace);
  Future<AppResult<MachineSettings>> update(
    String workspace, {
    String? ip,
    bool? externalScanner,
    int? ok,
    int? ng,
  });
  Future<AppResult<PieceCounters>> resetCounters(String workspace);
  Future<AppResult<bool>> setLight(String workspace, bool enabled);
}
