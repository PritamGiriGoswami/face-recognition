import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';
import 'camera_screen.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _classController = TextEditingController();
  final _departmentController = TextEditingController();
  String? _base64Image;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _register() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (name.isEmpty) {
      _showError('Please enter your full name.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      _showError('Please enter a valid email address.');
      return;
    }
    if (password.isEmpty) {
      _showError('Please enter a password.');
      return;
    }
    if (password.length < 6) {
      _showError('Password must be at least 6 characters.');
      return;
    }
    if (password != confirmPassword) {
      _showError('Passwords do not match.');
      return;
    }
    if (_base64Image == null) {
      _showError('Please capture a face photo.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      final response = await ApiService.register(
        name,
        email,
        _base64Image!,
        className: _classController.text.trim(),
        department: _departmentController.text.trim(),
        password: password,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Success: ${response['name']} registered")));
        Navigator.pop(context);
      }
    } catch (e, st) {
      debugPrint('Registration error: $e\n$st');
      if (mounted) {
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showServerSettings() {
    final controller = TextEditingController(text: ApiService.customBaseUrl);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backend Server Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeslaTextField(
              controller: controller,
              labelText: 'Server URL / IP',
              prefixIcon: Icons.dns_outlined,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Current: ${ApiService.baseUrl}',
                style: const TextStyle(color: TeslaTheme.primary, fontSize: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final newUrl = controller.text.trim();
              final prefs = await SharedPreferences.getInstance();
              if (newUrl.isEmpty) {
                await prefs.remove('custom_backend_url');
                ApiService.setCustomBaseUrl('');
              } else {
                await prefs.setString('custom_backend_url', newUrl);
                ApiService.setCustomBaseUrl(newUrl);
              }
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Backend URL: ${ApiService.baseUrl}')),
                );
              }
            },
            child: const Text('Save', style: TextStyle(color: TeslaTheme.primary)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _classController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Register User', style: TextStyle(fontSize: 18)),
        actions: [
          IconButton(
            tooltip: 'Server Settings',
            onPressed: _isLoading ? null : _showServerSettings,
            icon: Icon(Icons.settings_outlined, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
      body: GlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeslaTextField(
                controller: _nameController,
                labelText: 'Full Name',
                prefixIcon: Icons.person_outline,
              ),
              const SizedBox(height: 16),
              TeslaTextField(
                controller: _emailController,
                labelText: 'Email Address',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              TeslaTextField(
                controller: _passwordController,
                labelText: 'Password',
                prefixIcon: Icons.lock_outline,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: scheme.onSurfaceVariant,
                  ),
                  onPressed: () => setState(
                    () => _obscurePassword = !_obscurePassword,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TeslaTextField(
                controller: _confirmPasswordController,
                labelText: 'Confirm Password',
                prefixIcon: Icons.lock_outline,
                obscureText: _obscureConfirmPassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: scheme.onSurfaceVariant,
                  ),
                  onPressed: () => setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TeslaTextField(
                controller: _classController,
                labelText: 'Class / Role',
                prefixIcon: Icons.school_outlined,
              ),
              const SizedBox(height: 16),
              TeslaTextField(
                controller: _departmentController,
                labelText: 'Department',
                prefixIcon: Icons.business_outlined,
              ),
              const SizedBox(height: 32),
              
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: _base64Image == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.face_retouching_natural,
                              size: 64, color: scheme.onSurfaceVariant),
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 48),
                            child: TeslaButton(
                              height: 44,
                              isSecondary: true,
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CameraScreen(
                                    onImageCaptured:
                                        (img, {livenessVerified = false}) =>
                                            setState(
                                              () => _base64Image = img,
                                            ),
                                  ),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.camera_alt_outlined, size: 18),
                                  SizedBox(width: 8),
                                  Text("Capture Face"),
                                ],
                              ),
                            ),
                          )
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_outline,
                              size: 64, color: TeslaTheme.success),
                          const SizedBox(height: 16),
                          const Text("Image Captured Successfully!",
                              style: TextStyle(
                                  color: TeslaTheme.success,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => setState(() => _base64Image = null),
                            child: const Text("Retake Photo", style: TextStyle(color: TeslaTheme.primary)),
                          )
                        ],
                      ),
              ),
              const SizedBox(height: 48),
              
              TeslaButton(
                onPressed: _isLoading ? null : _register,
                isLoading: _isLoading,
                child: const Text("Complete Registration"),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
