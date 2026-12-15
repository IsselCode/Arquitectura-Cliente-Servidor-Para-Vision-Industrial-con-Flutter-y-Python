import 'dart:typed_data';

import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/repositories/master_image_repository.dart';

class ServerMasterImageRepository implements MasterImageRepository {
  const ServerMasterImageRepository(this._api);

  final ServerApi _api;

  String _path(String workspace) =>
      '/workspaces/${Uri.encodeComponent(workspace)}/master-image';

  @override
  Future<AppResult<MasterImage?>> load(String workspace) =>
      repositoryResult(() async {
        try {
          return _readPng(await _api.requestPng('GET', _path(workspace)));
        } on AppException catch (error) {
          if (error.code == 'not_found') return null;
          rethrow;
        }
      });

  @override
  Future<AppResult<MasterImage>> capture(String workspace) => repositoryResult(
    () async =>
        _readPng(await _api.requestPng('POST', '${_path(workspace)}/capture')),
  );

  MasterImage _readPng(Uint8List bytes) {
    const invalid = AppException(
      message: 'La imagen maestra no contiene un encabezado PNG válido.',
    );
    if (bytes.length < 24) throw invalid;
    final header = ByteData.sublistView(bytes);
    // PNG signature followed by IHDR, which stores the original dimensions.
    if (header.getUint32(0) != 0x89504e47 ||
        header.getUint32(4) != 0x0d0a1a0a ||
        header.getUint32(8) != 13 ||
        header.getUint32(12) != 0x49484452) {
      throw invalid;
    }
    final width = header.getUint32(16);
    final height = header.getUint32(20);
    if (width == 0 || height == 0) throw invalid;
    return (bytes: bytes, width: width, height: height);
  }
}
