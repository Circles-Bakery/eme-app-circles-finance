import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';
import '../core/ph.dart';

/// Email-code sign-in through `eme_app_sdk`: the SDK registers this device's
/// key on [AuthNotifier.loginWithCode] and signs every later request.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _user = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _user.dispose();
    _code.dispose();
    super.dispose();
  }

  void _sendCode() {
    final email = _user.text.trim();
    if (email.isEmpty) return;
    ref.read(authProvider.notifier).sendUserCode(email: email);
  }

  void _signIn() {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    final auth = ref.read(authProvider);
    ref
        .read(authProvider.notifier)
        .loginWithCode(email: auth.email ?? _user.text.trim(), code: code);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final lang = ref.watch(languageProvider);
    final codeSent = auth.isCodeSent;
    final busy = auth.isLoading;
    final error = auth.status == AuthStatus.needRegistration
        ? L.t('noAccount')
        : auth.errorMessage;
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
                        Ph.bread,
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
                    labelText: L.t('email'),
                    prefixIcon: const Icon(Ph.envelope),
                  ),
                  textInputAction: TextInputAction.next,
                  autofocus: true,
                  onSubmitted: (_) {
                    if (!busy) _sendCode();
                  },
                  keyboardType: TextInputType.emailAddress,
                  enabled: !codeSent,
                  autocorrect: false,
                ),
                const SizedBox(height: 12),
                if (!codeSent)
                  ElevatedButton.icon(
                    onPressed: busy ? null : _sendCode,
                    icon: const Icon(Ph.envelopeSimple),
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
                      prefixIcon: const Icon(Ph.password),
                    ),
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    onSubmitted: (_) {
                      if (!busy) _signIn();
                    },
                    autocorrect: false,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: busy ? null : _signIn,
                    icon: const Icon(Ph.signIn),
                    label: Text(L.t('signIn')),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error, style: const TextStyle(color: BakeryTheme.red)),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => ref
                        .read(languageProvider.notifier)
                        .set(lang == L.es ? L.en : L.es),
                    child: Text(lang == L.es ? 'English' : 'Español'),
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
