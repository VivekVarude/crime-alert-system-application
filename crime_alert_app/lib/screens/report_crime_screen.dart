import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/supabase_service.dart';

class ReportCrimeScreen extends StatefulWidget {
  const ReportCrimeScreen({super.key});
  @override State<ReportCrimeScreen> createState() => _ReportCrimeScreenState();
}

class _ReportCrimeScreenState extends State<ReportCrimeScreen> {
  final title = TextEditingController();
  final desc = TextEditingController();
  final city = TextEditingController();
  final address = TextEditingController();
  String category = 'Theft';
  String severity = 'minor';
  bool loading = false;
  
  final categories = ['Theft', 'Assault', 'Burglary', 'Vandalism', 'Fraud', 'Harassment', 'Robbery', 'Other'];

  Future<void> _submit() async {
    var user = SupabaseService.currentUser;
    if (user == null) { 
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please login"))); 
      return; 
    }
    if (title.text.isEmpty || category.isEmpty) { 
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Fill required fields"))); 
      return; 
    }
    setState(() => loading = true);
    try {
      var pos = await Geolocator.getCurrentPosition();
      await SupabaseService.reportCrime(
        reporterId: user['id'], 
        title: title.text.trim(), 
        description: desc.text.trim(), 
        category: category, 
        severity: severity, 
        lat: pos.latitude, 
        lon: pos.longitude,
        city: city.text.trim().isEmpty ? null : city.text.trim(),
        address: address.text.trim().isEmpty ? null : address.text.trim(),
      );
      if (mounted) { 
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Report submitted!"))); 
        Navigator.pop(context); 
      }
    } catch (e) { 
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Report Crime"), backgroundColor: const Color(0xFFFFA726)),
      backgroundColor: const Color(0xFFFFF6E9),
      body: loading 
        ? const Center(child: CircularProgressIndicator()) 
        : SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text("Title *", style: TextStyle(fontWeight: FontWeight.w500)), const SizedBox(height: 8),
            TextField(controller: title, decoration: const InputDecoration(hintText: "Enter title")),
            const SizedBox(height: 16),
            const Text("Description", style: TextStyle(fontWeight: FontWeight.w500)), const SizedBox(height: 8),
            TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(hintText: "What happened?")),
            const SizedBox(height: 16),
            const Text("Category *", style: TextStyle(fontWeight: FontWeight.w500)), const SizedBox(height: 8),
            DropdownButtonFormField<String>(initialValue: category, items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) => setState(() => category = v ?? 'Theft')),
            const SizedBox(height: 16),
            const Text("Severity *", style: TextStyle(fontWeight: FontWeight.w500)), const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              ChoiceChip(label: const Text("Minor"), selected: severity == 'minor', selectedColor: Colors.green.withValues(alpha: 0.3), onSelected: (s) { if (s) setState(() => severity = 'minor'); }),
              ChoiceChip(label: const Text("Moderate"), selected: severity == 'moderate', selectedColor: Colors.orange.withValues(alpha: 0.3), onSelected: (s) { if (s) setState(() => severity = 'moderate'); }),
              ChoiceChip(label: const Text("Critical"), selected: severity == 'critical', selectedColor: Colors.red.withValues(alpha: 0.3), onSelected: (s) { if (s) setState(() => severity = 'critical'); }),
            ]),
            const SizedBox(height: 16),
            const Text("City", style: TextStyle(fontWeight: FontWeight.w500)), const SizedBox(height: 8),
            TextField(controller: city, decoration: const InputDecoration(hintText: "Enter city name")),
            const SizedBox(height: 16),
            const Text("Address", style: TextStyle(fontWeight: FontWeight.w500)), const SizedBox(height: 8),
            TextField(controller: address, decoration: const InputDecoration(hintText: "Enter address")),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _submit, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFA726), padding: const EdgeInsets.symmetric(vertical: 14)), child: const Text("Submit Report", style: TextStyle(color: Colors.white, fontSize: 16)))),
          ])),
    );
  }
}
