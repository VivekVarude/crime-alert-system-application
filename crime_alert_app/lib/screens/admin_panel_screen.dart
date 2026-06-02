import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  List<Map<String, dynamic>> users = [];
  bool loading = true;
  String query = '';

  bool get _isAdmin => (SupabaseService.currentUser?['role'] ?? '').toString().toLowerCase() == 'admin';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      users = _isAdmin ? await SupabaseService.getAdminUsers() : [];
    } catch (e) {
      debugPrint('Admin users error: $e');
      users = [];
    }
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return users;
    return users.where((user) {
      return ['name', 'email', 'phone', 'role'].any((key) {
        return (user[key] ?? '').toString().toLowerCase().contains(q);
      });
    }).toList();
  }

  Future<void> _openUserForm([Map<String, dynamic>? user]) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => _UserFormSheet(user: user),
    );
    if (changed == true) _load();
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final id = user['id']?.toString();
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete user?'),
        content: Text('Remove ${user['name'] ?? user['email']} from the platform?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await SupabaseService.deleteAdminUser(id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User deleted')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete user: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Panel'), backgroundColor: const Color(0xFF7B6CFF)),
        body: const Center(child: Text('Admin access required')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Admin Panel', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF7B6CFF),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openUserForm(),
        icon: const Icon(Icons.person_add),
        label: const Text('Create User'),
        backgroundColor: const Color(0xFF5B4BFF),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    onChanged: (value) => setState(() => query = value),
                    decoration: InputDecoration(
                      hintText: 'Search users',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('${_filtered.length} users', style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 10),
                  if (_filtered.isEmpty) const Card(color: Colors.white, child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No users found')))),
                  ..._filtered.map(_userCard),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _userCard(Map<String, dynamic> user) {
    final self = user['id']?.toString() == SupabaseService.currentUser?['id']?.toString();
    final verified = user['is_verified'] == true;
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFEFF3FF),
                  child: Text((user['name'] ?? '?').toString().substring(0, 1).toUpperCase(), style: const TextStyle(color: Color(0xFF5B4BFF))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user['name']?.toString() ?? 'Unnamed user', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(user['email']?.toString() ?? '', style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
                Chip(label: Text((user['role'] ?? 'user').toString()), visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _miniChip(Icons.phone, user['phone']?.toString().isNotEmpty == true ? user['phone'].toString() : 'No phone'),
                _miniChip(Icons.cake, user['dob']?.toString().isNotEmpty == true ? user['dob'].toString() : 'No DOB'),
                _miniChip(verified ? Icons.verified : Icons.verified_outlined, verified ? 'Verified' : 'Unverified'),
                _miniChip(Icons.schedule, _formatDate(user['created_at'])),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: OutlinedButton.icon(onPressed: () => _openUserForm(user), icon: const Icon(Icons.edit), label: const Text('Edit'))),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: self ? null : () => _deleteUser(user),
                    icon: const Icon(Icons.delete),
                    label: const Text('Delete'),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xFFF5F7FB), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.grey),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF39406A))),
        ],
      ),
    );
  }

  String _formatDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return 'No date';
    final local = parsed.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

class _UserFormSheet extends StatefulWidget {
  final Map<String, dynamic>? user;

  const _UserFormSheet({this.user});

  @override
  State<_UserFormSheet> createState() => _UserFormSheetState();
}

class _UserFormSheetState extends State<_UserFormSheet> {
  late final TextEditingController name;
  late final TextEditingController email;
  late final TextEditingController phone;
  late final TextEditingController dob;
  late final TextEditingController password;
  late String role;
  late bool verified;
  bool saving = false;

  bool get editing => widget.user != null;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    name = TextEditingController(text: user?['name']?.toString() ?? '');
    email = TextEditingController(text: user?['email']?.toString() ?? '');
    phone = TextEditingController(text: user?['phone']?.toString() ?? '');
    dob = TextEditingController(text: user?['dob']?.toString() ?? '');
    password = TextEditingController();
    role = user?['role']?.toString() ?? 'citizen';
    verified = user?['is_verified'] == true;
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    dob.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty || email.text.trim().isEmpty || (!editing && password.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name, email, and password are required')));
      return;
    }

    setState(() => saving = true);
    try {
      if (editing) {
        await SupabaseService.updateAdminUser(
          id: widget.user!['id'].toString(),
          name: name.text.trim(),
          email: email.text.trim(),
          phone: phone.text.trim(),
          dob: dob.text.trim(),
          role: role,
          isVerified: verified,
          password: password.text.trim(),
        );
      } else {
        await SupabaseService.createAdminUser(
          name: name.text.trim(),
          email: email.text.trim(),
          password: password.text.trim(),
          phone: phone.text.trim(),
          dob: dob.text.trim(),
          role: role,
          isVerified: verified,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save user: $e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 18, right: 18, top: 18, bottom: MediaQuery.of(context).viewInsets.bottom + 18),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(editing ? 'Edit User' : 'Create User', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _field(name, 'Name', Icons.person),
            const SizedBox(height: 10),
            _field(email, 'Email', Icons.email),
            const SizedBox(height: 10),
            _field(phone, 'Phone', Icons.phone),
            const SizedBox(height: 10),
            _field(dob, 'Date of birth', Icons.cake),
            const SizedBox(height: 10),
            _field(password, editing ? 'New password (optional)' : 'Password', Icons.lock, obscure: true),
            const SizedBox(height: 12),
            const Text('Role', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['tourist', 'citizen', 'police', 'admin'].map((value) {
                return ChoiceChip(
                  label: Text(value),
                  selected: role == value,
                  onSelected: (_) => setState(() => role = value),
                );
              }).toList(),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Verified user'),
              value: verified,
              onChanged: (value) => setState(() => verified = value),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: saving ? null : _save,
                icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save),
                label: Text(editing ? 'Save Changes' : 'Create User'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5B4BFF), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, IconData icon, {bool obscure = false}) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
