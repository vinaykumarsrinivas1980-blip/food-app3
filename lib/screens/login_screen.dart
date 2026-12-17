// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../services/auth_service.dart';
import '../utils/error_formatter.dart';
import '../utils/validators.dart';
import '../widgets/auth_form_chrome.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _rememberMe = true;

  AuthService get _authService => widget.authService ?? AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    setState(() => _isLoading = true);
    try {
      final identifier = Validators.normalizeIdentifier(_emailController.text);
      final user = await _authService.signInSession(
        identifier,
        _passwordController.text,
      );
      if (!mounted) return;
      if (user == null) {
        _showSnackBar('Unable to sign in right now.');
        return;
      }
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.splash, (route) => false);
    } catch (error) {
      if (!mounted) return;
      _showSnackBar(_formatError(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final user = await _authService.signInWithGoogleSession();
      if (!mounted) return;
      if (user == null) {
        _showSnackBar('Unable to sign in with Google right now.');
        return;
      }
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.splash, (route) => false);
    } catch (error) {
      if (!mounted) return;
      _showSnackBar(_formatError(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onFacebookTap() {
    _showSnackBar(
      'Facebook sign-in is not configured yet. Please use Google, email, or Guest Preview.',
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatError(Object error) {
    return ErrorFormatter.toUserMessage(
      error,
      context: 'LoginScreen',
      fallback: 'Sign in failed. Please check your credentials and try again.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthSheetScaffold(
      heightFactor: 0.72,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Welcome back',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2D3559),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [
                AutofillHints.email,
                AutofillHints.telephoneNumber,
              ],
              decoration: authFieldDecoration('Email or mobile number'),
              validator: Validators.validateEmailOrPhone,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: authFieldDecoration('Password'),
              validator: Validators.validateRequiredPassword,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: _rememberMe,
                      activeColor: const Color(0xFF3D5BDB),
                      onChanged: (value) {
                        setState(() => _rememberMe = value ?? true);
                      },
                    ),
                    const Flexible(
                      child: Text(
                        'Remember me',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Color(0xFF6B7280)),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.accountRecovery),
                  child: const Text(
                    'Forgot password?',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AuthSubmitButton(
              label: 'Sign in',
              isLoading: _isLoading,
              onPressed: _signIn,
            ),
            const SizedBox(height: 16),
            AuthSocialSection(
              title: 'Sign in with',
              isLoading: _isLoading,
              onFacebookTap: _onFacebookTap,
              onGoogleTap: _signInWithGoogle,
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                const Text("Don't have an account?"),
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(context).pushNamed(AppRoutes.signUp),
                  child: const Text('Sign up'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
