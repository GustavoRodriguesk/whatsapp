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
  bool _onlyUnread = false;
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

  Future<void> _openContacts() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ContactsScreen()),
    );
    if (mounted) {
      await context.read<ConversationsProvider>().loadConversations(
            showLoader: false,
          );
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
    final totalUnread = allConversations.fold<int>(
      0,
      (sum, c) => sum + (c.unreadCount > 0 ? 1 : 0),
    );

    final filtered = allConversations.where((c) {
      if (_onlyUnread && c.unreadCount == 0) return false;
      if (_searchQuery.isEmpty) return true;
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
                style: const TextStyle(color: Colors.white, fontSize: 16),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                  hintText: 'Pesquisar...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
              )
            : const Text('WhatsApp'),
        actions: [
          IconButton(
            tooltip: _isSearching ? 'Fechar busca' : 'Pesquisar',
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
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              switch (value) {
                case 'contacts':
                  await _openContacts();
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
                value: 'contacts',
                child: Text('Nova conversa'),
              ),
              PopupMenuItem(
                value: 'profile',
                child: Text('Perfil'),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Text('Configurações'),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'logout',
                child: Text(
                  'Sair',
                  style: TextStyle(color: Color(0xFFD32F2F)),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Chips de filtro estilo WhatsApp
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                _FilterChip(
                  label: 'Todas',
                  selected: !_onlyUnread,
                  onTap: () => setState(() => _onlyUnread = false),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: totalUnread > 0 ? 'Não lidas ($totalUnread)' : 'Não lidas',
                  selected: _onlyUnread,
                  onTap: () => setState(() => _onlyUnread = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.primaryDark,
              onRefresh: () => convProvider.loadConversations(showLoader: false),
              child: Builder(
                builder: (context) {
                  if (convProvider.isLoading && allConversations.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.primaryDark,
                      ),
                    );
                  }

                  if (convProvider.errorMessage != null &&
                      allConversations.isEmpty) {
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
                          Icons.chat_outlined,
                          size: 62,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _onlyUnread
                              ? 'Nenhuma mensagem não lida'
                              : _searchQuery.isEmpty
                                  ? 'Comece a conversar no WhatsApp'
                                  : 'Nenhuma conversa encontrada',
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
                            'Toque no ícone de nova mensagem abaixo para procurar seus contatos.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    itemCount: filtered.length,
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
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nova conversa',
        onPressed: _openContacts,
        child: const Icon(Icons.add_comment_rounded),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) async {
          switch (index) {
            case 0:
              break;
            case 1:
              await _openContacts();
            case 2:
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              );
            case 3:
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
          }
        },
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: totalUnread > 0,
              backgroundColor: AppTheme.unreadGreen,
              label: Text('$totalUnread'),
              child: const Icon(Icons.chat_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: totalUnread > 0,
              backgroundColor: AppTheme.unreadGreen,
              label: Text('$totalUnread'),
              child: const Icon(Icons.chat),
            ),
            label: 'Conversas',
          ),
          const NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Contatos',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Configurações',
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFD8FDD2) : AppTheme.surfaceSoft,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? const Color(0xFF0A5E36) : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
