import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../services/danger_zone_service.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? mapController;
  LatLng userPos = const LatLng(16.7, 74.2);
  bool loading = true;
  bool locationLoaded = false;
  bool locationError = false;
  Set<Marker> markers = {};
  Set<Circle> circles = {};
  List<Map<String, dynamic>> allCrimes = [];
  List<Map<String, dynamic>> visibleCrimes = [];
  List<DangerZone> dangerZones = [];
  int radiusKm = 10;

  String overallRisk = 'low';
  String? categoryAlert;
  Map<String, int> categoryScores = {};
  int totalScore = 0;

  bool get isResponder {
    final role = (SupabaseService.currentUser?['role'] ?? '').toString().toLowerCase();
    return role == 'police' || role == 'admin';
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      allCrimes = await SupabaseService.getApprovedCrimes()
          .timeout(const Duration(seconds: 20), onTimeout: () => throw TimeoutException('Crime data fetch timed out'));
      debugPrint("Loaded ${allCrimes.length} crimes from DB");
    } catch (e) {
      debugPrint("Error loading crimes: $e");
    }

    if (!isResponder) {
      await _loadUserLocation();
    }

    if (isResponder) {
      visibleCrimes = allCrimes.map((c) => Map<String, dynamic>.from(c)).toList();
      LatLng? firstCrimePosition;
      for (final crime in visibleCrimes) {
        firstCrimePosition = _crimeLatLng(crime);
        if (firstCrimePosition != null) break;
      }
      if (!locationLoaded && firstCrimePosition != null) userPos = firstCrimePosition;
    } else {
      _filterLocalCrimes();
      await _loadLocalRiskData();
      await _loadDangerZones();
    }

    if (!mounted) return;
    setState(() => loading = false);
    _rebuildMapOverlays();
  }

  Future<void> _loadUserLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
         final position = await Geolocator.getCurrentPosition(
           desiredAccuracy: LocationAccuracy.high,
           timeLimit: const Duration(seconds: 10),
         ).timeout(const Duration(seconds: 15));
        userPos = LatLng(position.latitude, position.longitude);
        locationLoaded = true;
      } else {
        locationError = true;
      }
    } catch (e) {
      locationError = true;
      debugPrint("Location error: $e");
    }
  }

  Future<void> _loadLocalRiskData() async {
    if (!locationLoaded) return;
    try {
      final categoryRisk = await SupabaseService.calculateCategoryRisk(
        lat: userPos.latitude,
        lon: userPos.longitude,
        radiusKm: radiusKm,
        daysBack: 7,
      ).timeout(const Duration(seconds: 15), onTimeout: () => throw TimeoutException('Risk check timed out'));

      overallRisk = categoryRisk['overall_risk'] ?? 'low';
      categoryAlert = categoryRisk['category_alert'];
      categoryScores = Map<String, int>.from(categoryRisk['category_scores'] ?? {});
      totalScore = categoryRisk['total_score'] ?? 0;

      if (overallRisk == 'high') {
        NotificationService.showDangerAlert(
          title: 'HIGH RISK ZONE',
          body: categoryAlert ?? 'Multiple crimes in this area',
          latitude: userPos.latitude,
          longitude: userPos.longitude,
        );
      }
    } catch (e) {
      debugPrint("Risk check error: $e");
    }
  }

  Future<void> _loadDangerZones() async {
    if (!locationLoaded) return;
    try {
      final areaType = radiusKm <= 10 ? AreaType.village : AreaType.city;
      dangerZones = await DangerZoneService.detectDangerZones(
        userLat: userPos.latitude,
        userLon: userPos.longitude,
        areaType: areaType,
        searchRadiusMeters: radiusKm * 1000.0,
      ).timeout(const Duration(seconds: 20), onTimeout: () => throw TimeoutException('Danger zone detection timed out'));
    } catch (e) {
      debugPrint("Danger zone error: $e");
    }
  }

  void _filterLocalCrimes() {
    visibleCrimes = [];
    if (!locationLoaded) return;

    for (final crime in allCrimes) {
      final position = _crimeLatLng(crime);
      if (position == null) continue;

      final distance = _calculateDistance(
        userPos.latitude,
        userPos.longitude,
        position.latitude,
        position.longitude,
      );

      if (distance <= radiusKm) {
        final copy = Map<String, dynamic>.from(crime);
        copy['distance'] = distance.toStringAsFixed(1);
        visibleCrimes.add(copy);
      }
    }

    debugPrint("Crimes within ${radiusKm}km: ${visibleCrimes.length}");
  }

  void _rebuildMapOverlays() {
    markers = {};
    circles = {};

    if (!isResponder && locationLoaded) {
      markers.add(
        Marker(
          markerId: const MarkerId("user_location"),
          position: userPos,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: const InfoWindow(title: "You are here"),
        ),
      );
      _addRadiusCircle();
      _addDangerZoneCircles();
    }

    _addCrimeMarkers();
    if (mounted) setState(() {});
  }

  void _addRadiusCircle() {
    circles.add(
      Circle(
        circleId: const CircleId("radius"),
        center: userPos,
        radius: radiusKm * 1000.0,
        fillColor: const Color(0xFF7B6CFF).withValues(alpha: 0.15),
        strokeColor: const Color(0xFF7B6CFF),
        strokeWidth: 2,
      ),
    );
  }

  void _addDangerZoneCircles() {
    for (final zone in dangerZones) {
      if (!zone.isExceeded) continue;
      final fillColor = zone.severityLevel == 'HIGH'
          ? Colors.red.withValues(alpha: 0.25)
          : zone.severityLevel == 'MEDIUM'
              ? Colors.orange.withValues(alpha: 0.25)
              : Colors.yellow.withValues(alpha: 0.25);
      final strokeColor = zone.severityLevel == 'HIGH'
          ? Colors.red
          : zone.severityLevel == 'MEDIUM'
              ? Colors.orange
              : Colors.yellow;

      circles.add(
        Circle(
          circleId: CircleId("danger_${zone.id}"),
          center: LatLng(zone.centerLat, zone.centerLon),
          radius: zone.radiusMeters,
          fillColor: fillColor,
          strokeColor: strokeColor,
          strokeWidth: 3,
        ),
      );
    }
  }

  void _addCrimeMarkers() {
    for (final crime in visibleCrimes) {
      final position = _crimeLatLng(crime);
      if (position == null) continue;

      final severity = _severity(crime['severity']);
      final hue = severity == 'critical'
          ? BitmapDescriptor.hueRed
          : severity == 'moderate'
              ? BitmapDescriptor.hueOrange
              : BitmapDescriptor.hueGreen;
      final title = crime['title']?.toString() ?? 'Crime';
      final category = crime['category']?.toString() ?? 'Unknown';
      final distance = crime['distance'];

      markers.add(
        Marker(
          markerId: MarkerId(crime['id']?.toString() ?? UniqueKey().toString()),
          position: position,
          icon: BitmapDescriptor.defaultMarkerWithHue(hue),
          infoWindow: InfoWindow(
            title: title,
            snippet: isResponder || distance == null
                ? "$category | $severity"
                : "$category | $severity | $distance km away",
          ),
        ),
      );
    }
  }

  Future<void> _updateRadius(int km) async {
    setState(() {
      radiusKm = km;
      loading = true;
    });
    _filterLocalCrimes();
    await _loadLocalRiskData();
    await _loadDangerZones();
    if (!mounted) return;
    setState(() => loading = false);
    _rebuildMapOverlays();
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
    } catch (e) {
      debugPrint("WKB parse error: $e for hex: $hex");
    }

    return null;
  }

  String _severity(dynamic raw) {
    final value = (raw ?? 'minor').toString().toLowerCase();
    if (value.contains('critical')) return 'critical';
    if (value.contains('moderate')) return 'moderate';
    return 'minor';
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double r = 6371;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
            sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  double _toRadians(double deg) => deg * pi / 180;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isResponder ? "All Crime Map" : "Local Crime Map"),
        backgroundColor: const Color(0xFF7B6CFF),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(target: userPos, zoom: isResponder ? 10 : 12),
                  markers: markers,
                  circles: circles,
                  myLocationEnabled: !isResponder && locationLoaded,
                  myLocationButtonEnabled: !isResponder,
                  zoomControlsEnabled: true,
                  onMapCreated: (controller) => mapController = controller,
                ),
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.radar, color: Color(0xFF7B6CFF), size: 20),
                          const SizedBox(width: 8),
                          Text(
                            isResponder ? "Showing all crimes" : "Search:",
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          const Spacer(),
                          if (!isResponder)
                            DropdownButton<int>(
                              value: radiusKm,
                              underline: const SizedBox(),
                              items: [5, 10, 20]
                                  .map((km) => DropdownMenuItem(value: km, child: Text("$km km")))
                                  .toList(),
                              onChanged: (v) => _updateRadius(v ?? 10),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 20,
                  left: 16,
                  right: 16,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                isResponder
                                    ? "${visibleCrimes.length} total crimes"
                                    : "${visibleCrimes.length} crimes nearby",
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const Spacer(),
                              if (!isResponder) _riskBadge(overallRisk),
                            ],
                          ),
                          if (!isResponder && locationError) ...[
                            const SizedBox(height: 8),
                            const Text(
                              "Location permission is needed to show local crimes.",
                              style: TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ],
                          if (!isResponder && categoryAlert != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: overallRisk == 'high' ? Colors.red.shade50 : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                categoryAlert!,
                                style: TextStyle(
                                  color: overallRisk == 'high' ? Colors.red.shade700 : Colors.orange.shade700,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                          if (!isResponder && categoryScores.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text("Score: $totalScore", style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: categoryScores.entries
                                  .take(4)
                                  .map((e) => _categoryChip(e.key, e.value, totalScore))
                                  .toList(),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _dot(Colors.red, "Critical"),
                              const SizedBox(width: 12),
                              _dot(Colors.orange, "Moderate"),
                              const SizedBox(width: 12),
                              _dot(Colors.green, "Minor"),
                              if (!isResponder) ...[
                                const SizedBox(width: 12),
                                _dot(Colors.blue, "You"),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _dot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _riskBadge(String risk) {
    Color color;
    String text;
    switch (risk) {
      case 'high':
        color = Colors.red;
        text = 'HIGH';
        break;
      case 'moderate':
        color = Colors.orange;
        text = 'MODERATE';
        break;
      default:
        color = Colors.green;
        text = 'LOW';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color),
      ),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11)),
    );
  }

  Widget _categoryChip(String category, int score, int total) {
    final percentage = total > 0 ? (score / total * 100) : 0;
    final color = percentage >= 50
        ? Colors.red
        : percentage >= 30
            ? Colors.orange
            : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '${category.toUpperCase()}: $score',
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w500),
      ),
    );
  }
}
