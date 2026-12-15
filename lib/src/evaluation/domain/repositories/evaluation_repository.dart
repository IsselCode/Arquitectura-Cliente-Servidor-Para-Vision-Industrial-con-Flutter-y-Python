import 'package:issel_code_widgets/issel_core.dart';

import '../../../inspection_setup/domain/repositories/machine_io_repository.dart';
import '../entities/inspection.dart';

abstract interface class EvaluationRepository {
  Future<AppResult<InferenceSession>> loadSession(String workspace);
  Future<AppResult<InferenceSession>> start(String workspace);
  Future<AppResult<InferenceSession>> stop(String workspace);
  Future<AppResult<PieceCounters>> loadCounters(String workspace);
  Stream<EvaluationEvent> watchInspections(String workspace);
}
