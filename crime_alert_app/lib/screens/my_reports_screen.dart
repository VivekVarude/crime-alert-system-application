import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../services/supabase_service.dart';
import 'tip_crime_screen.dart';

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  List<Map<String, dynamic>> reports = [];
  bool loading = true;
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      reports = await SupabaseService.getMyTips();
    } catch (e) {
      debugPrint('My reports error: $e');
      reports = [];
    }
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    if (filter == 'all') return reports;
    return reports.where((r) => _status(r) == filter).toList();
  }

  int _count(String status) => reports.where((r) => _status(r) == status).length;

  String _status(Map<String, dynamic> report) {
    final raw = (report['status'] ?? 'pending').toString().toLowerCase();
    if (raw == 'verified') return 'approved';
    if (raw == 'rejected' || raw == 'dismissed') return 'denied';
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('My Reports', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF7B6CFF),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _header(),
                  const SizedBox(height: 14),
                  _summaryCards(),
                  const SizedBox(height: 14),
                  _filters(),
                  const SizedBox(height: 14),
                  if (_filtered.isEmpty) _emptyState(),
                  ..._filtered.map(_reportCard),
                ],
              ),
            ),
    );
  }

  Widget _header() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Track your submitted tips', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('See whether your tips are pending, approved, denied, or converted into cases.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TipCrimeScreen())).then((_) => _load()),
                icon: const Icon(Icons.add_alert),
                label: const Text('Create New Tip'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFA726), foregroundColor: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCards() {
    final items = [
      ('Total', reports.length, const Color(0xFF5B4BFF)),
      ('Pending', _count('pending'), Colors.orange),
      ('Approved', _count('approved'), Colors.green),
      ('Denied', _count('denied'), Colors.red),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 86,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemBuilder: (_, index) {
        final item = items[index];
        return Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.$1, style: const TextStyle(color: Colors.grey)),
                const Spacer(),
                Text('${item.$2}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: item.$3)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _filters() {
    return Wrap(
      spacing: 8,
      children: ['all', 'pending', 'approved', 'denied'].map((value) {
        return ChoiceChip(
          label: Text(value[0].toUpperCase() + value.substring(1)),
          selected: filter == value,
          onSelected: (_) => setState(() => filter = value),
        );
      }).toList(),
    );
  }

  Widget _emptyState() {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.assignment_outlined, size: 54, color: Color(0xFF7B6CFF)),
            const SizedBox(height: 12),
            const Text('No reports here yet', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('Submit a tip and it will appear here for tracking.', style: TextStyle(color: Colors.grey), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TipCrimeScreen())).then((_) => _load()),
              icon: const Icon(Icons.lightbulb),
              label: const Text('Submit Tip'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reportCard(Map<String, dynamic> report) {
    final status = _status(report);
    final position = _locationLatLng(report);
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(report['title']?.toString() ?? 'Untitled tip', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                _statusChip(status),
              ],
            ),
            const SizedBox(height: 8),
            Text(report['description']?.toString() ?? '', style: const TextStyle(color: Colors.black87)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _metaChip(Icons.category, report['category']?.toString() ?? 'general'),
                _metaChip(Icons.priority_high, report['severity']?.toString() ?? 'minor'),
                if (position != null) _metaChip(Icons.location_on, '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}'),
              ],
            ),
            const SizedBox(height: 10),
            Text('Reported ${_formatDate(report['reported_at'] ?? report['created_at'])}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
            if (report['moderated_at'] != null)
              Text('Moderated ${_formatDate(report['moderated_at'])}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
            if ((report['moderator_notes'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 10),
              _infoBox('Moderator notes', report['moderator_notes'].toString()),
            ],
            if (report['crime_id'] != null) ...[
              const SizedBox(height: 10),
              _infoBox('Outcome', 'Converted into case ${report['crime_id']}'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = status == 'approved' ? Colors.green : status == 'denied' ? Colors.red : Colors.orange;
    return Chip(
      label: Text(status.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 11)),
      backgroundColor: color,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _metaChip(IconData icon, String label) {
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

  Widget _infoBox(String title, String body) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFEFF3FF), borderRadius: BorderRadius.circular(8)),
      child: Text('$title: $body', style: const TextStyle(color: Color(0xFF39406A))),
    );
  }

  String _formatDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return value?.toString() ?? 'just now';
    final local = parsed.toLocal();
    return '${local.day}/${local.month}/${local.year}, ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  LatLng? _locationLatLng(Map<String, dynamic> report) {
    final lat = _asDouble(report['latitude'] ?? report['lat']);
    final lon = _asDouble(report['longitude'] ?? report['lng'] ?? report['lon']);
    if (lat != null && lon != null) return LatLng(lat, lon);
    final loc = report['location'] ?? report['location_text'];
    if (loc is String) return _parseLocationString(loc);
    if (loc is Map && loc['coordinates'] is List) {
      final coords = loc['coordinates'] as List;
      if (coords.length >= 2) {
        final parsedLon = _asDouble(coords[0]);
        final parsedLat = _asDouble(coords[1]);
        if (parsedLat != null && parsedLon != null) return LatLng(parsedLat, parsedLon);
      }
    }
    return null;
  }

  LatLng? _parseLocationString(String value) {
    final pointMatch = RegExp(r'POINT\s*\(\s*([-0-9.]+)[,\s]+([-0-9.]+)\s*\)', caseSensitive: false).firstMatch(value);
    if (pointMatch != null) {
      final lon = double.tryParse(pointMatch.group(1)!);
      final lat = double.tryParse(pointMatch.group(2)!);
      if (lat != null && lon != null) return LatLng(lat, lon);
    }
    final coordinateMatch = RegExp(r'([-0-9.]+)\s*,\s*([-0-9.]+)').firstMatch(value);
    if (coordinateMatch != null) {
      final lat = double.tryParse(coordinateMatch.group(1)!);
      final lon = double.tryParse(coordinateMatch.group(2)!);
      if (lat != null && lon != null) return LatLng(lat, lon);
    }
    return _parseWkbPoint(value);
  }

  LatLng? _parseWkbPoint(String hex) {
    final cleanHex = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (cleanHex.length < 42 || cleanHex.length.isOdd) return null;
    try {
      final bytes = Uint8List(cleanHex.length ~/ 2);
      for (var i = 0; i < bytes.length; i++) {
        bytes[i] = int.parse(cleanHex.substring(i * 2, i * 2 + 2), radix: 16);
      }
      final data = ByteData.view(bytes.buffer);
      final endian = bytes[0] == 0 ? Endian.big : Endian.little;
      var offset = 5;
      final type = data.getUint32(1, endian);
      if (type == 0x20000001 || type == 0xA0000001 || type == 0xE0000001 || type == 0x01000020) offset += 4;
      if (bytes.length < offset + 16) return null;
      final lon = data.getFloat64(offset, endian);
      final lat = data.getFloat64(offset + 8, endian);
      if (lat.isFinite && lon.isFinite) return LatLng(lat, lon);
    } catch (_) {}
    return null;
  }

  double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }
}
