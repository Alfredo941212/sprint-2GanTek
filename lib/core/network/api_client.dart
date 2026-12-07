import 'dart:convert';

import 'package:http/http.dart' as http;

import '../session/session_manager.dart';
import 'api_config.dart';

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  Future<http.Response> get(
    String endpoint, {
    String? token,
  }) async {
    final Uri uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    );

    final String? resolvedToken =
        token ?? await SessionManager.instance.getStoredApiToken();

    final http.Response response = await http
        .get(
          uri,
          headers: _headers(resolvedToken),
        )
        .timeout(ApiConfig.timeout);

    return response;
  }

  Future<http.Response> post(
    String endpoint, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final Uri uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    );

    final String? resolvedToken =
        token ?? await SessionManager.instance.getStoredApiToken();

    return http
        .post(
          uri,
          headers: _headers(resolvedToken),
          body: jsonEncode(
            body ?? {},
          ),
        )
        .timeout(ApiConfig.timeout);
  }

  Future<http.Response> put(
    String endpoint, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final Uri uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    );

    final String? resolvedToken =
        token ?? await SessionManager.instance.getStoredApiToken();

    return http
        .put(
          uri,
          headers: _headers(resolvedToken),
          body: jsonEncode(
            body ?? {},
          ),
        )
        .timeout(ApiConfig.timeout);
  }

  Future<http.Response> patch(
    String endpoint, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final Uri uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    );

    final String? resolvedToken =
        token ?? await SessionManager.instance.getStoredApiToken();

    return http
        .patch(
          uri,
          headers: _headers(resolvedToken),
          body: jsonEncode(
            body ?? {},
          ),
        )
        .timeout(ApiConfig.timeout);
  }

  Future<http.Response> delete(
    String endpoint, {
    String? token,
  }) async {
    final Uri uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    );

    final String? resolvedToken =
        token ?? await SessionManager.instance.getStoredApiToken();

    return http
        .delete(
          uri,
          headers: _headers(resolvedToken),
        )
        .timeout(ApiConfig.timeout);
  }

  // Envía formularios con una fotografía opcional.
  // Permite utilizar POST o simular PUT mediante _method.
  Future<http.Response> sendMultipart(
    String endpoint, {
    String? token,
    required Map<String, dynamic> fields,
    String? imagePath,
    String method = 'POST',
  }) async {
    final Uri uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    );

    final String? resolvedToken =
        token ?? await SessionManager.instance.getStoredApiToken();

    final request = http.MultipartRequest('POST', uri);

    request.headers['Accept'] = 'application/json';

    if (resolvedToken != null && resolvedToken.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $resolvedToken';
    }

    // Laravel interpreta _method=PUT como una actualización.
    if (method.toUpperCase() == 'PUT') {
      request.fields['_method'] = 'PUT';
    }

    for (final entry in fields.entries) {
      final value = entry.value;

      // Los valores nulos se omiten.
      // El backend debe permitir esos campos opcionales.
      if (value == null) continue;

      request.fields[entry.key] = value.toString();
    }

    if (imagePath != null && imagePath.isNotEmpty) {
      request.files.add(
        await http.MultipartFile.fromPath(
          'foto',
          imagePath,
        ),
      );
    }

    final streamedResponse = await request.send().timeout(ApiConfig.timeout);

    return http.Response.fromStream(streamedResponse);
  }

  Map<String, String> _headers(
    String? token,
  ) {
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }
}
