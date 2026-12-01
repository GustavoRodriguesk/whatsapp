import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verdechat/core/network/api_client.dart';
import 'package:verdechat/core/services/secure_storage_service.dart';
import 'package:verdechat/core/services/server_config_service.dart';
import 'package:verdechat/models/message_model.dart';
import 'package:verdechat/providers/chat_provider.dart';
import 'package:verdechat/repositories/message_repository.dart';
import 'package:verdechat/widgets/message_bubble.dart';

class _FakeSecureStorage extends SecureStorageService {
  String? _token = 'test_token';

  @override
  Future<void> saveToken(String token) async => _token = token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> deleteToken() async => _token = null;
}

void main() {
  test('ServerConfigService exige HTTPS em producao e aceita HTTP local', () {
    expect(
      () => ServerConfigService.validateUrl('https://verdechat.onrender.com'),
      returnsNormally,
    );
    expect(
      () => ServerConfigService.validateUrl('http://127.0.0.1:8088'),
      returnsNormally,
    );
    expect(
      () => ServerConfigService.validateUrl('http://meuservidor.com'),
      throwsArgumentError,
    );
  });

  test('MessageModel interpreta JSON e status corretamente', () {
    final msg = MessageModel.fromJson({
      'id': 42,
      'conversation_id': 7,
      'sender_id': 1,
      'sender_name': 'Ana',
      'message': 'Olá, tudo bem?',
      'message_type': 'text',
      'status': 'read',
      'created_at': '2026-12-01T15:00:00Z',
    });

    expect(msg.id, 42);
    expect(msg.message, 'Olá, tudo bem?');
    expect(msg.status, MessageStatus.read);
  });

  testWidgets('MessageBubble exibe texto e status em mensagens enviadas', (tester) async {
    final msg = MessageModel(
      id: 1,
      conversationId: 1,
      senderId: 10,
      message: 'Tudo ótimo!',
      messageType: 'text',
      status: MessageStatus.read,
      createdAt: DateTime(2026, 12, 1, 14, 30),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MessageBubble(message: msg, isMine: true),
        ),
      ),
    );

    expect(find.text('Tudo ótimo!'), findsOneWidget);
    expect(find.text('14:30'), findsOneWidget);
    expect(find.byIcon(Icons.done_all), findsOneWidget);
  });

  test('ChatProvider deduplica mensagens e mantém ordenação por ID', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/messages' && request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'conversation_id': 1,
              'messages': [
                {
                  'id': 2,
                  'conversation_id': 1,
                  'sender_id': 2,
                  'message': 'Segunda',
                  'message_type': 'text',
                  'status': 'sent',
                  'created_at': '2026-12-01T15:01:00Z',
                },
                {
                  'id': 1,
                  'conversation_id': 1,
                  'sender_id': 1,
                  'message': 'Primeira',
                  'message_type': 'text',
                  'status': 'sent',
                  'created_at': '2026-12-01T15:00:00Z',
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      if (request.url.path == '/api/messages/read') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'updated_count': 1},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      if (request.url.path == '/api/messages' && request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'message': {
                'id': 2,
                'conversation_id': 1,
                'sender_id': 1,
                'message': 'Segunda',
                'message_type': 'text',
                'status': 'delivered',
                'created_at': '2026-12-01T15:01:00Z',
              },
            },
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
    });

    final apiClient = ApiClient(
      serverConfig: ServerConfigService(),
      secureStorage: _FakeSecureStorage(),
      httpClient: mockClient,
    );
    final chatProvider = ChatProvider(
      messageRepository: MessageRepository(apiClient: apiClient),
    );

    await chatProvider.openConversation(conversationId: 1, currentUserId: 1);
    expect(chatProvider.messages.map((m) => m.id).toList(), [1, 2]);

    await chatProvider.sendMessage('Segunda');
    expect(chatProvider.messages.length, 2);
    expect(chatProvider.messages.last.status, MessageStatus.delivered);

    chatProvider.closeConversation();
    chatProvider.dispose();
  });
}
