import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/supabase_service.dart';

class TipCrimeScreen extends StatefulWidget {
  const TipCrimeScreen({super.key});
  @override State<TipCrimeScreen> createState() => _TipCrimeScreenState();
}

class _TipCrimeScreenState extends State<TipCrimeScreen> {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final contactCtrl = TextEditingController();
  
  String category = 'general';
  String severity = 'moderate';
  bool isAnonymous = false;
  bool sending = false;

  Future<void> _submit() async {
    if (titleCtrl.text.isEmpty || descCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill title and description')));
      return;
    }
    
    setState(() => sending = true);
    
    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (e) {
      debugPrint("Location error: $e");
    }
    
    try {
      String? name;
      String? contact;
      
      if (isAnonymous) {
        if (nameCtrl.text.isNotEmpty) name = nameCtrl.text.trim();
        if (contactCtrl.text.isNotEmpty) contact = contactCtrl.text.trim();
      }
      
      await SupabaseService.submitTip(
        title: titleCtrl.text.trim(),
        description: descCtrl.text.trim(),
        category: category,
        severity: severity,
        lat: pos?.latitude ?? 16.7,  // Default Kolhapur
        lon: pos?.longitude ?? 74.2,
        isAnonymous: isAnonymous,
        reporterName: name,
        reporterContact: contact,
      );
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tip submitted!')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
    if (mounted) {
      setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Submit Tip"), backgroundColor: const Color(0xFFFFA726), elevation: 0),
      backgroundColor: const Color(0xFFFFF6E9),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label("Tip Title *"), const SizedBox(height: 6),
        TextField(controller: titleCtrl, decoration: _inputDecoration(hint: "Suspicious activity", icon: Icons.report_gmailerrorred)),
        const SizedBox(height: 18),
        _label("Description *"), const SizedBox(height: 6),
        TextField(controller: descCtrl, maxLines: 4, decoration: _inputDecoration(hint: "Describe what you observed...", icon: Icons.description)),
        const SizedBox(height: 18),
        _label("Category"), const SizedBox(height: 6),
        Wrap(spacing: 8, children: ['general', 'suspicious', 'safety', 'infrastructure'].map((c) => ChoiceChip(label: Text(c), selected: category == c, onSelected: (s) { if (s) setState(() => category = c); })).toList()),
        const SizedBox(height: 18),
        _label("Severity"), const SizedBox(height: 6),
        Wrap(spacing: 8, children: ['minor', 'moderate', 'critical'].map((s) => ChoiceChip(label: Text(s), selected: severity == s, onSelected: (sel) { if (sel) setState(() => severity = s); })).toList()),
        const SizedBox(height: 18),
        Card(color: Colors.white, child: SwitchListTile(
          title: const Text("Submit Anonymously"),
          subtitle: const Text("Your identity won't be shown"),
          value: isAnonymous,
          onChanged: (v) => setState(() => isAnonymous = v),
          activeThumbColor: const Color(0xFFFFA726),
        )),
        if (isAnonymous) ...[
          const SizedBox(height: 18),
          _label("Your Name (optional)"), const SizedBox(height: 6),
          TextField(controller: nameCtrl, decoration: _inputDecoration(hint: "Your name", icon: Icons.person)),
          const SizedBox(height: 18),
          _label("Contact (optional)"), const SizedBox(height: 6),
          TextField(controller: contactCtrl, keyboardType: TextInputType.phone, decoration: _inputDecoration(hint: "Phone or email", icon: Icons.contact_phone)),
        ],
        const SizedBox(height: 24),
        SizedBox(width: double.infinity, child: ElevatedButton(
          onPressed: sending ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFFA726),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: sending 
            ? const CircularProgressIndicator(color: Colors.white) 
            : const Text("Submit Tip", style: TextStyle(color: Colors.white, fontSize: 16)),
        )),
      ])),
    );
  }

  Widget _label(String t) => Text(t, style: const TextStyle(fontWeight: FontWeight.w600));
  InputDecoration _inputDecoration({required String hint, required IconData icon}) => InputDecoration(
    hintText: hint,
    prefixIcon: Icon(icon),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    filled: true,
    fillColor: Colors.white,
  );
}
