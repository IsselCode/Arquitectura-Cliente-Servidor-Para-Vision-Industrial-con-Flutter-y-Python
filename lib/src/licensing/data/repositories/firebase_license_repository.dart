import 'dart:convert';
import 'package:arquitectura_cliente_sistema_vision/src/licensing/domain/entities/license_entity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:issel_code_widgets/issel_core.dart';
import 'package:arquitectura_cliente_sistema_vision/src/devices/domain/entities/device_entity.dart';

import '../../../../core/errors/repository_result.dart';
import '../../domain/repositories/license_repository.dart';

const _licenseKey = "licenseKey";
const _licenseLimit = "licenseLimit";
const _responsablePersonName = "responsablePersonName";
const _client = "client";
const _system = "system";

class FirebaseLicenseRepository implements LicenseRepository {
  FirebaseFirestore firestore;
  FlutterSecureStorage storage;

  FirebaseLicenseRepository({required this.firestore, required this.storage});

  @override
  Future<AppResult<LicenseEntity>> activateLicense(String key) =>
      repositoryResult(() => _activateLicense(key));

  @override
  Future<AppResult<LicenseEntity>> verifyLicense() =>
      repositoryResult(_verifyLicense);

  Future<bool> insertLicense(DeviceEntity device, String license) async {
    final url = Uri.parse(
      'http://${device.host}:${device.port}/api/config/license',
    );

    final body = jsonEncode({"license": license});

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: body,
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded["license"] == true;
      } else {
        throw AppException(message: decoded["detail"]);
      }
    } on AppException {
      rethrow;
    } catch (e) {
      throw UnimplementedError("Error desconocido");
    }
  }

  Future<LicenseEntity> _activateLicense(String license) async {
    try {
      // Verificar si existe la licencia
      CollectionReference colRef = firestore.collection("licenses");
      DocumentReference docRef = colRef.doc(license);
      DocumentSnapshot docSnap = await docRef.get();
      bool exists = docSnap.exists;
      if (!exists) {
        throw AppException(message: "La licencia no existe");
      }

      final data = docSnap.data() as Map<String, dynamic>;
      final int uses = data["uses"];
      final int limit = data["limit"];

      // Actualizar el estado a true en Firestore
      if (uses + 1 >= limit) {
        await docRef.update({"status": true, "uses": FieldValue.increment(1)});
      } else {
        await docRef.update({"uses": FieldValue.increment(1)});
      }

      // Leer datos del documento
      final String responsablePersonName = data["responsable_person_name"];
      final String company = data["company"];
      final String system = data["system"];

      // Guardar la licencia en secure storage
      await storage.write(key: _licenseKey, value: true.toString());
      await storage.write(key: _licenseLimit, value: limit.toString());
      await storage.write(key: _client, value: company);
      await storage.write(key: _system, value: system);
      await storage.write(
        key: _responsablePersonName,
        value: responsablePersonName,
      );

      return LicenseEntity(
        activated: true,
        limit: limit,
        company: company,
        system: system,
        responsablePersonName: responsablePersonName,
      );
    } on AppException {
      rethrow;
    } on FirebaseException catch (e) {
      String error = "Error del servidor";
      if (e.code == "permission-denied") {
        error = "La licencia ya fue activada";
      }
      throw AppException(message: error);
    } catch (e) {
      throw AppException(message: "Error desconocido");
    }
  }

  Future<LicenseEntity> _verifyLicense() async {
    try {
      final activatedStr = await storage.read(key: _licenseKey);
      final limitStr = await storage.read(key: _licenseLimit);
      final company = await storage.read(key: _client);
      final system = await storage.read(key: _system);
      final responsablePersonName = await storage.read(
        key: _responsablePersonName,
      );

      // Validar que TODOS los datos existan
      final hasAllData = [
        activatedStr,
        limitStr,
        company,
        system,
        responsablePersonName,
      ].every((value) => value != null && value.trim().isNotEmpty);

      if (!hasAllData || activatedStr != 'true') {
        throw const AppException(
          message: 'Licencia no activada.',
          code: 'license_not_activated',
        );
      }

      // Convertir valores
      final activated = activatedStr == "true";
      final limit = int.tryParse(limitStr!) ?? 0;

      return LicenseEntity(
        activated: activated,
        limit: limit,
        company: company!,
        system: system!,
        responsablePersonName: responsablePersonName!,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(message: "Error desconocido");
    }
  }
}
