import 'dart:typed_data';

import 'package:issel_code_widgets/issel_core.dart';

typedef MasterImage = ({Uint8List bytes, int width, int height});

abstract interface class MasterImageRepository {
  Future<AppResult<MasterImage?>> load(String workspace);
  Future<AppResult<MasterImage>> capture(String workspace);
}
