import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../app/theme_storage.dart';
import '../core/theme/app_colors.dart';
import 'data/client_auth.dart';
import 'data/client_models.dart';
import 'data/client_repository.dart';
import 'screens/home_page.dart';
import 'screens/open_link.dart';

/// Clicksone's website, where new clients sign up (Get started).
const clicksoneWebsite = 'https://clicksone.com';

/// The client dashboard for clients who come from the website. Website
/// sign-in opens it logged in; after Log out, clients log in here with the
/// same email and password as in the app or on the website.
class ClientApp extends StatefulWidget {
  const ClientApp({required this.auth, required this.repositoryFor, super.key});

  final ClientAuth auth;
  final ClientRepository Function(ClientUser user) repositoryFor;

  @override
  State<ClientApp> createState() => _ClientAppState();
}

class _ClientAppState extends State<ClientApp> {
  late final _dark = ValueNotifier(readDarkTheme());

  void _toggleTheme() {
    _dark.value = !_dark.value;
    saveDarkTheme(_dark.value);
  }

  @override
  void dispose() {
    _dark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _dark,
    child: _Gate(
      auth: widget.auth,
      repositoryFor: widget.repositoryFor,
      onToggleTheme: _toggleTheme,
    ),
    builder: (context, dark, home) => MaterialApp(
      title: 'Clicksone',
      debugShowCheckedModeBanner: false,
      theme: ClicksoneTheme.light,
      darkTheme: ClicksoneTheme.dark,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationDuration: const Duration(milliseconds: 180),
      home: home,
    ),
  );
}

class _Gate extends StatefulWidget {
  const _Gate({
    required this.auth,
    required this.repositoryFor,
    required this.onToggleTheme,
  });

  final ClientAuth auth;
  final ClientRepository Function(ClientUser user) repositoryFor;

  final VoidCallback onToggleTheme;

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  ClientUser? _user;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    ClientUser? user;
    try {
      // Logged in on the website (or here before): straight in.
      user = await widget.auth.current();
    } on Exception {
      user = null;
    }
    if (mounted) {
      setState(() {
        _user = user;
        _checking = false;
      });
    }
  }

  Future<void> _logOut() async {
    await widget.auth.logOut();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = _user;
    if (user == null) {
      return LoginPage(
        auth: widget.auth,
        onLoggedIn: (user) => setState(() => _user = user),
      );
    }
    return HomePage(
      key: ValueKey(user.uid),
      user: user,
      repository: widget.repositoryFor(user),
      onLogOut: _logOut,
      onToggleTheme: widget.onToggleTheme,
    );
  }
}

/// Log in with the Clicksone account (the same as in the app). No sign-up
/// here: new clients sign up on the website.
class LoginPage extends StatefulWidget {
  const LoginPage({required this.auth, required this.onLoggedIn, super.key});

  final ClientAuth auth;
  final ValueChanged<ClientUser> onLoggedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<ClientUser> Function() logIn) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      widget.onLoggedIn(await logIn());
    } on Object catch (error) {
      if (mounted) setState(() => _error = clientAuthError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _logIn() {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    _run(() => widget.auth.logIn(_email.text, _password.text));
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Type your email first, then Forgot password.');
      return;
    }
    try {
      await widget.auth.resetPassword(email);
    } on Object {
      // Never say whether an account exists.
    }
    if (mounted) {
      setState(() {
        _error = null;
        _info =
            'If $email has a Clicksone account, a link to choose a new '
            'password is on its way.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) ...[
                  const _Logo(dark: false),
                  const SizedBox(height: 28),
                ],
                const Text(
                  'Welcome back',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Log in with the same email and password you use in the '
                  'Clicksone app or on our website.',
                  style: TextStyle(color: context.colors.mutedText),
                ),
                const SizedBox(height: 24),
                TextField(
                  key: const ValueKey('login-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey('login-password'),
                  controller: _password,
                  obscureText: _hidden,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _logIn(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _hidden ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _hidden ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('login-forgot'),
                    onPressed: _forgot,
                    child: const Text('Forgot password?'),
                  ),
                ),
                if (_info != null)
                  Text(
                    _info!,
                    key: const ValueKey('login-info'),
                    style: TextStyle(color: context.colors.success),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    key: const ValueKey('login-error'),
                    style: TextStyle(color: context.colors.danger),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    key: const ValueKey('login-submit'),
                    onPressed: _busy ? null : _logIn,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Log in'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const ValueKey('login-google'),
                    onPressed: _busy
                        ? null
                        : () => _run(widget.auth.logInWithGoogle),
                    icon: const Text(
                      'G',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    label: const Text('Continue with Google'),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'New to Clicksone? ',
                      style: TextStyle(color: context.colors.mutedText),
                    ),
                    TextButton(
                      key: const ValueKey('login-website'),
                      onPressed: () => openLink(clicksoneWebsite),
                      child: const Text('Get started on our website'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: wide
          ? Row(
              children: [
                const Expanded(child: _BrandPanel()),
                Expanded(child: form),
              ],
            )
          : form,
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(-0.4, -0.6),
        radius: 1.4,
        colors: [Color(0xFF60449B), Color(0xFF3A2870), Color(0xFF100D20)],
        stops: [0, 0.5, 1],
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Logo(dark: true),
          const Spacer(),
          const Text(
            'Your projects.\nYour team.\nOne place.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 40,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Follow your orders and talk to the ClicksOne Team: everything you '
            'see in the Clicksone app, on your computer.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(
          'assets/brand/clicksone-emblem.png',
          width: 38,
          height: 38,
          errorBuilder: (_, _, _) => const SizedBox(width: 38),
        ),
      ),
      const SizedBox(width: 10),
      Text(
        'Clicksone',
        style: TextStyle(
          color: dark ? Colors.white : context.colors.text,
          fontSize: 20,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}
