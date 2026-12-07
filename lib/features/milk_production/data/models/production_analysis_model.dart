class ProductionAnalysisModel {
  final double productionTotal;
  final double dailyAverage;
  final double dailyTarget;
  final double? compliance;
  final String status;
  final double currentPrice;
  final double estimatedIncome;
  final double? litersDifference;
  final double? estimatedImpact;
  final List<DailyProductionModel> dailyProduction;

  ProductionAnalysisModel({
    required this.productionTotal,
    required this.dailyAverage,
    required this.dailyTarget,
    required this.compliance,
    required this.status,
    required this.currentPrice,
    required this.estimatedIncome,
    required this.litersDifference,
    required this.estimatedImpact,
    required this.dailyProduction,
  });

  factory ProductionAnalysisModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return ProductionAnalysisModel(
      productionTotal: _toDouble(
        json['produccion_total'],
      ),
      dailyAverage: _toDouble(
        json['promedio_diario'],
      ),
      dailyTarget: _toDouble(
        json['meta_diaria'],
      ),
      compliance:
          json['cumplimiento'] == null ? null : _toDouble(json['cumplimiento']),
      status: json['estado']?.toString() ?? 'sin_datos',
      currentPrice: _toDouble(
        json['precio_litro'],
      ),
      estimatedIncome: _toDouble(
        json['ingreso_estimado'],
      ),
      litersDifference: json['diferencia_litros'] == null
          ? null
          : _toDouble(json['diferencia_litros']),
      estimatedImpact: json['impacto_estimado'] == null
          ? null
          : _toDouble(json['impacto_estimado']),
      dailyProduction: (json['produccion_diaria'] as List<dynamic>? ?? [])
          .map(
            (item) => DailyProductionModel.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }

  static double _toDouble(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value.toString(),
        ) ??
        0;
  }
}

class DailyProductionModel {
  final String date;
  final double liters;
  final double target;
  final double compliance;
  final double pricePerLiter;
  final double estimatedIncome;

  DailyProductionModel({
    required this.date,
    required this.liters,
    required this.target,
    required this.compliance,
    required this.pricePerLiter,
    required this.estimatedIncome,
  });

  factory DailyProductionModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return DailyProductionModel(
      date: json['fecha']?.toString() ?? '',
      liters: ProductionAnalysisModel._toDouble(
        json['litros'],
      ),
      target: ProductionAnalysisModel._toDouble(
        json['meta'],
      ),
      compliance: ProductionAnalysisModel._toDouble(
        json['cumplimiento'],
      ),
      pricePerLiter: ProductionAnalysisModel._toDouble(
        json['precio_litro'],
      ),
      estimatedIncome: ProductionAnalysisModel._toDouble(
        json['ingreso_estimado'],
      ),
    );
  }
}
