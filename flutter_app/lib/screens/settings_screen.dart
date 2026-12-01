import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/api_constants.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/conversations_provider.dart';
import '../widgets/user_avatar.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _urlController;
  bool _testing = false;
  String? _statusMessage;
  bool? _statusSuccess;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: context.read<AuthProvider>().apiBaseUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveUrl() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    try {
      await auth.updateApiBaseUrl(_urlController.text);
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Endereço da API salvo com sucesso.';
        _statusSuccess = true;
      });
    } on ArgumentError catch (e) {
      setState(() {
        _statusMessage = e.message.toString();
        _statusSuccess = false;
      });
    }
  }

  Future<void> _testConnection() async {
    final auth = context.read<AuthProvider>();
    await _saveUrl();
    if (!mounted || _statusSuccess == false) return;

    setState(() {
      _testing = true;
      _statusMessage = null;
      _statusSuccess = null;
    });

    try {
      final healthy = await auth.testApiHealth();
      if (!mounted) return;
      setState(() {
        _statusSuccess = healthy;
        _statusMessage = healthy
            ? 'Conexão confirmada! Servidor WhatsApp API e MySQL online.'
            : 'API respondeu, mas o banco MySQL não está acessível.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusSuccess = false;
        _statusMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _testing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (user != null) ...[
                  InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProfileScreen(),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          UserAvatar(
                            name: user.name,
                            photoUrl: user.profilePhoto,
                            radius: 30,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${user.phone} • ${user.email}',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.qr_code_2_rounded,
                            color: AppTheme.primaryDark,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),
                ],
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Servidor da API',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Endereço HTTPS da API PHP no Render compartilhado entre os dispositivos.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _urlController,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'URL da API',
                            hintText: 'https://whatsapp-cb45.onrender.com',
                            prefixIcon: Icon(Icons.dns_outlined),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Informe a URL da API.';
                            }
                            return null;
                          },
                        ),
                        if (_statusMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _statusSuccess == true
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFFFEBEE),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _statusMessage!,
                              style: TextStyle(
                                fontSize: 13,
                                color: _statusSuccess == true
                                    ? const Color(0xFF1B5E20)
                                    : const Color(0xFFB71C1C),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _testing ? null : _testConnection,
                                icon: _testing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.wifi_tethering),
                                label: const Text('Salvar e testar'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: () async {
                                await auth.resetApiBaseUrl();
                                _urlController.text =
                                    ApiConstants.defaultBaseUrl;
                                setState(() {
                                  _statusMessage =
                                      'URL restaurada para o padrão.';
                                  _statusSuccess = true;
                                });
                              },
                              child: const Text('Padrão'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                const ListTile(
                  leading: Icon(Icons.chat_outlined, color: AppTheme.textSecondary),
                  title: Text('Conversas e sincronização'),
                  subtitle: Text(
                    'Atualização automática inteligente (2s no chat, 4s na lista).',
                  ),
                ),
                const ListTile(
                  leading: Icon(Icons.lock_outline, color: AppTheme.textSecondary),
                  title: Text('Privacidade e sessão'),
                  subtitle: Text(
                    'Autenticação por token seguro e acesso restrito aos participantes.',
                  ),
                ),
                if (user != null) ...[
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.logout, color: Color(0xFFD32F2F)),
                    title: const Text(
                      'Sair da conta',
                      style: TextStyle(
                        color: Color(0xFFD32F2F),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () async {
                      context.read<ConversationsProvider>().clear();
                      await auth.logout();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(
                          builder: (_) => const LoginScreen(),
                        ),
                        (_) => false,
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
