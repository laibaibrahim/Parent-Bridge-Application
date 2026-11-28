import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import 'auth_components.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _rollNumberController = TextEditingController();
  final _facultyIdController = TextEditingController();
  final _assignedClassController = TextEditingController();
  UserRole _role = UserRole.parent;
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _studentIdController.dispose();
    _rollNumberController.dispose();
    _facultyIdController.dispose();
    _assignedClassController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isParent = _role == UserRole.parent;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sign Up',
          style: TextStyle(
            color: Color(0xFF172B4D),
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 360 ? 16 : 24,
              4,
              MediaQuery.sizeOf(context).width < 360 ? 16 : 24,
              24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrandHeader(
                    logoSize: 120,
                    showBrandName: false,
                    showTagline: false,
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Create your account',
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  RoleSelector(
                    role: _role,
                    onChanged: (role) => setState(() => _role = role),
                  ),
                  const SizedBox(height: 18),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        _field(_nameController, 'Full name'),
                        const SizedBox(height: 12),
                        _field(
                          _emailController,
                          'Email address',
                          keyboardType: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: _passwordValidator,
                        ),
                        const SizedBox(height: 12),
                        if (isParent) ...[
                          _field(_studentIdController, 'Student ID'),
                          const SizedBox(height: 12),
                          _field(_rollNumberController, 'Roll No.'),
                        ] else ...[
                          _field(_facultyIdController, 'Faculty ID'),
                          const SizedBox(height: 12),
                          _field(_assignedClassController, 'Assigned Class'),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _isSubmitting ? null : _createAccount,
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Create Account'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Already have an account? '),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Log In'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    bool required = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(
          label.contains('Email') ? Icons.email_outlined : Icons.badge_outlined,
        ),
      ),
      validator: !required
          ? null
          : switch (label) {
              'Email address' => _emailValidator,
              'Student ID' => _studentIdValidator,
              'Faculty ID' => _facultyIdValidator,
              'Assigned Class' => _classIdValidator,
              _ => _requiredValidator,
            },
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'This field is required';
    return null;
  }

  String? _emailValidator(String? value) {
    final requiredError = _requiredValidator(value);
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value!.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? _studentIdValidator(String? value) {
    final requiredError = _requiredValidator(value);
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$').hasMatch(value!.trim())) {
      return 'Use letters, numbers, hyphens, or underscores';
    }
    return null;
  }

  String? _classIdValidator(String? value) {
    final requiredError = _requiredValidator(value);
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$').hasMatch(value!.trim())) {
      return 'Use letters, numbers, hyphens, or underscores';
    }
    return null;
  }

  String? _facultyIdValidator(String? value) {
    final requiredError = _requiredValidator(value);
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^TCH\d{3,}$', caseSensitive: false).hasMatch(value!.trim())) {
      return 'Enter a Faculty ID such as TCH001';
    }
    return null;
  }

  String? _passwordValidator(String? value) {
    final requiredError = _requiredValidator(value);
    if (requiredError != null) return requiredError;
    if (value!.length < 6) return 'Use at least 6 characters';
    return null;
  }

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);
    try {
      final profile = await AuthService.createAccount(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        role: _role,
        studentId: _role == UserRole.parent
            ? _studentIdController.text.trim()
            : null,
        rollNumber: _role == UserRole.parent
            ? _rollNumberController.text.trim()
            : null,
        classId: _role == UserRole.teacher
            ? _assignedClassController.text.trim()
            : null,
        facultyId: _role == UserRole.teacher
            ? _facultyIdController.text.trim()
            : null,
      );
      if (mounted) {
        Navigator.pushReplacementNamed(
          context,
          profile.role == UserRole.parent ? '/parent-home' : '/teacher-home',
        );
      }
    } on FirebaseAuthException catch (error) {
      _showSignUpError(error.message ?? 'Unable to create the account.');
    } on FirebaseException catch (error) {
      _showSignUpError(error.message ?? 'Unable to save the account profile.');
    } on StateError catch (error) {
      _showSignUpError(error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSignUpError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
