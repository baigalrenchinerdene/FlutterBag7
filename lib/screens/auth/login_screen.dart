import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';
import 'salon_register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      if (_signUp) {
        final res = await Api.signUp(
          email: _email.text.trim(),
          password: _password.text,
          fullName: _name.text.trim(),
          phone: _phone.text.trim(),
          owner: false,
        );
        if (res.session == null && mounted) {
          showSnack(context, context.tr('confirm_email'));
          setState(() => _signUp = false);
        }
      } else {
        await Api.signIn(_email.text.trim(), _password.text);
      }
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: const [LanguageButton()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.content_cut, size: 56, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(context.tr('app_name'),
                        textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text(context.tr(_signUp ? 'create_account' : 'login_subtitle'),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    if (_signUp) ...[
                      // Salons register through their own, separate form.
                      Card(
                        color: theme.colorScheme.secondaryContainer,
                        child: ListTile(
                          leading: const Icon(Icons.storefront),
                          title: Text(context.tr('register_as_salon'),
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(context.tr('register_as_salon_sub')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const SalonRegisterScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(labelText: context.tr('full_name')),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? context.tr('required') : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(labelText: context.tr('phone')),
                        validator: (v) =>
                            (v == null || v.trim().length < 8) ? context.tr('invalid_phone') : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(labelText: context.tr('email')),
                      validator: (v) =>
                          (v == null || !v.contains('@')) ? context.tr('invalid_email') : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      decoration: InputDecoration(labelText: context.tr('password')),
                      validator: (v) =>
                          (v == null || v.length < 6) ? context.tr('password_min') : null,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(context.tr(_signUp ? 'sign_up' : 'sign_in')),
                    ),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() => _signUp = !_signUp),
                      child: Text(context.tr(_signUp ? 'have_account' : 'no_account')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
