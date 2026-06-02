import 'package:flutter/material.dart';
import '../models/crime_model.dart';
import '../services/supabase_service.dart';

class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key});
  @override State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<CrimeModel> pendingCrimes = [];
  List<Map<String, dynamic>> pendingTips = [];
  bool loading = true;
  String? error;

  @override
  void initState() { 
    super.initState(); 
    _tabController = TabController(length: 2, vsync: this);
    loadPending();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> loadPending() async {
    setState(() { loading = true; error = null; });
    try {
      var m = await SupabaseService.getPendingCrimes();
      pendingCrimes = m.map((e) => CrimeModel.fromJson(e)).toList();
      pendingTips = await SupabaseService.getPendingTips();
    } catch (e) { error = e.toString(); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> approveCrime(CrimeModel c) async {
    try { 
      await SupabaseService.approveCrime(c.id); 
      pendingCrimes.removeWhere((x) => x.id == c.id); 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Approved'), backgroundColor: Colors.green)); 
      if (mounted) setState(() {});
    } catch (e) { 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> rejectCrime(CrimeModel c) async {
    try { 
      await SupabaseService.rejectCrime(c.id); 
      pendingCrimes.removeWhere((x) => x.id == c.id); 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rejected'), backgroundColor: Colors.orange)); 
      if (mounted) setState(() {});
    } catch (e) { 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> approveTip(Map<String, dynamic> tip) async {
    try { 
      await SupabaseService.approveTip(tip['id']); 
      pendingTips.removeWhere((x) => x['id'] == tip['id']); 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tip Approved'), backgroundColor: Colors.green)); 
      if (mounted) setState(() {});
    } catch (e) { 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> rejectTip(Map<String, dynamic> tip) async {
    final notesController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Reject Tip"),
        content: TextField(controller: notesController, decoration: const InputDecoration(hintText: "Rejection reason (optional)")), // Fixed: added const
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, notesController.text), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text("Reject")),
        ],
      ),
    );
    if (result != null) {
      try { 
        await SupabaseService.rejectTip(tip['id'], result); 
        pendingTips.removeWhere((x) => x['id'] == tip['id']); 
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tip Rejected'), backgroundColor: Colors.orange)); 
        if (mounted) setState(() {});
      } catch (e) { 
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Color _severityColor(dynamic s) {
    final str = s.toString().toLowerCase();
    if (str.contains('critical') || str.contains('high')) return Colors.red;
    if (str.contains('moderate') || str.contains('medium')) return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderation'),
        backgroundColor: const Color(0xFF7B6CFF),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          tabs: [
            Tab(text: "Crimes (${pendingCrimes.length})"),
            Tab(text: "Tips (${pendingTips.length})"),
          ],
        ),
      ),
      body: loading 
        ? const Center(child: CircularProgressIndicator())
        : error != null 
          ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(error!), const SizedBox(height: 16), ElevatedButton(onPressed: loadPending, child: const Text('Retry'))]))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildCrimesTab(),
                _buildTipsTab(),
              ],
            ),
    );
  }

  Widget _buildCrimesTab() {
    if (pendingCrimes.isEmpty) {
      return const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle, size: 64, color: Colors.green), SizedBox(height: 16), Text('No pending crimes')]));
    }
    return RefreshIndicator(onRefresh: loadPending, child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: pendingCrimes.length, itemBuilder: (c, i) {
      var crime = pendingCrimes[i];
      return Card(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), margin: const EdgeInsets.only(bottom: 16), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: _severityColor(crime.severity.name), borderRadius: BorderRadius.circular(4)), child: Text(crime.severity.name.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(4)), child: Text(crime.category, style: TextStyle(color: Colors.grey.shade700, fontSize: 12))),
        ]),
        const SizedBox(height: 12),
        Text(crime.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (crime.description.isNotEmpty) ...[const SizedBox(height: 8), Text(crime.description, style: TextStyle(color: Colors.grey.shade700))],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () => rejectCrime(crime), icon: const Icon(Icons.close, color: Colors.red), label: const Text('Reject', style: TextStyle(color: Colors.red)), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)))),
          const SizedBox(width: 16),
          Expanded(child: ElevatedButton.icon(onPressed: () => approveCrime(crime), icon: const Icon(Icons.check), label: const Text('Approve'), style: ElevatedButton.styleFrom(backgroundColor: Colors.green))),
        ]),
      ])));
    }));
  }

  Widget _buildTipsTab() {
    if (pendingTips.isEmpty) {
      return const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle, size: 64, color: Colors.green), SizedBox(height: 16), Text('No pending tips')]));
    }
    return RefreshIndicator(onRefresh: loadPending, child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: pendingTips.length, itemBuilder: (c, i) {
      var tip = pendingTips[i];
      return Card(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), margin: const EdgeInsets.only(bottom: 16), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: _severityColor(tip['severity']), borderRadius: BorderRadius.circular(4)), child: Text((tip['severity'] ?? 'minor').toString().toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(4)), child: Text(tip['category'] ?? 'general', style: TextStyle(color: Colors.grey.shade700, fontSize: 12))),
          const Spacer(),
          if (tip['is_anonymous'] == true) const Chip(label: Text("Anonymous", style: TextStyle(fontSize: 10)), padding: EdgeInsets.zero),
        ]),
        const SizedBox(height: 12),
        Text(tip['title'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (tip['description'] != null && tip['description'].toString().isNotEmpty) ...[const SizedBox(height: 8), Text(tip['description'], style: TextStyle(color: Colors.grey.shade700))],
        if (tip['reporter_name'] != null) ...[const SizedBox(height: 8), Text("Reporter: ${tip['reporter_name']}", style: TextStyle(color: Colors.grey.shade600, fontSize: 12))],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () => rejectTip(tip), icon: const Icon(Icons.close, color: Colors.red), label: const Text('Reject', style: TextStyle(color: Colors.red)), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)))),
          const SizedBox(width: 16),
          Expanded(child: ElevatedButton.icon(onPressed: () => approveTip(tip), icon: const Icon(Icons.check), label: const Text('Approve'), style: ElevatedButton.styleFrom(backgroundColor: Colors.green))),
        ]),
      ])));
    }));
  }
}
