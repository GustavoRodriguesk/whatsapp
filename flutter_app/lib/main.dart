import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/network/api_client.dart';
import 'core/services/secure_storage_service.dart';
import 'core/services/server_config_service.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/contacts_provider.dart';
import 'providers/conversations_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/conversation_repository.dart';
import 'repositories/message_repository.dart';
import 'repositories/user_repository.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final serverConfig = ServerConfigService();
  final secureStorage = SecureStorageService();
  final apiClient = ApiClient(
    serverConfig: serverConfig,
    secureStorage: secureStorage,
  );

  final authRepository = AuthRepository(
    apiClient: apiClient,
    secureStorage: secureStorage,
  );
  final userRepository = UserRepository(apiClient: apiClient);
  final conversationRepository = ConversationRepository(apiClient: apiClient);
  final messageRepository = MessageRepository(apiClient: apiClient);

  runApp(
    VerdeChatApp(
      serverConfig: serverConfig,
      authRepository: authRepository,
      userRepository: userRepository,
      conversationRepository: conversationRepository,
      messageRepository: messageRepository,
    ),
  );
}

class VerdeChatApp extends StatelessWidget {
  const VerdeChatApp({
    super.key,
    required this.serverConfig,
    required this.authRepository,
    required this.userRepository,
    required this.conversationRepository,
    required this.messageRepository,
  });

  final ServerConfigService serverConfig;
  final AuthRepository authRepository;
  final UserRepository userRepository;
  final ConversationRepository conversationRepository;
  final MessageRepository messageRepository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(
            authRepository: authRepository,
            userRepository: userRepository,
            serverConfig: serverConfig,
          ),
        ),
        ChangeNotifierProvider<ContactsProvider>(
          create: (_) => ContactsProvider(userRepository: userRepository),
        ),
        ChangeNotifierProvider<ConversationsProvider>(
          create: (_) => ConversationsProvider(
            conversationRepository: conversationRepository,
            messageRepository: messageRepository,
          ),
        ),
        ChangeNotifierProvider<ChatProvider>(
          create: (_) => ChatProvider(messageRepository: messageRepository),
        ),
      ],
      child: MaterialApp(
        title: 'VerdeChat',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const SplashScreen(),
      ),
    );
  }
}
