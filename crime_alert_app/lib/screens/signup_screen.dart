import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/supabase_service.dart';
import '../services/location_service.dart';
import '../widgets/safety_city_art.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  String role = 'citizen';
  bool loading = false;

  Future<void> _signup() async {
    if (name.text.isEmpty || email.text.isEmpty || password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fill required fields')),
      );
      return;
    }
    setState(() => loading = true);
    final user = await SupabaseService.register(
      name: name.text.trim(),
      phone: phone.text.trim(),
      email: email.text.trim(),
      password: password.text.trim(),
      role: role,
    );
    if (!mounted) return;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registration failed')),
      );
      setState(() => loading = false);
      return;
    }
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition();
        await SupabaseService.updateUserLocation(
          userId: user['id'],
          lat: pos.latitude,
          lon: pos.longitude,
        );
        LocationService.startTracking();
      }
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/home');
    setState(() => loading = false);
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF8A96AA)),
      prefixIcon: Icon(icon, color: const Color(0xFF8CA1C1)),
      filled: true,
      fillColor: const Color(0xFFF2F6FA),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FB),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Container(
                    height: 190,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7AAAD6).withValues(alpha: 0.18),
                          blurRadius: 22,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: const SafetyCityArt(height: 190),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF233B77).withValues(alpha: 0.12),
                          blurRadius: 28,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Create Account',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF15234E),
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Join as a citizen or tourist',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF8A96AA)),
                        ),
                        const SizedBox(height: 22),
                        TextField(controller: name, decoration: _inputDecoration('Full Name', Icons.person_outline)),
                        const SizedBox(height: 12),
                        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: _inputDecoration('Phone (optional)', Icons.phone_outlined)),
                        const SizedBox(height: 12),
                        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: _inputDecoration('Email', Icons.email_outlined)),
                        const SizedBox(height: 12),
                        TextField(controller: password, obscureText: true, decoration: _inputDecoration('Password', Icons.lock_outline)),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(child: _roleButton('tourist', 'Tourist', Icons.luggage_outlined)),
                            const SizedBox(width: 10),
                            Expanded(child: _roleButton('citizen', 'Citizen', Icons.home_outlined)),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: loading ? null : _signup,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF253D8F),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                            ),
                            child: loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Text('Sign Up', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Already have an account? Sign In', style: TextStyle(color: Color(0xFF253D8F))),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleButton(String value, String label, IconData icon) {
    final selected = role == value;
    return InkWell(
      onTap: () => setState(() => role = value),
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF253D8F) : const Color(0xFFF2F6FA),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? Colors.white : const Color(0xFF6D7890)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF6D7890),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
