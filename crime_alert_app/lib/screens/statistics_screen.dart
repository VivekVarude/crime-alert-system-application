import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});
  @override State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  bool loading = true;
  Map<String, int> stats = {};
  int total = 0;

  @override
  void initState() { super.initState(); loadStats(); }

  Future<void> loadStats() async {
    try { stats = await SupabaseService.getCrimeStats(); total = stats['total'] ?? 0; } catch (e) { debugPrint(e.toString()); }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Statistics'), backgroundColor: const Color(0xFF7B6CFF)),
      body: loading ? const Center(child: CircularProgressIndicator()) : SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(children: [
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.5, children: [
          _statCard('Total Crimes', total.toString(), Icons.report, Colors.purple),
          _statCard('High', (stats['critical'] ?? 0).toString(), Icons.dangerous, Colors.red),
          _statCard('Medium', (stats['moderate'] ?? 0).toString(), Icons.warning, Colors.orange),
          _statCard('Low', (stats['minor'] ?? 0).toString(), Icons.check_circle, Colors.green),
        ]),
        const SizedBox(height: 24),
        Container(
          height: 200,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Crimes by Severity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _simpleBar('High', stats['critical'] ?? 0, total, Colors.red),
            _simpleBar('Medium', stats['moderate'] ?? 0, total, Colors.orange),
            _simpleBar('Low', stats['minor'] ?? 0, total, Colors.green),
          ]),
        ),
      ])),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
        Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ]),
    );
  }

  Widget _simpleBar(String label, int count, int total, Color color) {
    var pct = total > 0 ? count / total : 0.0;
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label), Text('$count')]),
      const SizedBox(height: 4),
      Stack(children: [
        Container(height: 16, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(8))),
        FractionallySizedBox(widthFactor: pct, child: Container(height: 16, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)))),
      ]),
    ]));
  }
}