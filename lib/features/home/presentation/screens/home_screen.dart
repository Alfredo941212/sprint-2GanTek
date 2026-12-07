import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/summary_card.dart';
import '../../../subscription/presentation/screens/subscription_screen.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../cattle/presentation/screens/cattle_list_screen.dart';
import '../../../cattle/presentation/screens/register_cattle_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../vaccines/presentation/screens/register_vaccine_screen.dart';
import '../../../milk_production/presentation/screens/milking_groups_screen.dart';
import '../../data/models/dashboard_summary.dart';
import '../../data/repositories/dashboard_repository.dart';
import '../../../milk_production/presentation/screens/production_analysis_screen.dart';
import '../../../lots/presentation/screens/lot_list_screen.dart';

import '../../../milk_production/presentation/screens/milking_list_screen.dart';
import '../../../milk_production/presentation/screens/register_milking_screen.dart';

import '../../../milk_production/presentation/screens/monthly_production_screen.dart';
import '../../../milk_production/presentation/screens/production_alerts_screen.dart';
import '../../../vaccines/presentation/screens/health_screen.dart';
import '../../../vaccines/presentation/screens/vaccine_alerts_screen.dart';

import '../../../ia/presentation/screens/ai_chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final DashboardRepository _dashboardRepository = DashboardRepository();

  DashboardSummary _summary = DashboardSummary.empty();

  bool _isLoading = true;

  String? _errorMessage;

  // null significa que el servidor aun no confirmó el plan.
  bool? _hasPremiumAccess;
  bool _isPlanLoading = false;
  String? _planError;

  @override
  void initState() {
    super.initState();

    _loadDashboard();
    _loadSubscriptionStatus();
  }

  Future<void> _loadSubscriptionStatus() async {
    if (!mounted) return;
    setState(() {
      _isPlanLoading = true;
      _planError = null;
    });

    try {
      final response = await ApiClient.instance.get('/subscription');
      if (!mounted) return;

      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic> || data['has_access'] is! bool) {
        throw const FormatException('Respuesta de suscripción inválida');
      }

      setState(() {
        _hasPremiumAccess = data['has_access'] as bool;
        _isPlanLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        // Nunca presentar Free si no pudimos verificar el plan.
        _hasPremiumAccess = null;
        _isPlanLoading = false;
        _planError = 'No se pudo consultar el plan';
      });
      debugPrint('Error consultando suscripción: $error');
    }
  }

  // =========================================================
  // ABRIR FORMULARIO
  // =========================================================

  Future<void> _openForm(
    Widget screen,
    String successMessage,
  ) async {
    final bool? saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => screen,
      ),
    );

    if (saved != true || !mounted) {
      return;
    }

    await _loadDashboard();

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            successMessage,
          ),
        ),
      );
  }

  // =========================================================
  // CARGAR DASHBOARD
  // =========================================================

  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _isLoading = true;

        _errorMessage = null;
      });
    }

    try {
      final DashboardSummary result = await _dashboardRepository.getSummary();

      if (!mounted) {
        return;
      }

      setState(() {
        _summary = result;

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error.toString();

        _isLoading = false;
      });

      debugPrint(
        'Error cargando dashboard: $error',
      );
    }
  }

  // =========================================================
  // ABRIR PANTALLA
  // =========================================================

  void _open(
    BuildContext context,
    Widget screen,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => screen,
      ),
    ).then(
      (_) {
        _loadDashboard();
      },
    );
  }

  // =========================================================
  // CERRAR SESIÓN
  // =========================================================

  Future<void> _logout() async {
    await SessionManager.instance.clearSession();

    if (!mounted) {
      return;
    }

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  // =========================================================
  // NOMBRE DEL USUARIO
  // =========================================================

  String get _firstName {
    final String? fullName = SessionManager.instance.currentUser?.fullName;

    if (fullName == null || fullName.trim().isEmpty) {
      return 'Usuario';
    }

    return fullName.trim().split(' ').first;
  }

  // =========================================================
  // FORMATEAR LITROS
  // =========================================================

  String _formatLiters(
    double value,
  ) {
    if (value == value.roundToDouble()) {
      return '${value.toStringAsFixed(0)} L';
    }

    return '${value.toStringAsFixed(1)} L';
  }

  // =========================================================
  // TEXTO DE LOTES
  // =========================================================

  String _lotsSubtitle(
    List<String> lots,
  ) {
    if (lots.isEmpty) {
      return 'Sin lotes asignados';
    }

    if (lots.length == 1) {
      return lots.first;
    }

    return '${lots.length} lotes';
  }

  // =========================================================
  // MENÚ DEL USUARIO
  // =========================================================

  Future<void> _showUserMenu() async {
    final String? selected = await showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(
        1000,
        75,
        12,
        0,
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                SessionManager.instance.currentUser?.fullName ??
                    'Usuario GanTek',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                SessionManager.instance.currentUser?.email ?? 'Sin correo',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'profile',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.person_outline,
            ),
            title: Text(
              'Mi perfil',
            ),
          ),
        ),
        const PopupMenuItem<String>(
          value: 'logout',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.logout,
              color: AppColors.danger,
            ),
            title: Text(
              'Cerrar sesión',
              style: TextStyle(
                color: AppColors.danger,
              ),
            ),
          ),
        ),
      ],
    );

    if (!mounted) {
      return;
    }
    if (selected == 'ai_chat') {
      _open(
        context,
        const AiChatScreen(),
      );

      return;
    }
    if (selected == 'profile') {
      _open(
        context,
        const ProfileScreen(),
      );
    }

    if (selected == 'logout') {
      await _logout();
    }
  }

  // =========================================================
  // DETALLE GANADO REGISTRADO
  // =========================================================

  Future<void> _showRegisteredCattleDetail() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              4,
              20,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    FaIcon(
                      FontAwesomeIcons.cow,
                    ),
                    SizedBox(
                      width: 10,
                    ),
                    Text(
                      'Ganado registrado',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 20,
                ),
                _DetailRow(
                  label: 'Total de animales',
                  value: '${_summary.registeredCattle}',
                ),
                const Divider(
                  height: 28,
                ),
                const Text(
                  'Distribución por lote',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(
                  height: 10,
                ),
                if (_summary.registeredCattleLots.isEmpty)
                  const Text(
                    'Todavía no hay lotes asignados.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  ..._summary.registeredCattleLots.map(
                    (String lot) {
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: 6,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.grid_view_outlined,
                              size: 18,
                            ),
                            const SizedBox(
                              width: 8,
                            ),
                            Expanded(
                              child: Text(
                                lot,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                const SizedBox(
                  height: 20,
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(
                        sheetContext,
                      );

                      _open(
                        context,
                        const CattleListScreen(),
                      );
                    },
                    icon: const Icon(
                      Icons.list_alt,
                    ),
                    label: const Text(
                      'Ver ganado',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // DETALLE VACAS PRODUCIENDO
  // =========================================================

  Future<void> _showProductiveCattleDetail() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              4,
              20,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.water_drop_outlined,
                    ),
                    SizedBox(
                      width: 10,
                    ),
                    Text(
                      'Vacas produciendo',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 20,
                ),
                _DetailRow(
                  label: 'Vacas en producción',
                  value: '${_summary.productiveCattle}',
                ),
                const Divider(
                  height: 28,
                ),
                const Text(
                  'Lotes con vacas en producción',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(
                  height: 10,
                ),
                if (_summary.productiveCattleLots.isEmpty)
                  const Text(
                    'Todavía no hay información de lotes.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  ..._summary.productiveCattleLots.map(
                    (String lot) {
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: 6,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.grid_view_outlined,
                              size: 18,
                            ),
                            const SizedBox(
                              width: 8,
                            ),
                            Expanded(
                              child: Text(
                                lot,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // DETALLE PRODUCCIÓN DE HOY
  // =========================================================

  Future<void> _showTodayProductionDetail() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              4,
              20,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.water_drop_outlined,
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: Text(
                        'Producción - ${_summary.todayLabel}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 20,
                ),
                _DetailRow(
                  label: 'Producción total',
                  value: _formatLiters(
                    _summary.todayMilkProduction,
                  ),
                ),
                const SizedBox(
                  height: 8,
                ),
                _DetailRow(
                  label: 'Vacas en producción',
                  value: '${_summary.productiveCattle}',
                ),
                const SizedBox(
                  height: 8,
                ),
                _DetailRow(
                  label: 'Promedio por vaca',
                  value: _formatLiters(
                    _summary.averagePerCow,
                  ),
                ),
                const Divider(
                  height: 28,
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(
                        sheetContext,
                      );

                      _open(
                        context,
                        const MilkingListScreen(),
                      );
                    },
                    icon: const Icon(
                      Icons.water_drop_outlined,
                    ),
                    label: const Text(
                      'Ver producción',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // DETALLE PRODUCCIÓN DEL MES
  // =========================================================

  // =========================================================
  // ABRIR REGISTRO DE ORDEÑA
  // =========================================================

  Future<void> _openRegisterMilking() async {
    final bool? saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const RegisterMilkingScreen(),
      ),
    );

    if (saved == true && mounted) {
      await _loadDashboard();
    }
  }

  // Consultar el estado de nuevo al regresar de Mercado Pago.
  Future<void> _openSubscription() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const SubscriptionScreen()),
    );
    if (!mounted) return;
    await _loadSubscriptionStatus();
  }

  Widget _buildPlanCard() {
    final bool premium = _hasPremiumAccess == true;
    final bool verifiedFree = _hasPremiumAccess == false;
    final String title = premium
        ? 'Plan Premium'
        : verifiedFree
            ? 'Plan Free'
            : _isPlanLoading
                ? 'Consultando plan...'
                : 'Plan sin verificar';
    final String subtitle = premium
        ? 'Ganado, lotes y fincas sin límite'
        : verifiedFree
            ? '10 animales · 2 lotes · 1 finca'
            : (_planError ?? 'Consulta el estado de tu suscripción');

    return Material(
      color: const Color(0xFFE8F7EC),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _openSubscription,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFCDEBD6)),
          ),
          child: Row(
            children: [
              const Icon(Icons.workspace_premium,
                  color: Color(0xFF148044), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF103F2B),
                        )),
                    const SizedBox(height: 5),
                    Text(subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF446353),
                        )),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF103F2B)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF06452F),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.workspace_premium, color: Color(0xFFFFD66B), size: 27),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Actualiza a Plan Premium',
                  style: TextStyle(
                    fontSize: 19,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Registra ganado, lotes y fincas sin límites.',
            style: TextStyle(color: Colors.white, fontSize: 14),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _openSubscription,
              icon: const Icon(Icons.chevron_right, size: 19),
              label: const Text('Ver Premium'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFD66B),
                foregroundColor: const Color(0xFF06452F),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GANTEK'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
            child: OutlinedButton.icon(
              onPressed: _openSubscription,
              icon: const Icon(Icons.workspace_premium, size: 16),
              label: Text(
                _hasPremiumAccess == true
                    ? 'Premium'
                    : _hasPremiumAccess == false
                        ? 'Free'
                        : 'Plan',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFFD66B),
                side: const BorderSide(color: Color(0xFFFFD66B)),
                padding: const EdgeInsets.symmetric(horizontal: 7),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Notificaciones',
            onPressed: () {},
            icon: const Icon(
              Icons.notifications_none,
            ),
          ),
          IconButton(
            tooltip: 'Cuenta',
            onPressed: _showUserMenu,
            icon: const Icon(
              Icons.account_circle_outlined,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait<void>([
            _loadDashboard(),
            _loadSubscriptionStatus(),
          ]);
        },
        child: _buildBody(),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton(
        heroTag: 'asistente_gantek',
        tooltip: 'Asistente GanTek',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AiChatScreen(),
            ),
          );
        },
        backgroundColor: const Color(0xFF0F5C38),
        foregroundColor: Colors.white,
        child: const Icon(
          Icons.smart_toy_outlined,
          size: 28,
        ),
      ),
    );
  }

  // =========================================================
  // CUERPO
  // =========================================================

  Widget _buildBody() {
    if (_isLoading) {
      return ListView(
        children: const [
          SizedBox(
            height: 250,
          ),
          Center(
            child: CircularProgressIndicator(),
          ),
        ],
      );
    }

    if (_errorMessage != null) {
      return ListView(
        padding: const EdgeInsets.all(
          24,
        ),
        children: [
          const SizedBox(
            height: 130,
          ),
          const Icon(
            Icons.error_outline,
            size: 64,
          ),
          const SizedBox(
            height: 16,
          ),
          const Text(
            'No fue posible cargar el resumen.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
          ),
          const SizedBox(
            height: 20,
          ),
          ElevatedButton.icon(
            onPressed: _loadDashboard,
            icon: const Icon(
              Icons.refresh,
            ),
            label: const Text(
              'Intentar nuevamente',
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(
        16,
      ),
      children: [
        // =====================================================
        // SALUDO
        // =====================================================

        Text(
          '¡Hola, $_firstName!',
          style: Theme.of(context).textTheme.headlineMedium,
        ),

        const SizedBox(
          height: 4,
        ),

        Text(
          'Resumen de producción',
          style: Theme.of(context).textTheme.bodyLarge,
        ),

        const SizedBox(
          height: 18,
        ),

        _buildPlanCard(),

        const SizedBox(height: 18),

        // =====================================================
        // TARJETAS
        // =====================================================

        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.30,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            SummaryCard(
              title: 'Ganado registrado',
              value: '${_summary.registeredCattle}',
              subtitle: _lotsSubtitle(
                _summary.registeredCattleLots,
              ),
              icon: const FaIcon(
                FontAwesomeIcons.cow,
              ),
              onTap: _showRegisteredCattleDetail,
            ),
            SummaryCard(
              title: 'Vacas produciendo',
              value: '${_summary.productiveCattle}',
              subtitle: _lotsSubtitle(
                _summary.productiveCattleLots,
              ),
              icon: const Icon(
                Icons.water_drop_outlined,
              ),
              iconColor: AppColors.info,
              onTap: _showProductiveCattleDetail,
            ),
            SummaryCard(
              title: 'Producción hoy',
              value: _formatLiters(
                _summary.todayMilkProduction,
              ),
              subtitle: _summary.todayLabel,
              icon: const Icon(
                Icons.water_drop,
              ),
              iconColor: AppColors.success,
              onTap: _showTodayProductionDetail,
            ),
            SummaryCard(
              title: 'Producción del mes',
              value: _formatLiters(
                _summary.monthlyMilkProduction,
              ),
              subtitle: _summary.monthLabel,
              icon: const Icon(
                Icons.bar_chart_outlined,
              ),
              iconColor: AppColors.gold,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MonthlyProductionScreen(),
                  ),
                );
              },
            ),
            SummaryCard(
              title: 'Alertas de producción',
              value: '${_summary.lowProductionAlerts}',
              subtitle: 'Baja producción y tendencia',
              icon: const Icon(
                Icons.warning_amber_rounded,
              ),
              iconColor: AppColors.warning,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProductionAlertsScreen(),
                  ),
                );
              },
            ),
            SummaryCard(
              title: 'Alertas de vacunación',
              value: '${_summary.upcomingVaccines + _summary.overdueVaccines}',
              subtitle: '${_summary.upcomingVaccines} próximas · '
                  '${_summary.overdueVaccines} vencidas',
              icon: const Icon(
                Icons.vaccines_outlined,
              ),
              iconColor: AppColors.warning,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const VaccineAlertsScreen(),
                  ),
                ).then((_) {
                  _loadDashboard();
                });
              },
            ),
          ],
        ),

        const SizedBox(
          height: 24,
        ),

        // =====================================================
        // ACCIONES RÁPIDAS
        // =====================================================

        Text(
          'Acciones rápidas',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(
          height: 12,
        ),

        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: const FaIcon(
                  FontAwesomeIcons.cow,
                ),
                label: 'Nuevo\nganado',
                onTap: () {
                  _openForm(
                    const RegisterCattleScreen(),
                    'Ganado registrado correctamente.',
                  );
                },
              ),
            ),
            const SizedBox(
              width: 10,
            ),
            Expanded(
              child: _QuickAction(
                icon: const Icon(
                  Icons.water_drop_outlined,
                ),
                label: 'Registrar\nordeña',
                onTap: _openRegisterMilking,
              ),
            ),
            const SizedBox(
              width: 10,
            ),
            Expanded(
              child: _QuickAction(
                icon: const Icon(
                  Icons.vaccines_outlined,
                ),
                label: 'Nueva\nvacuna',
                onTap: () {
                  _openForm(
                    const RegisterVaccineScreen(),
                    'Vacunación registrada correctamente.',
                  );
                },
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 26,
        ),

        if (_hasPremiumAccess == false) _buildPremiumBanner(),

        const SizedBox(height: 26),

        // =====================================================
        // ADMINISTRACIÓN
        // =====================================================

        Text(
          'Administración',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(
          height: 12,
        ),

        _ModuleTile(
          icon: const FaIcon(
            FontAwesomeIcons.cow,
          ),
          title: 'Ganado',
          subtitle: 'Consultar, actualizar y administrar animales',
          onTap: () {
            _open(
              context,
              const CattleListScreen(),
            );
          },
        ),

        const SizedBox(
          height: 10,
        ),

        _ModuleTile(
          icon: const Icon(
            Icons.grid_view_outlined,
          ),
          title: 'Lotes',
          subtitle: 'Organizar el ganado por lote',
          onTap: () {
            _open(
              context,
              const LotListScreen(),
            );
          },
        ),

        const SizedBox(
          height: 10,
        ),

        _ModuleTile(
          icon: const Icon(
            Icons.water_drop_outlined,
          ),
          title: 'Producción de leche',
          subtitle: 'Gestiona grupos y jornadas de ordeña',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const MilkingGroupsScreen(),
              ),
            );
          },
        ),
        _ModuleTile(
          icon: const Icon(
            Icons.analytics_outlined,
          ),
          title: 'Análisis de producción',
          subtitle: 'Consulta metas, ingresos y rendimiento',
          onTap: () {
            _open(
              context,
              const ProductionAnalysisScreen(),
            );
          },
        ),

        const SizedBox(
          height: 10,
        ),
        const SizedBox(
          height: 10,
        ),

        _ModuleTile(
          icon: const Icon(
            Icons.health_and_safety_outlined,
          ),
          title: 'Sanidad',
          subtitle: 'Vacunaciones y veterinarios',
          onTap: () {
            _open(
              context,
              const HealthScreen(),
            );
          },
        ),
/**Agenda */
        const SizedBox(
          height: 10,
        ),

        /*   _ModuleTile(
          icon: const Icon(
            Icons.event_note_outlined,
          ),
          title: 'Agenda',
          subtitle: 'Consultar y administrar tareas',
          onTap: () {
            _open(
              context,
              const AgendaScreen(),
            );
          },
        ),

/***Analisis IA */
        const SizedBox(
          height: 10,
        ),

        _ModuleTile(
          icon: const Icon(
            Icons.psychology_alt_outlined,
          ),
          title: 'Análisis IA',
          subtitle: 'Predicción y análisis de producción',
          onTap: () {
            _open(
              context,
              const IaAnalysisScreen(),
            );
          },
        ),

        const SizedBox(
          height: 10,
        ),

        const SizedBox(
          height: 10,
        ),

        _ModuleTile(
          icon: const Icon(
            Icons.bar_chart,
          ),
          title: 'Reportes',
          subtitle: 'Consultar indicadores y producción',
          onTap: () {
            _open(
              context,
              const ReportsScreen(),
            );
          },
        ),

        const SizedBox(
          height: 24,
        ),*/
      ],
    );
  }
}

// ===========================================================
// ACCIÓN RÁPIDA
// ===========================================================

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Widget icon;

  final String label;

  final VoidCallback onTap;

  @override
  Widget build(
    BuildContext context,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(
        12,
      ),
      child: Container(
        height: 105,
        padding: const EdgeInsets.all(
          8,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(
            12,
          ),
          border: Border.all(
            color: AppColors.border,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconTheme(
              data: const IconThemeData(
                color: AppColors.primary,
                size: 30,
              ),
              child: icon,
            ),
            const SizedBox(
              height: 8,
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================
// MÓDULO
// ===========================================================

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Widget icon;

  final String title;

  final String subtitle;

  final VoidCallback onTap;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(
              10,
            ),
          ),
          child: Center(
            child: IconTheme(
              data: const IconThemeData(
                color: AppColors.primary,
                size: 24,
              ),
              child: icon,
            ),
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
        ),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: onTap,
      ),
    );
  }
}

// ===========================================================
// FILA DE DETALLE
// ===========================================================

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;

  final String value;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
            ),
          ),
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
}
