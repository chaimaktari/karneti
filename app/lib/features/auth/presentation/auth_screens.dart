import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/gen/app_localizations.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/components.dart';
import '../auth_controller.dart';

/// UI 01: identity while the session is restored.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: KColors.primaryDeep,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.menu_book_rounded, size: 72, color: KColors.white),
            const SizedBox(height: 12),
            Text(
              l.appTitle,
              style: const TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w700,
                color: KColors.white,
              ),
            ),
            Text(l.tagline, style: const TextStyle(color: KColors.white)),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: KColors.white),
          ],
        ),
      ),
    );
  }
}

class _AuthFrame extends StatelessWidget {
  const _AuthFrame({
    required this.title,
    required this.subtitle,
    required this.children,
    this.back = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: back ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppLocalizations.of(context).appTitle,
                      textAlign: TextAlign.center,
                      style: t.headlineMedium?.copyWith(
                        color: KColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: t.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle),
                    const SizedBox(height: 24),
                    ...children,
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

/// Runs [action] with a busy flag and maps failures to a localized message.
mixin _Submit<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final formKey = GlobalKey<FormState>();
  bool busy = false;
  String? error;

  Future<void> submit(Future<void> Function() action) async {
    if (busy || !(formKey.currentState?.validate() ?? false)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = ApiError.from(e).message(AppLocalizations.of(context)),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget errorBox() => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: StatusNotice(kind: NoticeKind.danger, message: error!),
        );

  Widget submitButton(String label) => FilledButton(
    onPressed: busy ? null : _onPressed,
    child: busy
        ? const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 3),
          )
        : Text(label),
  );

  void _onPressed();
}

String? _required(String? v, AppLocalizations l) =>
    (v == null || v.trim().isEmpty) ? l.fieldRequired : null;

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    required this.hint,
    this.validator,
    this.newPassword = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final FormFieldValidator<String>? validator;
  final bool newPassword;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      autofillHints: [
        widget.newPassword ? AutofillHints.newPassword : AutofillHints.password,
      ],
      validator: widget.validator,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        suffixIcon: IconButton(
          tooltip: _hidden ? l.showPassword : l.hidePassword,
          icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

/// UI 02 (and UI 35 when [afterLogout]).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.afterLogout = false, this.notice});

  final bool afterLogout;
  final String? notice;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with _Submit {
  final _login = TextEditingController();
  final _password = TextEditingController();

  @override
  void _onPressed() => submit(
    () => ref
        .read(authProvider.notifier)
        .login(_login.text.trim(), _password.text),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _AuthFrame(
      title: widget.afterLogout ? l.seeYou : l.welcomeBack,
      subtitle: widget.afterLogout ? l.loggedOutText : l.loginSubtitle,
      children: [
        if (widget.notice != null) ...[
          StatusNotice(kind: NoticeKind.info, message: widget.notice!),
          const SizedBox(height: 16),
        ],
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _login,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [
                  AutofillHints.username,
                  AutofillHints.email,
                  AutofillHints.telephoneNumber,
                ],
                textInputAction: TextInputAction.next,
                validator: (v) => _required(v, l),
                decoration: InputDecoration(
                  labelText: l.loginField,
                  hintText: l.loginHint,
                ),
              ),
              const SizedBox(height: 16),
              _PasswordField(
                controller: _password,
                label: l.passwordField,
                hint: l.passwordHint,
                validator: (v) => _required(v, l),
                onSubmitted: _onPressed,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => context.push('/forgot'),
                  child: Text(l.forgotPassword),
                ),
              ),
              const SizedBox(height: 8),
              errorBox(),
              submitButton(l.signIn),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.push('/register'),
                child: Text(l.createAccount),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// UI 03.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> with _Submit {
  final _name = TextEditingController();
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void _onPressed() => submit(
    () => ref
        .read(authProvider.notifier)
        .register(_name.text.trim(), _login.text.trim(), _password.text),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _AuthFrame(
      back: true,
      title: l.registerTitle,
      subtitle: l.registerSubtitle,
      children: [
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                autofillHints: const [AutofillHints.givenName],
                textInputAction: TextInputAction.next,
                validator: (v) => _required(v, l),
                decoration: InputDecoration(labelText: l.firstName),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _login,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: (v) => _required(v, l),
                decoration: InputDecoration(
                  labelText: l.loginField,
                  hintText: l.loginHint,
                ),
              ),
              const SizedBox(height: 16),
              _PasswordField(
                controller: _password,
                label: l.passwordField,
                hint: l.passwordRule,
                newPassword: true,
                validator: (v) =>
                    (v ?? '').length < 8 ? l.errWeakPassword : null,
              ),
              const SizedBox(height: 16),
              _PasswordField(
                controller: _confirm,
                label: l.confirmPassword,
                hint: l.confirmHint,
                newPassword: true,
                validator: (v) =>
                    v != _password.text ? l.passwordsDiffer : null,
                onSubmitted: _onPressed,
              ),
              const SizedBox(height: 24),
              errorBox(),
              submitButton(l.createMyAccount),
              TextButton(
                onPressed: () => context.pop(),
                child: Text(l.alreadyRegistered),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// UI 04.
class ForgotScreen extends ConsumerStatefulWidget {
  const ForgotScreen({super.key});

  @override
  ConsumerState<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends ConsumerState<ForgotScreen> with _Submit {
  final _login = TextEditingController();

  @override
  void _onPressed() => submit(() async {
    await ref.read(authRepositoryProvider).forgot(_login.text.trim());
    if (mounted) context.pushReplacement('/reset', extra: _login.text.trim());
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _AuthFrame(
      back: true,
      title: l.forgotTitle,
      subtitle: l.forgotSubtitle,
      children: [
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _login,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => _required(v, l),
                onFieldSubmitted: (_) => _onPressed(),
                decoration: InputDecoration(
                  labelText: l.loginField,
                  hintText: l.loginHint,
                ),
              ),
              const SizedBox(height: 24),
              errorBox(),
              submitButton(l.sendCode),
              const SizedBox(height: 12),
              Text(l.codeSingleUse, textAlign: TextAlign.center),
            ],
          ),
        ),
      ],
    );
  }
}

/// UI 05.
class ResetScreen extends ConsumerStatefulWidget {
  const ResetScreen({super.key, required this.login});

  final String login;

  @override
  ConsumerState<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends ConsumerState<ResetScreen> with _Submit {
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void _onPressed() => submit(() async {
    await ref
        .read(authRepositoryProvider)
        .reset(widget.login, _code.text.trim(), _password.text);
    if (mounted) context.go('/login?reset=1');
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _AuthFrame(
      back: true,
      title: l.resetTitle,
      subtitle: l.resetSubtitle,
      children: [
        StatusNotice(kind: NoticeKind.info, message: l.forgotSent),
        const SizedBox(height: 16),
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 6,
                validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
                    ? null
                    : l.errInvalidCode,
                decoration: InputDecoration(
                  labelText: l.codeField,
                  hintText: '••••••',
                ),
              ),
              const SizedBox(height: 8),
              _PasswordField(
                controller: _password,
                label: l.newPassword,
                hint: l.passwordRule,
                newPassword: true,
                validator: (v) =>
                    (v ?? '').length < 8 ? l.errWeakPassword : null,
              ),
              const SizedBox(height: 16),
              _PasswordField(
                controller: _confirm,
                label: l.confirmPassword,
                hint: l.confirmHint,
                newPassword: true,
                validator: (v) =>
                    v != _password.text ? l.passwordsDiffer : null,
                onSubmitted: _onPressed,
              ),
              const SizedBox(height: 24),
              errorBox(),
              submitButton(l.save),
              TextButton(
                onPressed: busy
                    ? null
                    : () =>
                          ref.read(authRepositoryProvider).forgot(widget.login),
                child: Text(l.resendCode),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
