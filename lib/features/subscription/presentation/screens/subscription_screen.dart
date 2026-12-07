import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/session/session_manager.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// Suscripciones GanTek: reutiliza la API y la sesión del proyecto.
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with WidgetsBindingObserver {
  static const Color darkGreen = Color(0xFF063F2B);
  static const Color green = Color(0xFF13754A);
  static const Color gold = Color(0xFFD5A329);
  static const Color background = Color(0xFFF8F7F3);

  final ApiClient _api = ApiClient.instance;

  Map<String, dynamic>? _subscription;
  bool _loading = true;
  bool _processing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSubscription();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al regresar de Mercado Pago, vuelve a consultar el backend.
    if (state == AppLifecycleState.resumed && !_processing) {
      _loadSubscription();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _requireSession() async {
    final token = await SessionManager.instance.getStoredApiToken();
    if (token == null || token.trim().isEmpty) {
      throw const _SubscriptionException(
        'No hay una sesión activa. Inicia sesión nuevamente.',
      );
    }
  }

  Map<String, dynamic> _parseResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw _SubscriptionException(
        'Laravel devolvió una respuesta no válida (HTTP ${response.statusCode}).',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const _SubscriptionException(
          'La respuesta de Laravel no es un objeto JSON.');
    }
    if (response.statusCode == 401) {
      throw const _SubscriptionException(
          'Tu sesión expiró. Inicia sesión nuevamente.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded['message'];
      throw _SubscriptionException(
        message is String && message.isNotEmpty
            ? message
            : 'La solicitud falló (HTTP ${response.statusCode}).',
      );
    }
    return decoded;
  }

  Future<void> _loadSubscription() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _subscription = null;
    });

    try {
      await _requireSession();
      final response = await _api.get('/subscription');
      final data = _parseResponse(response);
      if (!mounted) return;
      setState(() => _subscription = data);
    } on TimeoutException {
      if (mounted) {
        setState(() => _error = 'Se agotó el tiempo de conexión con Laravel.');
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startSubscription() async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      await _requireSession();
      final response = await _api.post('/subscription/start');
      final data = _parseResponse(response);
      final url = data['checkout_url'];
      if (url is! String || url.isEmpty) {
        throw const _SubscriptionException(
            'Laravel no devolvió un enlace de pago.');
      }

      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.scheme != 'https' ||
          !{'www.mercadopago.com.mx', 'www.mercadopago.com'}
              .contains(uri.host)) {
        throw const _SubscriptionException(
            'El enlace de Mercado Pago no es válido.');
      }

      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const _SubscriptionException(
            'No fue posible abrir Mercado Pago.');
      }

      if (mounted) {
        _showMessage(
            'Al volver a GanTek, actualiza el estado de tu suscripción.');
      }
    } on TimeoutException {
      _showMessage(
          'La solicitud tardó demasiado. Revisa el estado antes de reintentar.');
    } catch (error) {
      _showMessage(_message(error));
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  String _message(Object error) => error is _SubscriptionException
      ? error.message
      : 'No se pudo conectar con el servidor. Comprueba la red y la URL de la API.';

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String get _status => (_subscription?['status'] ?? 'available').toString();
  bool get _isPremium => _subscription?['has_access'] == true;
  bool get _enabled => _subscription?['enabled'] == true;
  bool get _canStart =>
      !_loading &&
      !_processing &&
      _error == null &&
      _enabled &&
      !_isPremium &&
      _status == 'available';

  String get _price {
    final raw = _subscription?['price'];
    final number = raw is num ? raw.toDouble() : double.tryParse('$raw');
    return number == null
        ? 'Precio no disponible'
        : '\$${number.toStringAsFixed(2)} MXN / mes';
  }

  String get _statusDescription {
    if (_isPremium && _status == 'cancelled') {
      return 'Suscripción cancelada. Conservas el acceso hasta el fin del periodo pagado.';
    }
    if (_isPremium) return 'Tu suscripción Premium está vigente.';
    switch (_status) {
      case 'pending':
        return 'Hay una suscripción pendiente. Consulta su estado antes de intentar otro pago.';
      case 'paused':
        return 'Tu suscripción está pausada. Consulta su estado en la web.';
      case 'failed':
        return 'Se detectó un problema de cobro. Consulta la suscripción desde la web.';
      case 'expired':
        return 'Tu último periodo pagado ha vencido. Consulta la suscripción desde la web.';
      default:
        return 'Utiliza las funciones básicas de GanTek para administrar tu producción ganadera.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: darkGreen,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('Mi suscripción',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Actualizar suscripción',
            onPressed: _loading || _processing ? null : _loadSubscription,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadSubscription,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFECEC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(_error!,
                    style: const TextStyle(color: Color(0xFF8B2222))),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE4E8E3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.verified_outlined, color: green, size: 28),
                    SizedBox(width: 10),
                    Text('Plan actual',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 20),
                  Text(
                    _loading || _subscription == null
                        ? 'Consultando cuenta'
                        : _isPremium
                            ? 'Cuenta Premium'
                            : 'Cuenta Free',
                    style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: darkGreen),
                  ),
                  const SizedBox(height: 8),
                  Text(_subscription == null
                      ? 'Conecta con Laravel para consultar el plan real.'
                      : _statusDescription),
                  if (_subscription != null &&
                      _isPremium &&
                      _subscription!['paid_until'] != null) ...[
                    const SizedBox(height: 10),
                    Text('Acceso hasta: ${_subscription!['paid_until']}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                  const Divider(height: 36),
                  if (_isPremium) ...[
                    _benefit(Icons.pets, 'Ganado sin límite de registros'),
                    _benefit(Icons.grid_view_rounded, 'Lotes sin límite'),
                    _benefit(Icons.agriculture_outlined, 'Fincas sin límite'),
                  ] else ...[
                    _benefit(Icons.pets, 'Hasta 10 registros de ganado'),
                    _benefit(Icons.grid_view_rounded, 'Hasta 2 lotes'),
                    _benefit(Icons.agriculture_outlined, 'Hasta 1 finca'),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 26),
            const Text('Mejora tu experiencia',
                style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: darkGreen)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: darkGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.workspace_premium, size: 32, color: gold),
                    SizedBox(width: 10),
                    Expanded(
                        child: Text('GanTek Premium',
                            style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                                color: Colors.white))),
                  ]),
                  const SizedBox(height: 15),
                  const Text('Lleva tu ganadería al siguiente nivel.',
                      style: TextStyle(color: Colors.white, fontSize: 15)),
                  const SizedBox(height: 18),
                  _premiumBenefit('Ganado sin límite de registros'),
                  _premiumBenefit('Lotes sin límite'),
                  _premiumBenefit('Fincas sin límite'),
                  const SizedBox(height: 20),
                  const Divider(color: Colors.white30),
                  const SizedBox(height: 10),
                  Text(
                      _subscription == null
                          ? 'Consulta el servidor para conocer el precio.'
                          : _price,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _canStart ? _startSubscription : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: darkGreen,
                        disabledBackgroundColor: const Color(0xFFE5D49B),
                        disabledForegroundColor: darkGreen,
                        padding: const EdgeInsets.all(16),
                      ),
                      icon: _processing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.credit_card),
                      label: Text(
                          _isPremium
                              ? 'Ya tienes Premium'
                              : _status == 'pending'
                                  ? 'Pago pendiente'
                                  : _processing
                                      ? 'Conectando...'
                                      : 'Continuar con Mercado Pago',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                      child: Text(
                    !_enabled
                        ? 'Pagos no disponibles en este servidor'
                        : _isPremium
                            ? 'Tu plan se verifica automáticamente con Laravel'
                            : _status == 'available'
                                ? 'El pago se realiza en Mercado Pago'
                                : _statusDescription,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _benefit(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        Icon(icon, color: green, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
      ]),
    );
  }

  Widget _premiumBenefit(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        const Icon(Icons.check_circle, color: gold, size: 20),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text,
                style: const TextStyle(color: Colors.white, fontSize: 15))),
      ]),
    );
  }
}

class _SubscriptionException implements Exception {
  const _SubscriptionException(this.message);
  final String message;
}
