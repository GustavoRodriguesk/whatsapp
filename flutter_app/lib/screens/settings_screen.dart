import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/api_constants.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/conversations_provider.dart';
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
            ? 'Conexão confirmada! API PHP e banco MySQL online.'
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

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (auth.currentUser != null) ...[
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppTheme.primary,
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                      title: Text(
                        auth.currentUser!.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${auth.currentUser!.phone} • ${auth.currentUser!.email}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ProfileScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Card(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Servidor da API PHP (Render)',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Informe a URL pública HTTPS da API no Render para conectar este computador ao mesmo servidor.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _urlController,
                            keyboardType: TextInputType.url,
                            decoration: const InputDecoration(
                              labelText: 'URL da API',
                              hintText: 'https://sua-api.onrender.com',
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
                                  _urlController.text = ApiConstants.defaultBaseUrl;
                                  setState(() {
                                    _statusMessage = 'URL restaurada para o padrão.';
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
                ),
                const SizedBox(height: 16),
                Card(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.sync, color: AppTheme.primary),
                        title: Text('Sincronização automática'),
                        subtitle: Text(
                          'Polling inteligente ativo: busca incremental por ID (2s no chat, 4s na lista).',
                        ),
                      ),
                      Divider(),
                      ListTile(
                        leading: Icon(Icons.security, color: AppTheme.primary),
                        title: Text('Segurança da sessão'),
                        subtitle: Text(
                          'Token armazenado com criptografia local via Flutter Secure Storage.',
                        ),
                      ),
                    ],
                  ),
                ),
                if (auth.currentUser != null) ...[
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD32F2F),
                      side: const BorderSide(color: Color(0xFFD32F2F)),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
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
                    icon: const Icon(Icons.logout),
                    label: const Text('Sair'),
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
