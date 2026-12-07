import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'dart:io';

import '../../../../core/network/api_client.dart';

class ProductionReportService {
  final ApiClient _apiClient = ApiClient.instance;

  Future<void> downloadPdf({
    required String from,
    required String to,
  }) async {
    final response = await _apiClient.get(
      '/reportes/produccion/pdf'
      '?periodo=personalizado'
      '&desde=$from'
      '&hasta=$to',
    );

    if (response.statusCode == 401) {
      throw Exception(
        'La sesión ha expirado. Inicia sesión nuevamente.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'No fue posible generar el PDF. '
        'Código: ${response.statusCode}',
      );
    }

    await Printing.sharePdf(
      bytes: response.bodyBytes,
      filename: 'reporte-produccion-$from-$to.pdf',
    );
  }

  Future<void> downloadExcel({
    required String from,
    required String to,
  }) async {
    final response = await _apiClient.get(
      '/reportes/produccion/excel'
      '?periodo=personalizado'
      '&desde=$from'
      '&hasta=$to',
    );

    if (response.statusCode == 401) {
      throw Exception(
        'La sesión ha expirado. Inicia sesión nuevamente.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'No fue posible generar el Excel. '
        'Código: ${response.statusCode}',
      );
    }

    final directory = await getTemporaryDirectory();

    final file = File(
      '${directory.path}/'
      'reporte-produccion-$from-$to.xlsx',
    );

    await file.writeAsBytes(
      response.bodyBytes,
      flush: true,
    );

    await Share.shareXFiles(
      [
        XFile(
          file.path,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      ],
      text: 'Reporte de producción GanTek',
    );
  }
}
