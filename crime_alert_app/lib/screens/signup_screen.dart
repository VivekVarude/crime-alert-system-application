import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/supabase_service.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override State<SignupScreen> createState() => _SignupScreenState();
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill required fields')));
      return;
    }
    setState(() => loading = true);
    var user = await SupabaseService.register(name: name.text.trim(), phone: phone.text.trim(), email: email.text.trim(), password: password.text.trim(), role: role);
    if (user == null) {
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registration failed'))); }
      setState(() => loading = false);
      return;
    }
    try {
      var pos = await Geolocator.getCurrentPosition();
      await SupabaseService.updateUserLocation(userId: user['id'], lat: pos.latitude, lon: pos.longitude);
    } catch (_) {}
    if (mounted) { Navigator.pushReplacementNamed(context, '/home'); }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account'), backgroundColor: const Color(0xFF7B6CFF)),
      body: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
        Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: const Color(0xFF1F243B), borderRadius: BorderRadius.circular(20)), child: Column(children: [
          const Text('Sign Up', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          const Text('Create your account', style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 20),
          TextField(controller: name, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Full Name', labelStyle: TextStyle(color: Colors.white70), prefixIcon: Icon(Icons.person, color: Colors.white54))),
          const SizedBox(height: 12),
          TextField(controller: phone, keyboardType: TextInputType.phone, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Phone (optional)', labelStyle: TextStyle(color: Colors.white70), prefixIcon: Icon(Icons.phone, color: Colors.white54))),
          const SizedBox(height: 12),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Email', labelStyle: TextStyle(color: Colors.white70), prefixIcon: Icon(Icons.email, color: Colors.white54))),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: true, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Password', labelStyle: TextStyle(color: Colors.white70), prefixIcon: Icon(Icons.lock, color: Colors.white54))),
          const SizedBox(height: 16),
          const Text('I am a:', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text("Tourist"), selected: role == 'tourist', selectedColor: Colors.orange.withValues(alpha: 0.3), onSelected: (s) { if (s) setState(() => role = 'tourist'); }),
            ChoiceChip(label: const Text("Citizen"), selected: role == 'citizen', selectedColor: Colors.green.withValues(alpha: 0.3), onSelected: (s) { if (s) setState(() => role = 'citizen'); }),
          ]),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: loading ? null : _signup, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B6B), padding: const EdgeInsets.symmetric(vertical: 14)), child: loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Create Account', style: TextStyle(color: Colors.white, fontSize: 16)))),
        ])),
      ])),
    );
  }
}
