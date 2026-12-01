import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../services/secure_storage_service.dart';
import '../services/server_config_service.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    required this._serverConfig,
    required this._secureStorage,
    http.Client? httpClient,
  })  : _httpClient = httpClient ?? http.Client();

  final ServerConfigService _serverConfig;
  final SecureStorageService _secureStorage;
  final http.Client _httpClient;

  String? _inMemoryToken;

  void setToken(String? token) {
    _inMemoryToken = token;
  }

  Future<String?> getToken() async {
    if (_inMemoryToken != null && _inMemoryToken!.isNotEmpty) {
      return _inMemoryToken;
    }
    _inMemoryToken = await _secureStorage.readToken();
    return _inMemoryToken;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) async {
    final uri = _buildUri(path, queryParameters);
    return _send('GET', uri, authenticated: authenticated);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final uri = _buildUri(path, null);
    return _send('POST', uri, body: body, authenticated: authenticated);
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final uri = _buildUri(path, null);
    return _send('PUT', uri, body: body, authenticated: authenticated);
  }

  Uri _buildUri(String path, Map<String, String>? queryParameters) {
    final base = _serverConfig.baseUrl;
    final full = '$base$path';
    final uri = Uri.parse(full);
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
    required bool authenticated,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
    };

    if (authenticated) {
      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    try {
      late http.Response response;
      final encodedBody = body != null ? jsonEncode(body) : null;

      switch (method) {
        case 'GET':
          response = await _httpClient
              .get(uri, headers: headers)
              .timeout(ApiConstants.requestTimeout);
        case 'POST':
          response = await _httpClient
              .post(uri, headers: headers, body: encodedBody)
              .timeout(ApiConstants.requestTimeout);
        case 'PUT':
          response = await _httpClient
              .put(uri, headers: headers, body: encodedBody)
              .timeout(ApiConstants.requestTimeout);
        default:
          throw ApiException(message: 'Metodo HTTP nao suportado: $method');
      }

      return _parseResponse(response);
    } on TimeoutException {
      throw ApiException(
        message: 'Tempo limite excedido ao conectar com o servidor (${uri.host}).',
      );
    } on ApiException {
      rethrow;
    } on http.ClientException catch (e) {
      throw ApiException(
        message: 'Falha de comunicacao com a API: ${e.message}',
      );
    } catch (e) {
      throw ApiException(
        message: 'Sem conexao com o servidor. Verifique sua internet ou URL da API.',
      );
    }
  }

  Map<String, dynamic> _parseResponse(http.Response response) {
    final bodyText = utf8.decode(response.bodyBytes);
    Map<String, dynamic> decoded = {};

    if (bodyText.trim().isNotEmpty) {
      try {
        final raw = jsonDecode(bodyText);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (_) {
        throw ApiException(
          message: 'Resposta invalida do servidor (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
    }

    final success = decoded['success'] == true;
    if (response.statusCode >= 200 && response.statusCode < 300 && success) {
      return decoded;
    }

    final errorMessage = (decoded['error'] ??
            decoded['message'] ??
            'Erro na requisicao (HTTP ${response.statusCode}).')
        .toString();

    final details = decoded['details'] is Map<String, dynamic>
        ? decoded['details'] as Map<String, dynamic>
        : const <String, dynamic>{};

    throw ApiException(
      message: errorMessage,
      statusCode: response.statusCode,
      details: details,
    );
  }
}
