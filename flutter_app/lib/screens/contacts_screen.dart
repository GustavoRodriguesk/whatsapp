import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/user_model.dart';
import '../providers/contacts_provider.dart';
import '../providers/conversations_provider.dart';
import '../widgets/user_avatar.dart';
import 'chat_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _openingChat = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ContactsProvider>().loadAll();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        context.read<ContactsProvider>().search(value);
      }
    });
  }

  Future<void> _startConversation(UserModel user) async {
    if (_openingChat) return;
    setState(() => _openingChat = true);

    final convProvider = context.read<ConversationsProvider>();
    final conv = await convProvider.startOrGetConversation(user.id);

    if (!mounted) return;
    setState(() => _openingChat = false);

    if (conv == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            convProvider.errorMessage ?? 'Não foi possível iniciar a conversa.',
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          conversationId: conv.id,
          otherUser: conv.otherUser,
        ),
      ),
    );
  }

  void _showContactProfile(UserModel user) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UserAvatar(
                name: user.name,
                photoUrl: user.profilePhoto,
                radius: 40,
              ),
              const SizedBox(height: 14),
              Text(
                user.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                user.phone,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user.email,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  _startConversation(user);
                },
                icon: const Icon(Icons.chat_rounded),
                label: const Text('Iniciar conversa'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final contacts = context.watch<ContactsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Selecionar contato'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: _onQueryChanged,
              decoration: InputDecoration(
                hintText: 'Pesquisar por nome ou telefone...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          contacts.loadAll();
                        },
                      )
                    : null,
              ),
            ),
          ),
          const Divider(),
          if (_openingChat) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: Builder(
              builder: (context) {
                if (contacts.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  );
                }

                if (contacts.errorMessage != null) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          contacts.errorMessage!,
                          style: const TextStyle(color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => contacts.loadAll(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  );
                }

                if (contacts.users.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Nenhum usuário encontrado.\nPeça para outro usuário criar uma conta no outro computador.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: contacts.users.length,
                  separatorBuilder: (_, _) => const Divider(indent: 76),
                  itemBuilder: (context, index) {
                    final user = contacts.users[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: UserAvatar(
                        name: user.name,
                        photoUrl: user.profilePhoto,
                        radius: 24,
                      ),
                      title: Text(
                        user.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        user.phone,
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                      trailing: IconButton(
                        tooltip: 'Ver perfil',
                        icon: const Icon(
                          Icons.info_outline,
                          color: AppTheme.primary,
                        ),
                        onPressed: () => _showContactProfile(user),
                      ),
                      onTap: () => _startConversation(user),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
