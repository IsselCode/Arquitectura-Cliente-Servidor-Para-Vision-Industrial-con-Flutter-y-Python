import 'package:issel_code_widgets/issel_core.dart';

Future<AppResult<T>> repositoryResult<T>(Future<T> Function() operation) async {
  try {
    return AppResult.success(await operation());
  } on AppException catch (exception) {
    return AppResult.error(AppFailure.fromException(exception));
  }
}
