import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/supabase_service.dart';
import '../services/location_service.dart';
import '../widgets/safety_city_art.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  bool showPw = false;

  Future<void> _login() async {
    if (email.text.isEmpty || password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter email and password')),
      );
      return;
    }
    setState(() => loading = true);
    final user = await SupabaseService.login(
      email: email.text.trim(),
      password: password.text.trim(),
    );
    if (!mounted) return;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid credentials')),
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
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low,
        );
        await SupabaseService.updateUserLocation(
          userId: user['id'],
          lat: pos.latitude,
          lon: pos.longitude,
        );
        LocationService.startTracking();
        debugPrint('Location updated');
      }
    } catch (e) {
      debugPrint('Location error (non-fatal): $e');
    }
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/home');
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FB),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > 720;
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 920 : 430),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: wide
                      ? Row(
                          children: [
                            const Expanded(child: _WelcomePanel()),
                            const SizedBox(width: 22),
                            Expanded(child: _LoginPanel(parent: this)),
                          ],
                        )
                      : Column(
                          children: [
                            const _WelcomePanel(),
                            const SizedBox(height: 18),
                            _LoginPanel(parent: this),
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9BA8BD)),
      prefixIcon: Icon(icon, color: const Color(0xFF8CA1C1)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF2F6FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFDDF0FF),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7AAAD6).withValues(alpha: 0.22),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: SafetyCityArt(height: 330)),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HELLO',
                  style: TextStyle(
                    color: Color(0xFF15234E),
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Stay aware, report faster, get help when it matters.',
                  style: TextStyle(color: Color(0xFF52647F), height: 1.35),
                ),
                const SizedBox(height: 190),
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.78),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: Color(0xFF29408E), size: 34),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Crime Alert',
                        style: TextStyle(
                          color: Color(0xFF15234E),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginPanel extends StatefulWidget {
  final _LoginScreenState parent;

  const _LoginPanel({required this.parent});

  @override
  State<_LoginPanel> createState() => _LoginPanelState();
}

class _LoginPanelState extends State<_LoginPanel> {
  bool showPw = false;

  @override
  Widget build(BuildContext context) {
    final parent = widget.parent;
    return Container(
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
            'Sign In',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF15234E),
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Access your safety dashboard',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF8A96AA)),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: parent.email,
            keyboardType: TextInputType.emailAddress,
            decoration: parent._inputDecoration(hint: 'Email', icon: Icons.email_outlined),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: parent.password,
            obscureText: !showPw,
            decoration: parent._inputDecoration(
              hint: 'Password',
              icon: Icons.lock_outline,
              suffixIcon: IconButton(
                icon: Icon(
                  showPw ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: const Color(0xFF8CA1C1),
                ),
                onPressed: () => setState(() => showPw = !showPw),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: parent.loading ? null : parent._login,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF253D8F),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
              ),
              child: parent.loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Sign In', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {},
            child: const Text('Forgot password?', style: TextStyle(color: Color(0xFF6D7890))),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text("Don't have an account?", style: TextStyle(color: Color(0xFF9BA8BD))),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/signup'),
                child: const Text('Sign Up', style: TextStyle(color: Color(0xFF253D8F), fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
