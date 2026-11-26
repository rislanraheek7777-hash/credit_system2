import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:credit_system/core/data/local/app_database.dart';
import 'package:credit_system/features/auth/data/daos/user_dao.dart';
import 'package:credit_system/features/auth/domain/models/app_user.dart';
import 'package:credit_system/features/shop/data/daos/shop_dao.dart';
import 'package:credit_system/features/shop/domain/models/shop_profile.dart';
import 'package:credit_system/core/permissions/app_permission.dart';

const String _duplicateAccountMessage =
    'An account with this email or phone number already exists. Please log in instead.';

class SignupScreen extends StatefulWidget {
  /// Optional database injection for isolated widget tests. When omitted, the
  /// shared [AppDatabase] singleton is used; its lifetime is owned by
  /// `AuthWrapper`, never by this screen. An injected database is owned by the
  /// caller and must be closed by it.
  final AppDatabase? database;

  const SignupScreen({super.key, this.database});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  AppDatabase? _db;
  UserDao? _userDao;
  ShopDao? _shopDao;

  @override
  void initState() {
    super.initState();
    _db = widget.database ?? AppDatabase();
    _userDao = UserDao(_db!);
    _shopDao = ShopDao(_db!);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }
    if (_userDao == null) return;

    setState(() => _isLoading = true);
    try {
      final email = _emailController.text.trim();
      final phone = _phoneController.text.trim();
      if (email.isEmpty && phone.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email or phone is required')),
        );
        setState(() => _isLoading = false);
        return;
      }
      final isEmail = email.isNotEmpty;
      final username = isEmail ? email : phone;
      final user = AppUser(
        id: const Uuid().v4(),
        shopId: 'default-shop',
        username: username,
        email: email.isEmpty ? null : email,
        phone: phone.isEmpty ? null : phone,
        fullName: _nameController.text.trim(),
        role: AppRole.shopOwner,
        isActive: true,
        sessionVersion: 1,
      );
      await _shopDao!.getShopById('default-shop').then((shop) async {
        if (shop == null) {
          await _shopDao!.createShop(ShopProfile(id: 'default-shop', name: 'Default Shop'));
        }
      });
      await _userDao!.createUserWithPassword(user, _passwordController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signup successful. Please login.')),
      );
      Navigator.of(context).pop();
    } on DuplicateUserException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(_duplicateAccountMessage)),
      );
    } catch (e) {
      // Keep internal failure details out of the UI. The full exception may
      // embed SQL parameters (including PII), so only log its type in debug.
      if (kDebugMode) {
        debugPrint('Signup failed: ${e.runtimeType}');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signup failed. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign Up')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                key: const Key('signup_name_field'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('signup_email_field'),
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('signup_phone_field'),
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('signup_password_field'),
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Password is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('signup_confirm_password_field'),
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm Password'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Confirm password is required' : null,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('signup_button'),
                  onPressed: _isLoading ? null : _signup,
                  child: _isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Sign Up'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
