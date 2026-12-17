// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../services/auth_service.dart';
import '../utils/error_formatter.dart';
import '../utils/validators.dart';
import '../widgets/auth_form_chrome.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _agreeToPolicy = true;

  AuthService get _authService => widget.authService ?? AuthService();

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }
    if (!_agreeToPolicy) {
      _showSnackBar(
        'Please agree to the processing of Personal data to continue.',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final user = await _authService.signUpSession(
        _emailController.text.trim(),
        _passwordController.text,
        displayName: _fullNameController.text.trim(),
      );
      if (!mounted) return;
      if (user == null) {
        _showSnackBar('Unable to create your account right now.');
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

  void _showPrivacyDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Personal Data Processing'),
        content: const Text(
          'Your account email and profile metrics are stored securely in Firebase '
          'to sync your health goals. Meal logs, hydration entries, and step history '
          'are stored on your device. Meal photos sent for AI analysis are processed '
          'temporarily and not retained on the proxy server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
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
      context: 'SignUpScreen',
      fallback: 'Unable to create account. Please try again.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthSheetScaffold(
      heightFactor: 0.75,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Get Started',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2D3559),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _fullNameController,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              decoration: authFieldDecoration('Full name'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: authFieldDecoration('Email'),
              validator: Validators.validateEmail,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              decoration: authFieldDecoration('Password'),
              validator: Validators.validateNewPassword,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: true,
              decoration: authFieldDecoration('Confirm password'),
              validator: (value) => Validators.validatePasswordMatch(
                value,
                _passwordController.text,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Checkbox(
                  value: _agreeToPolicy,
                  activeColor: const Color(0xFF3D5BDB),
                  onChanged: (value) {
                    setState(() => _agreeToPolicy = value ?? true);
                  },
                ),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'I agree to the ',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 12,
                        ),
                      ),
                      InkWell(
                        onTap: _showPrivacyDialog,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            'processing of Personal data',
                            style: TextStyle(
                              color: Color(0xFF3D5BDB),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AuthSubmitButton(
              label: 'Sign up',
              isLoading: _isLoading,
              onPressed: _signUp,
            ),
            const SizedBox(height: 16),
            AuthSocialSection(
              title: 'Sign up with',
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
                const Text('Already have an account?'),
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
