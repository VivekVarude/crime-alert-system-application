import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../services/supabase_service.dart';

class EmergencyHubScreen extends StatefulWidget {
  const EmergencyHubScreen({super.key});

  @override
  State<EmergencyHubScreen> createState() => _EmergencyHubScreenState();
}

class _EmergencyHubScreenState extends State<EmergencyHubScreen> {
  Position? position;
  Map<String, dynamic>? riskSnapshot;
  bool loading = true;
  String? locationError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      locationError = null;
    });

    try {
      final permission = await Geolocator.checkPermission();
      var allowed = permission == LocationPermission.always || permission == LocationPermission.whileInUse;
      if (!allowed) {
        final requested = await Geolocator.requestPermission();
        allowed = requested == LocationPermission.always || requested == LocationPermission.whileInUse;
      }

      if (!allowed) {
        locationError = 'Location permission is required for nearby safety tools.';
      } else {
       position = await Geolocator.getCurrentPosition(
           desiredAccuracy: LocationAccuracy.high,
           timeLimit: const Duration(seconds: 10),
         ).timeout(const Duration(seconds: 15), onTimeout: () => throw TimeoutException('Location fetch timed out'));
      }
    } catch (e) {
      locationError = e.toString();
    }

    if (mounted) setState(() => loading = false);
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String? get _locationLink {
    final pos = position;
    if (pos == null) return null;
    return 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Emergency Hub', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.red,
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                clipBehavior: Clip.antiAlias,
                children: [
                  _numbersGrid(),
                  const SizedBox(height: 14),
                  _locationActions(),
                  const SizedBox(height: 14),
                  _riskCard(),
                  const SizedBox(height: 14),
                  _nextSteps(),
                ],
              ),
            ),
    );
  }

  Widget _numbersGrid() {
    final numbers = [
      ('112', 'National Emergency', Icons.emergency),
      ('100', 'Police', Icons.local_police),
      ('108', 'Ambulance', Icons.medical_services),
      ('1091', 'Women Helpline', Icons.support_agent),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: numbers.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 116,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemBuilder: (_, index) {
        final item = numbers[index];
        return Card(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _copy(item.$1, '${item.$2} number copied'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item.$3, color: Colors.red, size: 24),
                  const Spacer(),
                  Text(item.$1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  Text(item.$2, style: const TextStyle(color: Colors.grey, fontSize: 13)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _locationActions() {
    final hasLocation = position != null;
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Location Tools', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (position != null)
              Text('${position!.latitude.toStringAsFixed(6)}, ${position!.longitude.toStringAsFixed(6)}', style: const TextStyle(color: Colors.grey))
            else
              Text(locationError ?? 'Location unavailable', style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    onPressed: hasLocation ? () => _copy(_locationLink!, 'Location link copied') : null,
                    icon: const Icon(Icons.share_location, size: 16),
                    label: const Text('Share Location', style: TextStyle(fontSize: 13)),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5B4BFF), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12)),
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: hasLocation ? _copyEmergencyInfo : null,
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy Info', style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: hasLocation ? () => _copy('Nearby police station: $_locationLink', 'Nearby police search copied') : null,
                    icon: const Icon(Icons.local_police, size: 16),
                    label: const Text('Police', style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: hasLocation ? () => _copy('Nearby hospital: $_locationLink', 'Nearby hospital search copied') : null,
                    icon: const Icon(Icons.local_hospital, size: 16),
                    label: const Text('Hospital', style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyEmergencyInfo() async {
    final text = [
      'Emergency numbers:',
      '112 National Emergency',
      '100 Police',
      '108 Ambulance',
      '1091 Women Helpline',
      if (_locationLink != null) 'My location: $_locationLink',
    ].join('\n');
    await _copy(text, 'Emergency info copied');
  }

  Widget _riskCard() {
    if (riskSnapshot == null) {
      return Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(locationError ?? 'Risk snapshot unavailable', style: const TextStyle(color: Colors.grey)),
        ),
      );
    }

    final risk = (riskSnapshot!['overall_risk'] ?? 'low').toString();
    final score = riskSnapshot!['total_score'] ?? 0;
    final count = riskSnapshot!['total_crimes'] ?? 0;
    final categories = Map<String, dynamic>.from(riskSnapshot!['category_case_counts'] ?? {});
    final color = risk == 'high' ? Colors.red : risk == 'moderate' ? Colors.orange : Colors.green;

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.radar, color: color),
                const SizedBox(width: 8),
                const Expanded(child: Text('Live Safety Snapshot', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                Chip(label: Text(risk.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 11)), backgroundColor: color, visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: 8),
            Text('$count nearby incidents, score $score', style: const TextStyle(color: Colors.grey)),
            if ((riskSnapshot!['category_alert'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(riskSnapshot!['category_alert'].toString(), style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
            if (categories.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: categories.entries.take(5).map((entry) {
                  return Chip(
                    label: Text('${entry.key}: ${entry.value}', style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nextSteps() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('What to do next', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Stay in a public, well-lit place. Call emergency services for immediate danger. Share your location with someone trusted. Use Need Help when responders should receive your location.'),
          ],
        ),
      ),
    );
  }
}
