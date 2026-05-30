import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:math';
import 'dart:typed_data';
import '../services/supabase_service.dart';
import 'map_screen.dart';
import 'report_crime_screen.dart';
import 'tip_crime_screen.dart';
import 'alerts_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List crimes = [];
  bool loading = true;
  LatLng? userPos;
  Map<String, int> severityStats = {};
  
  // Category risk data
  String overallRisk = 'low';
  String? dominantCategory;
  String? categoryAlert;
  String? safetyTip;
  Map<String, int> categoryScores = {};
  int radiusKm = 10;

  @override
  void initState() { super.initState(); _load(); }

  String _role() => (SupabaseService.currentUser?['role'] ?? 'citizen').toString().toLowerCase();

  Future<void> _load() async {
    setState(() => loading = true);
    var role = _role();
    try {
      // Get user location first
      LatLng? userLocation;
      if (_isLocalUserRole(role)) {
        try {
          var pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
          userLocation = LatLng(pos.latitude, pos.longitude);
        } catch (e) {
          debugPrint("Location error: $e");
        }
      }
      userPos = userLocation;
      
      var allCrimes = await SupabaseService.getApprovedCrimes();

      if (_isResponderRole(role)) {
        crimes = allCrimes;
      } else if (userLocation != null) {
        crimes = _filterCrimesInRadius(allCrimes, userLocation, radiusKm);
      } else {
        crimes = [];
      }
      
      debugPrint(_isResponderRole(role)
          ? "Dashboard: ${crimes.length} crimes across region"
          : "Dashboard: ${crimes.length} crimes within ${radiusKm}km");
      
      // Calculate severity stats from filtered crimes
      severityStats = {'critical': 0, 'moderate': 0, 'minor': 0, 'total': crimes.length};
      for (var c in crimes) {
        var sev = (c['severity'] ?? 'minor').toString().toLowerCase();
        if (sev.contains('critical')) {
          severityStats['critical'] = (severityStats['critical'] ?? 0) + 1;
        } else if (sev.contains('moderate')) severityStats['moderate'] = (severityStats['moderate'] ?? 0) + 1;
        else severityStats['minor'] = (severityStats['minor'] ?? 0) + 1;
      }
      
      // Calculate category-based risk
      if (userLocation != null) {
        final riskData = await SupabaseService.calculateCategoryRisk(
          lat: userLocation.latitude,
          lon: userLocation.longitude,
          radiusKm: radiusKm,
          daysBack: 7,
        );
        overallRisk = riskData['overall_risk'] ?? 'low';
        dominantCategory = riskData['dominant_category'];
        categoryAlert = riskData['category_alert'];
        categoryScores = Map<String, int>.from(riskData['category_scores'] ?? {});
        
        if (dominantCategory != null) {
          safetyTip = await SupabaseService.getSafetyTipForCategory(dominantCategory!);
        }
      }
    } catch (e) { debugPrint("Error: $e"); }
    if (!mounted) return;
    setState(() => loading = false);
  }

  bool _isResponderRole(String role) => role == 'police' || role == 'admin';
  bool _isLocalUserRole(String role) => role == 'tourist' || role == 'citizen' || role == 'user';

  List<Map<String, dynamic>> _filterCrimesInRadius(
    List<Map<String, dynamic>> source,
    LatLng center,
    int radius,
  ) {
    final local = <Map<String, dynamic>>[];
    for (final crime in source) {
      final position = _crimeLatLng(crime);
      if (position == null) continue;
      final distance = _calculateDistance(
        center.latitude,
        center.longitude,
        position.latitude,
        position.longitude,
      );
      if (distance <= radius) {
        final copy = Map<String, dynamic>.from(crime);
        copy['distance'] = distance.toStringAsFixed(1);
        local.add(copy);
      }
    }
    return local;
  }

  LatLng? _crimeLatLng(Map<String, dynamic> crime) {
    final loc = crime['location_text'] ?? crime['location'];
    if (loc is Map && loc['coordinates'] is List) {
      final coords = loc['coordinates'] as List;
      if (coords.length >= 2) {
        final lon = _asDouble(coords[0]);
        final lat = _asDouble(coords[1]);
        if (lat != null && lon != null) return LatLng(lat, lon);
      }
    } else if (loc is String) {
      final parsed = _parseLocationString(loc);
      if (parsed != null) return parsed;
    }

    final lat = _asDouble(crime['latitude'] ?? crime['lat']);
    final lon = _asDouble(crime['longitude'] ?? crime['lng'] ?? crime['lon']);
    if (lat != null && lon != null) return LatLng(lat, lon);
    return null;
  }

  double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  LatLng? _parseLocationString(String value) {
    final pointMatch = RegExp(
      r'POINT\s*\(\s*([-0-9.]+)[,\s]+([-0-9.]+)\s*\)',
      caseSensitive: false,
    ).firstMatch(value);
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
      final type = data.getUint32(1, endian);
      var offset = 5;
      if (type == 0x20000001 || type == 0xA0000001 || type == 0xE0000001 || type == 0x01000020) {
        offset += 4;
      }
      if (bytes.length < offset + 16) return null;

      final lon = data.getFloat64(offset, endian);
      final lat = data.getFloat64(offset + 8, endian);
      if (lat.isFinite && lon.isFinite) return LatLng(lat, lon);
    } catch (_) {}

    return null;
  }
  
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double R = 6371;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
        sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }
  
  double _toRadians(double deg) => deg * pi / 180;

  Map<String, int> _categoryCounts() {
    var m = <String, int>{};
    for (var c in crimes) { var cat = (c['category'] ?? 'unknown').toString(); m[cat] = (m[cat] ?? 0) + 1; }
    return m;
  }

  @override
  Widget build(BuildContext context) {
    var role = _role();
    var counts = _categoryCounts();
    var sevCounts = severityStats;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Crime Alert Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF7B6CFF),
        actions: [
          IconButton(icon: const Icon(Icons.warning_amber), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AlertsScreen()))),
          IconButton(icon: const Icon(Icons.logout), onPressed: () async { await SupabaseService.logout(); if (!mounted) return; Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false); }),
        ],
      ),
      floatingActionButton: _isLocalUserRole(role)
          ? FloatingActionButton.extended(backgroundColor: const Color(0xFFFFA726), icon: const Icon(Icons.lightbulb), label: const Text("Submit Tip"), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TipCrimeScreen())))
          : FloatingActionButton.extended(backgroundColor: const Color(0xFFFFA726), icon: const Icon(Icons.report), label: const Text("Report Crime"), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportCrimeScreen()))),
      body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [
        const SizedBox(height: 10),
        Text("Welcome, ${SupabaseService.currentUser?['name'] ?? "User"}", style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1F243B))),
        const SizedBox(height: 16),
        if (overallRisk == 'high' || overallRisk == 'moderate') _riskAlertCard(),
        if (overallRisk == 'high' || overallRisk == 'moderate') const SizedBox(height: 16),
        _summaryCard(role),
        if (!_isResponderRole(role)) ...[
          const SizedBox(height: 12),
          _radiusSelector(),
        ],
        const SizedBox(height: 20),
        _analyticsCard(sevCounts),
        const SizedBox(height: 20),
        _categoryCard(counts),
      ])),
    );
  }

  Widget _summaryCard(String role) {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Total Reports", style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 6),
          Text("${crimes.length}", style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Color(0xFF5B4BFF))),
          Text(_isResponderRole(role) ? "Across region" : "Within $radiusKm km radius", style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ])),
        ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MapScreen())), icon: const Icon(Icons.map), label: const Text("Open Map"), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5B4BFF), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)))),
      ])),
    );
  }

  Widget _radiusSelector() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.radar, color: Color(0xFF7B6CFF)),
            const SizedBox(width: 10),
            const Text("Area", style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            ...[5, 10, 20].map((km) => Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                label: Text("${km}km"),
                selected: radiusKm == km,
                onSelected: (_) {
                  setState(() => radiusKm = km);
                  _load();
                },
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _analyticsCard(Map<String, int> sevCounts) {
    final total = sevCounts['total'] ?? 0;
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        const Align(alignment: Alignment.centerLeft, child: Text("Crime Analytics (Severity)", style: TextStyle(color: Color(0xFF1F243B), fontWeight: FontWeight.bold))),
        const SizedBox(height: 12),
        if (total == 0)
          const Center(child: Text("No crime data available", style: TextStyle(color: Colors.grey)))
        else
          SizedBox(height: 160, child: Row(children: [
            Expanded(child: _SeverityPieChart(counts: sevCounts)),
            const SizedBox(width: 12),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              _legendDot("Minor", Colors.green, sevCounts['minor']),
              _legendDot("Moderate", Colors.orange, sevCounts['moderate']),
              _legendDot("Critical", Colors.red, sevCounts['critical']),
            ]))
          ])),
      ])),
    );
  }

  Widget _categoryCard(Map<String, int> counts) {
    final max = counts.values.isEmpty ? 1 : counts.values.reduce((a, b) => a > b ? a : b);
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        const Align(alignment: Alignment.centerLeft, child: Text("Crimes by Category", style: TextStyle(color: Color(0xFF1F243B), fontWeight: FontWeight.bold))),
        const SizedBox(height: 12),
        if (counts.isEmpty)
          const Center(child: Text("No category data", style: TextStyle(color: Colors.grey)))
        else
          ...counts.entries.map((e) => _categoryBar(e.key, e.value, max)),
      ])),
    );
  }

  Widget _legendDot(String label, Color color, int? count) {
    return Row(children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 6), Text("$label (${count ?? 0})", style: const TextStyle(color: Colors.grey))]);
  }

  Widget _riskAlertCard() {
    final color = overallRisk == 'high' ? Colors.red : Colors.orange;
    final icon = overallRisk == 'high' ? Icons.warning_rounded : Icons.info_rounded;
    final title = categoryAlert ??
        (overallRisk == 'high' ? 'High Risk Area' : 'Moderate Risk Area');
    
    return Card(
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
                      if (dominantCategory != null)
                        Text("Dominant: ${dominantCategory!.toUpperCase()}", style: TextStyle(color: color, fontSize: 14)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
                  child: Text(crimes.length.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            if (safetyTip != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline, color: Color(0xFF7B6CFF), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        safetyTip!,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF1F243B)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (categoryScores.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: categoryScores.entries.take(4).map((e) {
                  final pct = categoryScores.values.fold(0, (a, b) => a + b) > 0
                      ? (e.value / categoryScores.values.fold(0, (a, b) => a + b) * 100).round()
                      : 0;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: pct > 50 ? color.withValues(alpha: 0.2) : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text("${e.key.toUpperCase()}: $pct%", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: pct > 50 ? color : Colors.grey.shade700)),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _categoryBar(String label, int count, int max) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
      SizedBox(width: 90, child: Text(label, style: const TextStyle(color: Colors.grey))),
      Expanded(child: Stack(children: [
        Container(height: 10, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(8))),
        FractionallySizedBox(widthFactor: count / max, child: Container(height: 10, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF7B6CFF), Color(0xFF5B4BFF)]), borderRadius: BorderRadius.circular(8)))),
      ])),
      const SizedBox(width: 8),
      Text("$count", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF5B4BFF))),
    ]));
  }
}

class _SeverityPieChart extends StatelessWidget {
  final Map<String, int> counts;
  const _SeverityPieChart({required this.counts});
  @override
  Widget build(BuildContext context) {
    var total = (counts['minor'] ?? 0) + (counts['moderate'] ?? 0) + (counts['critical'] ?? 0);
    if (total == 0) return const Center(child: Text("No data", style: TextStyle(color: Colors.grey)));
    return CustomPaint(size: const Size(140, 140), painter: _PiePainter(counts));
  }
}

class _PiePainter extends CustomPainter {
  final Map<String, int> counts;
  _PiePainter(this.counts);
  @override
  void paint(Canvas canvas, Size size) {
    var total = (counts['minor'] ?? 0) + (counts['moderate'] ?? 0) + (counts['critical'] ?? 0);
    double start = -3.14159 / 2;
    var rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: size.width / 2.4);
    void drawSlice(Color color, int val) {
      if (val == 0) return;
      var sweep = (val / total) * 6.28318;
      canvas.drawArc(rect, start, sweep, true, Paint()..color = color);
      start += sweep;
    }
    drawSlice(Colors.green, counts['minor'] ?? 0);
    drawSlice(Colors.orange, counts['moderate'] ?? 0);
    drawSlice(Colors.red, counts['critical'] ?? 0);
  }
  @override bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
