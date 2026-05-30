import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = SupabaseService.currentUser;
    final role = (user?['role'] ?? 'user').toString();
    
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(title: const Text('Profile', style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: const Color(0xFF7B6CFF)),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(children: [
        const SizedBox(height: 20),
        CircleAvatar(radius: 50, backgroundColor: const Color(0xFF7B6CFF), child: Text((user?['name'] ?? 'U')[0].toString().toUpperCase(), style: const TextStyle(fontSize: 36, color: Colors.white, fontWeight: FontWeight.bold))),
        const SizedBox(height: 16),
        Text(user?['name'] ?? 'User', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1F243B))),
        const SizedBox(height: 4),
        Chip(label: Text(role.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12)), backgroundColor: _roleColor(role)),
        const SizedBox(height: 30),
        Card(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          _profileRow(Icons.email, 'Email', user?['email'] ?? '-'),
          const Divider(),
          _profileRow(Icons.phone, 'Phone', user?['phone'] ?? 'Not provided'),
          const Divider(),
          _profileRow(Icons.verified_user, 'Verified', user?['is_verified'] == true ? 'Yes' : 'No'),
          const Divider(),
          _profileRow(Icons.calendar_today, 'Joined', _formatDate(user?['created_at'])),
        ]))),
        const SizedBox(height: 24),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () async { await SupabaseService.logout(); if (!context.mounted) return; Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false); }, icon: const Icon(Icons.logout), label: const Text('Logout'), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)))),
      ])),
    );
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin': return Colors.red;
      case 'police': return Colors.blue;
      case 'tourist': return Colors.orange;
      default: return Colors.green;
    }
  }

  String _formatDate(dynamic dateStr) {
    if (dateStr == null) return '-';
    try {
      final dt = DateTime.parse(dateStr.toString());
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return '-'; }
  }

  Widget _profileRow(IconData icon, String label, String value) {
    return Row(children: [Icon(icon, color: const Color(0xFF7B6CFF), size: 20), const SizedBox(width: 12), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)), Text(value, style: const TextStyle(fontSize: 16, color: Color(0xFF1F243B)))]), const Spacer()]);
  }
}
