import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../data/models/production_analysis_model.dart';
import '../../data/repositories/production_analysis_repository.dart';
import '../../data/services/production_report_service.dart';

class ProductionAnalysisScreen extends StatefulWidget {
  const ProductionAnalysisScreen({
    super.key,
  });

  @override
  State<ProductionAnalysisScreen> createState() =>
      _ProductionAnalysisScreenState();
}

class _ProductionAnalysisScreenState extends State<ProductionAnalysisScreen> {
  final ProductionAnalysisRepository _repository =
      ProductionAnalysisRepository();

  final ProductionReportService _reportService = ProductionReportService();

  ProductionAnalysisModel? _analysis;

  bool _isLoading = true;
  bool _isDownloadingPdf = false;
  bool _isDownloadingExcel = false;

  String? _error;

  late DateTime _fromDate;
  late DateTime _toDate;

  @override
  void initState() {
    super.initState();

    _toDate = DateTime.now();

    _fromDate = _toDate.subtract(
      const Duration(days: 6),
    );

    _loadAnalysis();
  }

  Future<void> _loadAnalysis() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final analysis = await _repository.getAnalysis(
        from: _formatApiDate(_fromDate),
        to: _formatApiDate(_toDate),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _analysis = analysis;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _downloadPdf() async {
    try {
      setState(() {
        _isDownloadingPdf = true;
      });

      await _reportService.downloadPdf(
        from: _formatApiDate(_fromDate),
        to: _formatApiDate(_toDate),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isDownloadingPdf = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isDownloadingPdf = false;
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo generar el PDF: $e',
            ),
          ),
        );
    }
  }

  Future<void> _downloadExcel() async {
    try {
      setState(() {
        _isDownloadingExcel = true;
      });

      await _reportService.downloadExcel(
        from: _formatApiDate(_fromDate),
        to: _formatApiDate(_toDate),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isDownloadingExcel = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isDownloadingExcel = false;
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo generar el Excel: $e',
            ),
          ),
        );
    }
  }

  String _formatApiDate(DateTime date) {
    final year = date.year.toString();

    final month = date.month.toString().padLeft(2, '0');

    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String _formatVisibleDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');

    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  Future<void> _selectFromDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _fromDate,
      firstDate: DateTime(2020),
      lastDate: _toDate,
    );

    if (selected == null) {
      return;
    }

    setState(() {
      _fromDate = selected;
    });
  }

  Future<void> _selectToDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _toDate,
      firstDate: _fromDate,
      lastDate: DateTime.now(),
    );

    if (selected == null) {
      return;
    }

    setState(() {
      _toDate = selected;
    });
  }

  String _statusText(String status) {
    switch (status) {
      case 'normal':
        return 'Normal';

      case 'atencion':
        return 'Atención';

      case 'produccion_baja':
        return 'Producción baja';

      case 'sin_datos':
        return 'Sin datos';

      default:
        return status;
    }
  }

  Color _statusColor(
    BuildContext context,
    String status,
  ) {
    switch (status) {
      case 'normal':
        return Colors.green.shade700;

      case 'atencion':
        return Colors.orange.shade700;

      case 'produccion_baja':
        return Colors.red.shade700;

      default:
        return Theme.of(context).colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Análisis de producción',
        ),
        actions: [
          IconButton(
            onPressed: _loadAnalysis,
            icon: const Icon(
              Icons.refresh,
            ),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
              ),
              const SizedBox(
                height: 12,
              ),
              Text(
                _error!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(
                height: 16,
              ),
              FilledButton(
                onPressed: _loadAnalysis,
                child: const Text(
                  'Reintentar',
                ),
              ),
            ],
          ),
        ),
      );
    }

    final analysis = _analysis;

    if (analysis == null) {
      return const Center(
        child: Text(
          'No se pudo cargar el análisis.',
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAnalysis,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildFilters(),
          const SizedBox(
            height: 16,
          ),
          _buildSummaryCards(analysis),
          const SizedBox(
            height: 16,
          ),
          _buildStatusCard(analysis),
          const SizedBox(
            height: 16,
          ),
          _buildProductionChart(analysis),
          const SizedBox(
            height: 16,
          ),
          _buildDailyProduction(analysis),
          const SizedBox(
            height: 16,
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isDownloadingPdf ? null : _downloadPdf,
              icon: _isDownloadingPdf
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.picture_as_pdf_outlined,
                    ),
              label: Text(
                _isDownloadingPdf ? 'Generando PDF...' : 'Descargar PDF',
              ),
            ),
          ),
          const SizedBox(
            height: 12,
          ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isDownloadingExcel ? null : _downloadExcel,
              icon: _isDownloadingExcel
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.table_view_outlined,
                    ),
              label: Text(
                _isDownloadingExcel ? 'Generando Excel...' : 'Descargar Excel',
              ),
            ),
          ),
          const SizedBox(
            height: 24,
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Periodo de análisis',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(
              height: 12,
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectFromDate,
                    icon: const Icon(
                      Icons.calendar_today_outlined,
                    ),
                    label: Text(
                      _formatVisibleDate(
                        _fromDate,
                      ),
                    ),
                  ),
                ),
                const SizedBox(
                  width: 10,
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectToDate,
                    icon: const Icon(
                      Icons.calendar_today_outlined,
                    ),
                    label: Text(
                      _formatVisibleDate(
                        _toDate,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 12,
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _loadAnalysis,
                icon: const Icon(
                  Icons.search,
                ),
                label: const Text(
                  'Consultar',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards(
    ProductionAnalysisModel analysis,
  ) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _metricCard(
                title: 'Producción total',
                value: '${analysis.productionTotal.toStringAsFixed(2)} L',
                icon: Icons.water_drop_outlined,
              ),
            ),
            const SizedBox(
              width: 12,
            ),
            Expanded(
              child: _metricCard(
                title: 'Promedio diario',
                value: '${analysis.dailyAverage.toStringAsFixed(2)} L',
                icon: Icons.bar_chart_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(
          height: 12,
        ),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                title: 'Meta diaria',
                value: '${analysis.dailyTarget.toStringAsFixed(2)} L',
                icon: Icons.flag_outlined,
              ),
            ),
            const SizedBox(
              width: 12,
            ),
            Expanded(
              child: _metricCard(
                title: 'Cumplimiento',
                value: analysis.compliance == null
                    ? 'No disponible'
                    : '${analysis.compliance!.toStringAsFixed(2)} %',
                icon: Icons.percent,
              ),
            ),
          ],
        ),
        const SizedBox(
          height: 12,
        ),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                title: 'Precio actual',
                value: '\$${analysis.currentPrice.toStringAsFixed(2)}',
                icon: Icons.attach_money,
              ),
            ),
            const SizedBox(
              width: 12,
            ),
            Expanded(
              child: _metricCard(
                title: 'Ingreso estimado',
                value: '\$${analysis.estimatedIncome.toStringAsFixed(2)}',
                icon: Icons.trending_up,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 26,
            ),
            const SizedBox(
              height: 10,
            ),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(
              height: 4,
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(
    ProductionAnalysisModel analysis,
  ) {
    final color = _statusColor(
      context,
      analysis.status,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estado de producción',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(
              height: 12,
            ),
            Row(
              children: [
                Icon(
                  Icons.insights_outlined,
                  color: color,
                ),
                const SizedBox(
                  width: 8,
                ),
                Text(
                  _statusText(
                    analysis.status,
                  ),
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 14,
            ),
            _statusRow(
              'Diferencia',
              analysis.litersDifference == null
                  ? 'No disponible'
                  : '${analysis.litersDifference!.toStringAsFixed(2)} L',
            ),
            const Divider(),
            _statusRow(
              'Impacto estimado',
              analysis.estimatedImpact == null
                  ? 'No disponible'
                  : '\$${analysis.estimatedImpact!.toStringAsFixed(2)}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusRow(
    String label,
    String value,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildProductionChart(
    ProductionAnalysisModel analysis,
  ) {
    if (analysis.dailyProduction.isEmpty) {
      return const SizedBox.shrink();
    }

    final maxLiters = analysis.dailyProduction
        .map(
          (day) => day.liters,
        )
        .fold<double>(
          analysis.dailyTarget,
          (
            previous,
            current,
          ) =>
              current > previous ? current : previous,
        );

    final chartMaxY = maxLiters * 1.25;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Producción diaria',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(
              height: 4,
            ),
            Text(
              'Meta: ${analysis.dailyTarget.toStringAsFixed(2)} L/día',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(
              height: 20,
            ),
            SizedBox(
              height: 240,
              child: BarChart(
                BarChartData(
                  maxY: chartMaxY,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(
                    show: false,
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false,
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false,
                      ),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (
                          value,
                          meta,
                        ) {
                          final index = value.toInt();

                          if (index < 0 ||
                              index >= analysis.dailyProduction.length) {
                            return const SizedBox.shrink();
                          }

                          final date = DateTime.tryParse(
                            analysis.dailyProduction[index].date,
                          );

                          if (date == null) {
                            return const SizedBox.shrink();
                          }

                          return Padding(
                            padding: const EdgeInsets.only(
                              top: 8,
                            ),
                            child: Text(
                              '${date.day}/${date.month}',
                              style: const TextStyle(
                                fontSize: 11,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (int i = 0; i < analysis.dailyProduction.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: analysis.dailyProduction[i].liters,
                            width: 22,
                            borderRadius: BorderRadius.circular(
                              4,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyProduction(
    ProductionAnalysisModel analysis,
  ) {
    if (analysis.dailyProduction.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text(
              'No existen registros de producción '
              'para el periodo seleccionado.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Producción diaria',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(
              height: 12,
            ),
            ...analysis.dailyProduction.map(
              (day) {
                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        day.date,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(
                        height: 4,
                      ),
                      Text(
                        'Producción: '
                        '${day.liters.toStringAsFixed(2)} L',
                      ),
                      Text(
                        'Meta: '
                        '${day.target.toStringAsFixed(2)} L',
                      ),
                      Text(
                        'Cumplimiento: '
                        '${day.compliance.toStringAsFixed(2)} %',
                      ),
                      Text(
                        'Precio/L: '
                        '\$${day.pricePerLiter.toStringAsFixed(2)}',
                      ),
                      Text(
                        'Ingreso: '
                        '\$${day.estimatedIncome.toStringAsFixed(2)}',
                      ),
                      const Divider(),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
