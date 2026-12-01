import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/conversation_model.dart';
import '../providers/auth_provider.dart';
import '../providers/conversations_provider.dart';
import '../widgets/conversation_tile.dart';
import 'chat_screen.dart';
import 'contacts_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _searchController = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';
  ConversationsProvider? _conversationsProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _conversationsProvider = context.read<ConversationsProvider>();
      _conversationsProvider!.loadConversations();
      _conversationsProvider!.startPolling();
    });
  }

  @override
  void dispose() {
    _conversationsProvider?.stopPolling();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openChat(ConversationModel conv) async {
    final convProvider = context.read<ConversationsProvider>();
    convProvider.markConversationReadLocally(conv.id);

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          conversationId: conv.id,
          otherUser: conv.otherUser,
        ),
      ),
    );

    if (mounted) {
      await convProvider.loadConversations(showLoader: false);
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    context.read<ConversationsProvider>().clear();
    await auth.logout();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final convProvider = context.watch<ConversationsProvider>();
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      return const SizedBox.shrink();
    }

    final allConversations = convProvider.conversations;
    final filtered = _searchQuery.isEmpty
        ? allConversations
        : allConversations.where((c) {
            final q = _searchQuery.toLowerCase();
            return c.otherUser.name.toLowerCase().contains(q) ||
                c.otherUser.phone.toLowerCase().contains(q) ||
                (c.lastMessage?.message.toLowerCase().contains(q) ?? false);
          }).toList();

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                  hintText: 'Filtrar conversas...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
              )
            : const Text('VerdeChat'),
        actions: [
          IconButton(
            tooltip: _isSearching ? 'Fechar busca' : 'Filtrar conversas',
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'profile':
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileScreen(),
                    ),
                  );
                case 'settings':
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  );
                case 'logout':
                  await _logout();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.person_outline),
                  title: Text('Meu Perfil'),
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Configurações'),
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.logout, color: Color(0xFFD32F2F)),
                  title: Text(
                    'Sair',
                    style: TextStyle(color: Color(0xFFD32F2F)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: () => convProvider.loadConversations(showLoader: false),
        child: Builder(
          builder: (context) {
            if (convProvider.isLoading && allConversations.isEmpty) {
              return const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              );
            }

            if (convProvider.errorMessage != null && allConversations.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 90),
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 56,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      convProvider.errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => convProvider.loadConversations(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  ),
                ],
              );
            }

            if (filtered.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 100),
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _searchQuery.isEmpty
                        ? 'Nenhuma conversa ainda'
                        : 'Nenhuma conversa encontrada para "$_searchQuery"',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'Toque no botão verde abaixo para pesquisar contatos e iniciar uma conversa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const Divider(indent: 76),
              itemBuilder: (context, index) {
                final conv = filtered[index];
                return ConversationTile(
                  conversation: conv,
                  currentUserId: currentUser.id,
                  onTap: () => _openChat(conv),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nova conversa',
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ContactsScreen()),
          );
          if (mounted) {
            await convProvider.loadConversations(showLoader: false);
          }
        },
        child: const Icon(Icons.chat_rounded),
      ),
    );
  }
}
