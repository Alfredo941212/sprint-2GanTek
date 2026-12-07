import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/network/api_client.dart';
import '../models/vaccine.dart';
import 'package:flutter/foundation.dart';

class VaccineCatalogRepository {
  VaccineCatalogRepository({
    ApiClient? apiClient,
  }) : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;
  final DatabaseHelper _databaseHelper = DatabaseHelper.instance;

  Future<void> _saveApiVaccinesLocally(
    List<Map<String, dynamic>> apiVaccines,
  ) async {
    final Database db = await _databaseHelper.database;

    for (final Map<String, dynamic> apiVaccine in apiVaccines) {
      final Vaccine serverVaccine = Vaccine.fromApi(apiVaccine);

      final int? serverId = serverVaccine.serverId;

      if (serverId == null) {
        continue;
      }

      final List<Map<String, dynamic>> existing = await db.query(
        DatabaseHelper.vaccineCatalogTable,
        columns: ['id'],
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );

      final int? localId =
          existing.isEmpty ? null : (existing.first['id'] as num?)?.toInt();

      final Map<String, dynamic> data = serverVaccine.toMap();

      data.remove('id');

      if (localId == null) {
        await db.insert(
          DatabaseHelper.vaccineCatalogTable,
          data,
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      } else {
        await db.update(
          DatabaseHelper.vaccineCatalogTable,
          data,
          where: 'id = ?',
          whereArgs: [localId],
        );
      }
    }
  }

  Future<List<Vaccine>> getAllVaccines() async {
    final Database db = await _databaseHelper.database;

    try {
      final response = await _apiClient.get(
        '/vacunas',
      );

      if (response.statusCode == 401) {
        throw StateError(
          'Tu sesión ha expirado. Inicia sesión nuevamente.',
        );
      }

      if (response.statusCode != 200) {
        throw StateError(
          _extractMessage(
            response.body,
            'No fue posible cargar las vacunas.',
          ),
        );
      }

      final Map<String, dynamic> json =
          jsonDecode(response.body) as Map<String, dynamic>;

      final List<dynamic> data = json['data'] as List<dynamic>? ?? <dynamic>[];

      final List<Map<String, dynamic>> apiVaccines =
          data.whereType<Map<String, dynamic>>().toList();

      await _saveApiVaccinesLocally(
        apiVaccines,
      );
    } catch (error, stackTrace) {
      debugPrint('=== ERROR SINCRONIZANDO VACUNAS ===');
      debugPrint('Error: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    final List<Map<String, dynamic>> rows = await db.query(
      DatabaseHelper.vaccineCatalogTable,
      orderBy: 'name COLLATE NOCASE ASC',
    );

    return rows
        .map(
          (Map<String, dynamic> row) => Vaccine.fromMap(row),
        )
        .toList();
  }

  Future<List<Vaccine>> getActiveVaccines() async {
    final List<Vaccine> vaccines = await getAllVaccines();

    return vaccines
        .where(
          (Vaccine vaccine) => vaccine.isActive,
        )
        .toList();
  }

  Future<Vaccine?> getVaccineById(int id) async {
    final response = await _apiClient.get(
      '/vacunas/$id',
    );

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode == 401) {
      throw StateError(
        'Tu sesión ha expirado. Inicia sesión nuevamente.',
      );
    }

    if (response.statusCode != 200) {
      throw StateError(
        _extractMessage(
          response.body,
          'No fue posible consultar la vacuna.',
        ),
      );
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;

    final dynamic data = json['data'];

    if (data is! Map<String, dynamic>) {
      return null;
    }

    return Vaccine.fromApi(data);
  }

  Future<int> insertVaccine(Vaccine vaccine) async {
    final response = await _apiClient.post(
      '/vacunas',
      body: vaccine.toApi(),
    );

    if (response.statusCode == 401) {
      throw StateError(
        'Tu sesión ha expirado. Inicia sesión nuevamente.',
      );
    }

    if (response.statusCode == 403) {
      throw StateError(
        'No tienes permiso para registrar vacunas.',
      );
    }

    if (response.statusCode == 422) {
      throw StateError(
        _extractMessage(
          response.body,
          'Revisa los datos de la vacuna.',
        ),
      );
    }

    if (response.statusCode != 201) {
      throw StateError(
        _extractMessage(
          response.body,
          'No fue posible registrar la vacuna.',
        ),
      );
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;

    final dynamic data = json['data'];

    if (data is! Map<String, dynamic>) {
      throw StateError(
        'El servidor no devolvió la vacuna registrada.',
      );
    }

    final Vaccine created = Vaccine.fromApi(data);

    if (created.serverId == null) {
      throw StateError(
        'El servidor no devolvió el identificador de la vacuna.',
      );
    }

    await _saveApiVaccinesLocally([
      data,
    ]);

    final Database db = await _databaseHelper.database;

    final List<Map<String, dynamic>> localRows = await db.query(
      DatabaseHelper.vaccineCatalogTable,
      columns: ['id'],
      where: 'server_id = ?',
      whereArgs: [created.serverId],
      limit: 1,
    );

    if (localRows.isEmpty) {
      throw StateError(
        'No se pudo guardar localmente la vacuna.',
      );
    }

    return (localRows.first['id'] as num).toInt();
  }

  Future<int> _getVaccineServerId(int localId) async {
    final Database db = await _databaseHelper.database;

    final List<Map<String, dynamic>> rows = await db.query(
      DatabaseHelper.vaccineCatalogTable,
      columns: ['server_id'],
      where: 'id = ?',
      whereArgs: [localId],
      limit: 1,
    );

    if (rows.isEmpty || rows.first['server_id'] == null) {
      throw StateError(
        'La vacuna no está sincronizada con el servidor.',
      );
    }

    return (rows.first['server_id'] as num).toInt();
  }

  Future<int> updateVaccine(Vaccine vaccine) async {
    if (vaccine.id == null) {
      throw ArgumentError(
        'La vacuna no tiene identificador.',
      );
    }

    final int serverId = await _getVaccineServerId(
      vaccine.id!,
    );

    final response = await _apiClient.put(
      '/vacunas/$serverId',
      body: vaccine.toApi(),
    );

    if (response.statusCode == 401) {
      throw StateError(
        'Tu sesión ha expirado. Inicia sesión nuevamente.',
      );
    }

    if (response.statusCode == 403) {
      throw StateError(
        'No tienes permiso para modificar vacunas.',
      );
    }

    if (response.statusCode == 404) {
      throw StateError(
        'La vacuna ya no existe.',
      );
    }

    if (response.statusCode == 422) {
      throw StateError(
        _extractMessage(
          response.body,
          'Revisa los datos de la vacuna.',
        ),
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        _extractMessage(
          response.body,
          'No fue posible actualizar la vacuna.',
        ),
      );
    }

    final Database db = await _databaseHelper.database;

    final Map<String, dynamic> localData = vaccine.toMap()
      ..remove('id')
      ..remove('server_id');

    await db.update(
      DatabaseHelper.vaccineCatalogTable,
      localData,
      where: 'id = ?',
      whereArgs: [vaccine.id],
    );

    return 1;
  }

  Future<int> deactivateVaccine(int id) async {
    final int serverId = await _getVaccineServerId(id);

    final response = await _apiClient.delete(
      '/vacunas/$serverId',
    );

    if (response.statusCode == 401) {
      throw StateError(
        'Tu sesión ha expirado. Inicia sesión nuevamente.',
      );
    }

    if (response.statusCode == 403) {
      throw StateError(
        'No tienes permiso para desactivar vacunas.',
      );
    }

    if (response.statusCode == 404) {
      throw StateError(
        'La vacuna ya no existe.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        _extractMessage(
          response.body,
          'No fue posible desactivar la vacuna.',
        ),
      );
    }

    final Database db = await _databaseHelper.database;

    await db.update(
      DatabaseHelper.vaccineCatalogTable,
      {'status': 'Inactivo'},
      where: 'id = ?',
      whereArgs: [id],
    );

    return 1;
  }

  String _extractMessage(
    String responseBody,
    String fallback,
  ) {
    try {
      final dynamic decoded = jsonDecode(responseBody);

      if (decoded is Map<String, dynamic>) {
        final dynamic message = decoded['message'];

        if (message is String && message.trim().isNotEmpty) {
          return message;
        }

        final dynamic errors = decoded['errors'];

        if (errors is Map<String, dynamic>) {
          for (final dynamic value in errors.values) {
            if (value is List && value.isNotEmpty) {
              return value.first.toString();
            }

            if (value != null) {
              return value.toString();
            }
          }
        }
      }
    } catch (_) {
      // Se utiliza el mensaje predeterminado.
    }

    return fallback;
  }
}
