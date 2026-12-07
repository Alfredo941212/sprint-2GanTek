import 'dart:convert';

import '../../../../core/network/api_client.dart';
import '../models/production_analysis_model.dart';

class ProductionAnalysisRepository {
  final ApiClient _apiClient = ApiClient.instance;

  Future<ProductionAnalysisModel> getAnalysis({
    required String from,
    required String to,
  }) async {
    final response = await _apiClient.get(
      '/produccion/analisis?desde=$from&hasta=$to',
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;

      return ProductionAnalysisModel.fromJson(
        data,
      );
    }

    throw Exception(
      'No se pudo obtener el análisis de producción. '
      'Código: ${response.statusCode}',
    );
  }
}
