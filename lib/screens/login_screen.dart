import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/mediadb_api.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  String _resolvedUser = '';

  Future<void> _sendCode() async {
    final account = _user.text.trim();
    if (account.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _resolvedUser = await context.read<AppState>().api.sendLoginCode(account);
      setState(() => _codeSent = true);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = '${L.t('loginError')} ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context
          .read<AppState>()
          .signIn(_resolvedUser.isEmpty ? _user.text.trim() : _resolvedUser, code);
    } catch (e) {
      setState(() => _error = '${L.t('loginError')} ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo above the login form. Centered because the column
                // stretches its children to full width.
                Center(
                  child: Image.asset(
                    'assets/logo.png',
                    height: 96,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.bakery_dining,
                        size: 64,
                        color: BakeryTheme.terracotta),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  L.t('appTitle'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: BakeryTheme.brown,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  L.t('loginTitle'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: BakeryTheme.brownSoft),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _user,
                  decoration: InputDecoration(
                    labelText: L.t('username'),
                    prefixIcon: const Icon(Icons.person),
                  ),
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                ),
                const SizedBox(height: 12),
                if (!_codeSent)
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _sendCode,
                    icon: const Icon(Icons.mail),
                    label: Text(L.t('sendCode')),
                  )
                else ...[
                  Text(
                    L.t('codeSent'),
                    style: const TextStyle(color: BakeryTheme.green, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    decoration: InputDecoration(
                      labelText: L.t('code'),
                      prefixIcon: const Icon(Icons.pin),
                    ),
                    keyboardType: TextInputType.number,
                    autocorrect: false,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _signIn,
                    icon: const Icon(Icons.login),
                    label: Text(L.t('signIn')),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: BakeryTheme.red)),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => state.setLanguage(
                        state.lang == L.es ? L.en : L.es),
                    child: Text(state.lang == L.es ? 'English' : 'Español'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
