import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';
import 'report_crime_screen.dart';
import 'tip_crime_screen.dart';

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
  int activeHelpCount = 0;
  Timer? helpPollTimer;
  String? preventionTip;
  bool _hasShownDangerNotification = false;

  static const Map<String, String> _categoryPreventionTips = {
    'theft': 'Keep valuables out of sight. Secure your phone and wallet. Avoid displaying cash in public.',
    'robbery': 'Stay alert at ATMs and deserted areas. Avoid walking alone after dark. Keep emergency contacts handy.',
    'assault': 'Travel in groups. Stick to well-lit, populated areas. Avoid shortcuts through isolated spots.',
    'burglary': 'Lock all doors and windows before leaving. Install motion sensor lights. Never leave spare keys outside.',
    'vandalism': 'Park in well-lit areas. Install security cameras. Report suspicious activity immediately.',
    'fraud': 'Never share OTPs or bank details. Verify caller identity. Avoid clicking unknown links.',
    'kidnapping': 'Share your live location with family. Avoid traveling alone at night. Vary your daily routes.',
    'murder': 'Extreme caution advised. Avoid high-risk areas. Travel with an escort. Inform police of suspicious activity.',
    'drug': 'Avoid suspicious neighborhoods. Report drug activity to authorities. Stay away from known hotspots.',
    'traffic': 'Follow traffic rules. Wear seatbelts and helmets. Avoid speeding and distracted driving.',
    'cybercrime': 'Use strong unique passwords. Enable two-factor authentication. Don\'t click on suspicious emails or links.',
    'domestic_violence': 'Reach out to helplines. Keep emergency numbers saved. Have a safety plan ready.',
    'sexual_harassment': 'Stay in groups. Use safety apps. Report incidents immediately. Keep pepper spray handy.',
    'pickpocketing': 'Keep bags zipped and in front. Don\'t keep phones in back pockets. Be aware of crowded areas.',
    'chain_snatching': 'Avoid wearing expensive jewelry in public. Stay aware of two-wheeler riders nearby.',
  };

  static const List<String> _safeZoneMessages = [
    'Your area is safe. Stay alert and enjoy your day!',
    'No significant crime detected nearby. Keep being aware of your surroundings.',
    'Low crime activity in your zone. Perfect time to explore — but stay vigilant!',
    'All clear in your area! Remember, safety is a habit, not a coincidence.',
    'Peaceful zone ahead. Stay cautious and carry on!',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _loadActiveHelpCount();
    helpPollTimer = Timer.periodic(const Duration(seconds: 15), (_) => _loadActiveHelpCount());
  }

  @override
  void dispose() {
    helpPollTimer?.cancel();
    super.dispose();
  }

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
        } else if (sev.contains('moderate')) {
          severityStats['moderate'] = (severityStats['moderate'] ?? 0) + 1;
        } else {
          severityStats['minor'] = (severityStats['minor'] ?? 0) + 1;
        }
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
          preventionTip = _categoryPreventionTips[dominantCategory!.toLowerCase()];
        }

        if (overallRisk == 'high' && !_hasShownDangerNotification) {
          _hasShownDangerNotification = true;
          NotificationService.showDangerAlert(
            title: categoryAlert ?? '⚠️ High Risk Zone',
            body: 'You are in a high-crime area. ${preventionTip ?? "Stay vigilant."}',
            latitude: userLocation.latitude,
            longitude: userLocation.longitude,
          );
        } else if (overallRisk == 'low' || overallRisk == 'moderate') {
          _hasShownDangerNotification = false;
        }
      }
    } catch (e) { debugPrint("Error: $e"); }
    if (!mounted) return;
    setState(() => loading = false);
  }

  Future<void> _loadActiveHelpCount() async {
    final role = _role();
    if (!_isResponderRole(role)) return;
    try {
      final count = await SupabaseService.getActiveHelpRequestCount();
      if (mounted) setState(() => activeHelpCount = count);
    } catch (e) {
      debugPrint('Help count error: $e');
    }
  }

  Future<void> _logout() async {
    await SupabaseService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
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
    final loc = crime['location'] ?? crime['location_text'];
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
      backgroundColor: const Color(0xFFEAF3FB),
      appBar: AppBar(
        title: const Text(
          'Crime Alert',
          style: TextStyle(color: Color(0xFF15234E), fontWeight: FontWeight.w800),
        ),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFFEAF3FB),
        foregroundColor: const Color(0xFF15234E),
        actions: [
          if (_isResponderRole(role))
            IconButton(
              icon: _helpIconWithBadge(),
              onPressed: () => Navigator.pushNamed(context, '/help-requests').then((_) => _loadActiveHelpCount()),
            )
          else
            IconButton(
              icon: const Icon(Icons.emergency_share),
              onPressed: () => Navigator.pushNamed(context, '/need-help'),
            ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      floatingActionButton: _isLocalUserRole(role)
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFFFF8A1F),
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.lightbulb_outline),
              label: const Text("Submit Tip"),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TipCrimeScreen())),
            )
          : FloatingActionButton.extended(
              backgroundColor: const Color(0xFFFF8A1F),
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.report_outlined),
              label: const Text("Report Crime"),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportCrimeScreen())),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            _dashboardHero(role),
            const SizedBox(height: 14),
            _safetyAlertsSection(),
            if (overallRisk == 'high' || overallRisk == 'moderate') ...[
              const SizedBox(height: 12),
              _riskAlertCard(),
            ],
            if (!_isResponderRole(role)) ...[
              const SizedBox(height: 14),
              _radiusSelector(),
            ],
            const SizedBox(height: 18),
            _quickActions(role),
            const SizedBox(height: 18),
            _analyticsCard(sevCounts),
            const SizedBox(height: 18),
            _categoryCard(counts),
          ],
        ),
      ),
    );
  }

  Widget _dashboardHero(String role) {
    final riskText = overallRisk[0].toUpperCase() + overallRisk.substring(1);
    final riskColor = overallRisk == 'high'
        ? const Color(0xFFFF4D4F)
        : overallRisk == 'moderate'
            ? const Color(0xFFFFA726)
            : const Color(0xFF1DBF73);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF253D8F), Color(0xFF446BE7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF253D8F).withValues(alpha: 0.28),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.shield_outlined, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Welcome, ${SupabaseService.currentUser?['name'] ?? "User"}",
                      style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      _isResponderRole(role) ? 'Responder command overview' : 'Your local safety snapshot',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _heroMetric('Reports', crimes.length.toString(), _isResponderRole(role) ? 'Across region' : 'Within $radiusKm km')),
              const SizedBox(width: 10),
              Expanded(child: _heroMetric('Risk', riskText, 'Current level', valueColor: riskColor)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value, String caption, {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12)),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(color: valueColor ?? Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(caption, style: TextStyle(color: Colors.white.withValues(alpha: 0.68), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _helpIconWithBadge() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(Icons.support_agent, color: activeHelpCount > 0 ? Colors.redAccent : null),
        if (activeHelpCount > 0)
          Positioned(
            right: -8,
            top: -8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              child: Text(
                activeHelpCount.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
  }

  Widget _safetyAlertsSection() {
    final isSafe = overallRisk == 'low';
    final riskColor = isSafe
        ? const Color(0xFF1DBF73)
        : overallRisk == 'high'
            ? const Color(0xFFFF4D4F)
            : const Color(0xFFFFA726);
    final riskIcon = isSafe ? Icons.shield : Icons.warning_rounded;
    final riskLabel = isSafe ? 'Safe Zone' : overallRisk == 'high' ? 'High Risk' : 'Moderate Risk';
    final msg = isSafe
        ? _safeZoneMessages[DateTime.now().second % _safeZoneMessages.length]
        : preventionTip;

    return Card(
      color: Colors.white,
      shadowColor: riskColor.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: riskColor.withValues(alpha: 0.3), width: 1.2),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: riskColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(riskIcon, color: riskColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        riskLabel,
                        style: TextStyle(
                          color: riskColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        isSafe
                            ? 'Within $radiusKm km radius'
                            : 'Dominant: ${dominantCategory?.toUpperCase() ?? "Unknown"}',
                        style: TextStyle(
                          color: riskColor.withValues(alpha: 0.7),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: riskColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.radar, size: 14, color: riskColor),
                      const SizedBox(width: 4),
                      Text(
                        '$radiusKm km',
                        style: TextStyle(
                          color: riskColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (msg != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSafe
                      ? const Color(0xFF1DBF73).withValues(alpha: 0.06)
                      : const Color(0xFF5B4BFF).withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSafe
                        ? const Color(0xFF1DBF73).withValues(alpha: 0.15)
                        : const Color(0xFF5B4BFF).withValues(alpha: 0.15),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isSafe ? Icons.emoji_objects_outlined : Icons.lightbulb_outline,
                      color: isSafe ? const Color(0xFF1DBF73) : const Color(0xFF5B4BFF),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        msg,
                        style: TextStyle(
                          fontSize: 13,
                          color: isSafe
                              ? const Color(0xFF1DBF73).withValues(alpha: 0.85)
                              : const Color(0xFF1F243B),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (categoryScores.isNotEmpty && overallRisk != 'low') ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              const Text(
                'Crime Breakdown',
                style: TextStyle(
                  color: Color(0xFF15234E),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: categoryScores.entries.map((e) {
                  final total = categoryScores.values.fold(0, (a, b) => a + b);
                  final pct = total > 0 ? (e.value / total * 100).round() : 0;
                  final isDominant = e.key == dominantCategory;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isDominant
                          ? riskColor.withValues(alpha: 0.15)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: isDominant
                          ? Border.all(color: riskColor.withValues(alpha: 0.3))
                          : null,
                    ),
                    child: Text(
                      '${e.key.toUpperCase()} $pct%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isDominant ? FontWeight.w800 : FontWeight.w500,
                        color: isDominant ? riskColor : Colors.grey.shade600,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _quickActions(String role) {
    final responder = _isResponderRole(role);
    final admin = role == 'admin';
    final actions = <_HomeAction>[
      _HomeAction('Crime Map', Icons.map, Colors.green, '/map'),
      if (!responder) _HomeAction('Emergency Hub', Icons.health_and_safety, Colors.red, '/emergency'),
      if (!responder) _HomeAction('Need Help', Icons.emergency_share, Colors.red, '/need-help'),
      if (!responder) _HomeAction('My Reports', Icons.assignment, const Color(0xFF5B4BFF), '/my-reports'),
      if (!responder) _HomeAction('Report Tip', Icons.lightbulb, const Color(0xFFFFA726), '/submit-tip'),
      if (responder) _HomeAction('Help Requests', Icons.support_agent, activeHelpCount > 0 ? Colors.red : const Color(0xFF5B4BFF), '/help-requests', badge: activeHelpCount),
      if (responder) _HomeAction('Tip Moderation', Icons.fact_check, const Color(0xFF5B4BFF), '/moderation'),
      if (responder) _HomeAction('Manage Crimes', Icons.report, const Color(0xFFFFA726), '/report-crime'),
      if (responder) _HomeAction('Statistics', Icons.bar_chart, Colors.green, '/statistics'),
      if (admin) _HomeAction('Admin Panel', Icons.admin_panel_settings, const Color(0xFF1F243B), '/admin-panel'),
    ];

    return Card(
      color: Colors.white,
      shadowColor: const Color(0xFF233B77).withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Quick Actions', style: TextStyle(color: Color(0xFF15234E), fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: actions.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 100,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemBuilder: (_, index) {
                final action = actions[index];
                return InkWell(
                  onTap: () => Navigator.pushNamed(context, action.route).then((_) => _loadActiveHelpCount()),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: action.badge > 0 ? Colors.red.withValues(alpha: 0.08) : const Color(0xFFF2F6FA),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: action.badge > 0 ? Colors.red : const Color(0xFFE4ECF5)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: action.color.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(action.icon, color: action.color, size: 18),
                            ),
                            if (action.badge > 0)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: Colors.red,
                                  child: Text('${action.badge}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          action.label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF25314D), fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _radiusSelector() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.radar, color: Color(0xFF253D8F)),
            const SizedBox(width: 10),
            const Text("Area", style: TextStyle(color: Color(0xFF15234E), fontWeight: FontWeight.w800)),
            const Spacer(),
            ...[5, 10, 20].map((km) => Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                label: Text("${km}km"),
                selected: radiusKm == km,
                selectedColor: const Color(0xFF253D8F),
                labelStyle: TextStyle(
                  color: radiusKm == km ? Colors.white : const Color(0xFF6D7890),
                  fontWeight: FontWeight.w700,
                ),
                backgroundColor: const Color(0xFFF2F6FA),
                side: BorderSide.none,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      elevation: 0,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        const Align(alignment: Alignment.centerLeft, child: Text("Crime Analytics", style: TextStyle(color: Color(0xFF15234E), fontSize: 17, fontWeight: FontWeight.w800))),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      elevation: 0,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        const Align(alignment: Alignment.centerLeft, child: Text("Crimes by Category", style: TextStyle(color: Color(0xFF15234E), fontSize: 17, fontWeight: FontWeight.w800))),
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

class _HomeAction {
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  final int badge;

  const _HomeAction(this.label, this.icon, this.color, this.route, {this.badge = 0});
}
