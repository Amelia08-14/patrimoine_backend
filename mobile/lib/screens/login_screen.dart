import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'info_screens.dart';
import 'register_screen.dart';

/// Connexion avec le même compte que sur le site. Renvoie `true` si la connexion a réussi.
class LoginScreen extends StatefulWidget {
  final bool embedded;
  const LoginScreen({super.key, this.embedded = false});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    // Références prises avant l'appel : en mode intégré (onglet Compte), cet écran disparaît
    // dès que la connexion réussit.
    final auth = context.read<AuthState>();
    final favs = context.read<FavoritesState>();
    final nav = Navigator.of(context);
    try {
      await auth.login(_email.text, _password.text);
      favs.load();
      if (!widget.embedded) nav.pop(true);
    } catch (e) {
      setState(() => _error = Api.errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final body = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, top + (widget.embedded ? 30 : 70), 24, 140),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Image.asset(AppColors.isDark ? 'assets/images/logo_light.png' : 'assets/images/logo.png', height: 96))
                .animate()
                .fadeIn(duration: 500.ms)
                .scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack),
            const SizedBox(height: 28),
            Text('Connexion',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.secondary)),
            const SizedBox(height: 6),
            Text('Utilisez le même compte que sur le site patrimoine-immobilier.dz',
                style: TextStyle(color: AppColors.textMuted, height: 1.4)),
            const SizedBox(height: 24),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(hintText: 'Adresse email', prefixIcon: Icon(Icons.mail_outline_rounded)),
              validator: (v) => v != null && v.contains('@') ? null : 'Email invalide',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _hide,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                hintText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              validator: (v) => v != null && v.isNotEmpty ? null : 'Mot de passe requis',
              onFieldSubmitted: (_) => _submit(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ContactScreen(subject: 'Mot de passe oublié', motif: 'TECHNIQUE'))),
                child: const Text('Mot de passe oublié ?'),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _error == null
                  ? const SizedBox.shrink()
                  : Container(
                      key: ValueKey(_error),
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.danger),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
                      ]),
                    ).animate().shakeX(hz: 4, amount: 4),
            ),
            GradientButton(label: 'Se connecter', loading: _loading, onPressed: _submit),
            const SizedBox(height: 18),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: 'Pas encore de compte ? ', style: TextStyle(color: AppColors.textMuted)),
                  TextSpan(text: 'Créer un compte', style: TextStyle(fontWeight: FontWeight.w700)),
                ])),
              ),
            ),
          ],
        ),
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent),
      extendBodyBehindAppBar: true,
      body: body,
    );
  }
}
