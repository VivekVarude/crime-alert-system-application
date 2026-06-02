// lib/services/supabase_service.dart
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants.dart';

class SupabaseService {
  static late final SupabaseClient client;

  /// Row from `users` table for the logged-in user
  static Map<String, dynamic>? currentUser;

  /// Call this once in main()
  static Future<void> init() async {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
    client = Supabase.instance.client;
  }

  // ───────────────── LOGIN (plain password in password_hash) ─────────────────
  static Future<Map<String, dynamic>?> login({
    required String email,
    required String password,
  }) async {
    final res = await client
        .from('users')
        .select()
        .eq('email', email)
        .eq('password_hash', password)
        .maybeSingle();

    if (res == null) return null;
    currentUser = Map<String, dynamic>.from(res);
    return currentUser;
  }

// ───────────────── REGISTER (app side only) ─────────────────
  static Future<Map<String, dynamic>?> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String role = 'citizen',
  }) async {
    final publicRole = role == 'citizen' ? 'citizen' : 'tourist';
    final inserted = await client
        .from('users')
        .insert({
          'name': name,
          'phone': phone,
          'email': email,
          'password_hash': password,
          'role': publicRole,
        })
        .select()
        .maybeSingle();

    if (inserted == null) return null;
    currentUser = Map<String, dynamic>.from(inserted);
    return currentUser;
  }

// ───────────────── FCM TOKEN ─────────────────
  static Future<void> saveFCMToken(String userId, String token) async {
    await client.from('user_fcm_tokens').upsert({
      'user_id': userId,
      'fcm_token': token,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id');
  }

  static Future<void> saveCurrentUserFCMToken(String token) async {
    if (currentUser != null) {
      await saveFCMToken(currentUser!['id'], token);
    }
  }

  static Future<List<Map<String, dynamic>>> getNearbyUsersFCMTokens(
    double lat,
    double lon, {
    int radiusMeters = 5000,
  }) async {
    try {
      final res = await client.rpc(
        'get_nearby_user_tokens',
        params: {'lat': lat, 'lon': lon, 'radius': radiusMeters},
      );
      if (res is List) return List<Map<String, dynamic>>.from(res);
    } catch (_) {}
    return [];
  }

  // ───────────────── LOGOUT ─────────────────
  static Future<void> logout() async {
    try {
      await client.auth.signOut();
    } catch (_) {}
    currentUser = null;
  }

  // ───────────────── UPDATE USER LOCATION ─────────────────
  static Future<void> updateUserLocation({
    required String userId,
    required double lat,
    required double lon,
    double? accuracy,
  }) async {
    await client.from('users').update({
      'current_location': 'POINT($lon $lat)',
      'location_updated_at': DateTime.now().toIso8601String(),
    }).eq('id', userId);

    // Optional: location history
    try {
      await client.from('user_location_log').insert({
        'user_id': userId,
        'location': 'POINT($lon $lat)',
        'accuracy': accuracy,
        'recorded_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }

// ───────────────── CRIME DATA ─────────────────
static Future<List<Map<String, dynamic>>> getCrimes() async {
  final res = await client
      .from('crime_data')
      .select('*, location_text:location')
      .order('created_at', ascending: false)
      .limit(500);
  return List<Map<String, dynamic>>.from(res);
}

static Future<List<Map<String, dynamic>>> getApprovedCrimes() async {
  // First try verified status
  var res = await client
      .from('crime_data')
      .select('*, location_text:location')
      .eq('status', 'verified')
      .order('created_at', ascending: false)
      .limit(500);
  
  List<Map<String, dynamic>> crimes = List<Map<String, dynamic>>.from(res);
  
  // If no verified crimes, also include reported (for testing)
  if (crimes.isEmpty) {
    res = await client
        .from('crime_data')
        .select('*, location_text:location')
        .order('created_at', ascending: false)
        .limit(500);
    crimes = List<Map<String, dynamic>>.from(res);
  }
  
  return crimes;
}

static Future<List<Map<String, dynamic>>> getPendingCrimes() async {
  final res = await client
      .from('crime_data')
      .select()
      .eq('status', 'reported')
      .order('created_at', ascending: false)
      .limit(500);
  return List<Map<String, dynamic>>.from(res);
}

  static Future<void> reportCrime({
    required String reporterId,
    required String title,
    required String description,
    required String category,
    required String severity,
    required double lat,
    required double lon,
    String? city,
    String? address,
  }) async {
    await client.from('crime_data').insert({
      'reporter_id': reporterId,
      'title': title,
      'description': description,
      'category': category,
      'severity': severity,
      'status': 'reported',
      'city': city,
      'address': address,
      'location': 'POINT($lon $lat)',
      'incident_time': DateTime.now().toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<void> approveCrime(String crimeId) async {
    // Get crime details before updating
    final crime = await client.from('crime_data').select().eq('id', crimeId).maybeSingle();
    if (crime == null) return;
    
    await client.from('crime_data').update({
      'status': 'verified',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', crimeId);
    
    // Notify nearby users after verification
    double lat = 0, lon = 0;
    final loc = crime['location'];
    if (loc is String) {
      final coords = loc.toString().replaceAll('POINT(', '').replaceAll(')', '').split(' ');
      if (coords.length >= 2) {
        lon = double.tryParse(coords[0]) ?? 0;
        lat = double.tryParse(coords[1]) ?? 0;
      }
    }
    
    if (lat != 0 && lon != 0) {
      await notifyNearbyUsers(
        lat: lat,
        lon: lon,
        crimeTitle: crime['title'] ?? 'New crime',
        radiusMeters: 5000,
      );
    }
  }

  static Future<void> rejectCrime(String crimeId) async {
    await client.from('crime_data').update({
      'status': 'dismissed',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', crimeId);
  }

  static Future<Map<String, dynamic>?> getApprovedCrimeById(String crimeId) async {
    final res = await client
        .from('crime_data')
        .select()
        .eq('id', crimeId)
        .eq('status', 'verified')
        .maybeSingle();
    return res;
  }

// ───────────────── ANONYMOUS_TIPS (Tourist + Citizen) ─────────────────
  static Future<void> submitTip({
    required String title,
    required String description,
    required String category,
    required String severity,
    required double lat,
    required double lon,
    bool isAnonymous = false,
    String? reporterName,
    String? reporterContact,
  }) async {
    final user = currentUser;
    final reporterId = user?['id'];
    
    Map<String, dynamic> data = {
      'title': title,
      'description': description,
      'category': category,
      'severity': severity,
      'status': 'pending',
      'location': 'POINT($lon $lat)',
      'reported_at': DateTime.now().toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
      'is_anonymous': isAnonymous,
    };
    
    if (isAnonymous) {
      if (reporterName != null && reporterName.isNotEmpty) {
        data['reporter_name'] = reporterName;
      }
      if (reporterContact != null && reporterContact.isNotEmpty) {
        data['reporter_contact'] = reporterContact;
      }
    } else if (reporterId != null) {
      data['reporter_id'] = reporterId;
      data['reporter_name'] = user?['name'];
      data['reporter_contact'] = user?['phone'] ?? user?['email'];
    }
    
    await client.from('anonymous_tips').insert(data);
  }

  // ───────────────── ALERTS ─────────────────
  static Future<List<Map<String, dynamic>>> getActiveAlerts() async {
    final res = await client
        .from('alert')
        .select()
        .eq('active', true)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getHelpRequestsForResponder() async {
    final res = await client
        .from('alert')
        .select()
        .eq('alert_type', 'help')
        .order('active', ascending: false)
        .order('created_at', ascending: false);

    final requests = List<Map<String, dynamic>>.from(res);
    return _withAlertUsers(requests);
  }

  static Future<List<Map<String, dynamic>>> getMyHelpRequests() async {
    final userId = currentUser?['id'];
    if (userId == null) return [];

    final res = await client
        .from('alert')
        .select()
        .eq('alert_type', 'help')
        .eq('created_by', userId)
        .order('created_at', ascending: false);

    final requests = List<Map<String, dynamic>>.from(res);
    return _withAlertUsers(requests);
  }

  static Future<void> sendHelpRequest({
    required double lat,
    required double lon,
    required String message,
    String? city,
  }) async {
    final userId = currentUser?['id'];
    if (userId == null) {
      throw Exception('Please login before sending help request');
    }

    await client.from('alert').insert({
      'title': 'Help Request from ${currentUser?['name'] ?? 'user'}',
      'message': message,
      'alert_type': 'help',
      'active': true,
      'city': city,
      'location': 'POINT($lon $lat)',
      'created_by': userId,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<void> acknowledgeHelpRequest(String alertId) async {
    final userId = currentUser?['id'];
    if (userId == null) {
      throw Exception('Please login before acknowledging request');
    }

    await client.from('alert').update({
      'acknowledged_by': userId,
      'acknowledged_at': DateTime.now().toIso8601String(),
    }).eq('id', alertId);
  }

  static Future<void> resolveHelpRequest(String alertId) async {
    await client.from('alert').update({
      'active': false,
      'expires_at': DateTime.now().toIso8601String(),
    }).eq('id', alertId);
  }

  static Future<List<Map<String, dynamic>>> _withAlertUsers(
    List<Map<String, dynamic>> alerts,
  ) async {
    final ids = <String>{};
    for (final alert in alerts) {
      final createdBy = alert['created_by']?.toString();
      final acknowledgedBy = alert['acknowledged_by']?.toString();
      if (createdBy != null && createdBy.isNotEmpty) ids.add(createdBy);
      if (acknowledgedBy != null && acknowledgedBy.isNotEmpty) {
        ids.add(acknowledgedBy);
      }
    }

    if (ids.isEmpty) return alerts;

    try {
      final res = await client
          .from('users')
          .select('id,name,email,phone,role')
          .inFilter('id', ids.toList());
      final users = <String, Map<String, dynamic>>{};
      for (final user in res) {
        final row = Map<String, dynamic>.from(user);
        users[row['id'].toString()] = row;
      }
    
      return alerts.map((alert) {
        final copy = Map<String, dynamic>.from(alert);
        final createdBy = copy['created_by']?.toString();
        final acknowledgedBy = copy['acknowledged_by']?.toString();
        if (createdBy != null) copy['creator_user'] = users[createdBy];
        if (acknowledgedBy != null) {
          copy['acknowledged_user'] = users[acknowledgedBy];
        }
        return copy;
      }).toList();
    } catch (_) {
      return alerts;
    }
  }

  // ───────────────── NEARBY CRIMES (RPC or local fallback) ─────────────────
  static Future<List<Map<String, dynamic>>> getNearbyCrimes(
    double lat,
    double lon, {
    int radiusMeters = 500,
  }) async {
    try {
      final res = await client.rpc(
        'nearby_crimes',
        params: {'lat': lat, 'lon': lon, 'radius': radiusMeters},
      );
      if (res is List) return List<Map<String, dynamic>>.from(res);
    } catch (_) {
      final all = await getCrimes();
      final nearby = <Map<String, dynamic>>[];

      for (final c in all) {
        try {
          final loc = c['location'];
          List coords = [];
          if (loc is Map && loc['coordinates'] is List) {
            coords = loc['coordinates'];
          } else if (loc is String) {
            final match =
                RegExp(r'POINT\(([-0-9.]+)\s+([-0-9.]+)\)').firstMatch(loc);
            if (match != null) {
              coords = [
                double.parse(match.group(1)!),
                double.parse(match.group(2)!),
              ];
            }
          }
          if (coords.length == 2) {
            final lonC = (coords[0] as num).toDouble();
            final latC = (coords[1] as num).toDouble();
            final d = _distanceMeters(lat, lon, latC, lonC);
            if (d <= radiusMeters) {
              final copy = Map<String, dynamic>.from(c);
              copy['distance_m'] = d;
              nearby.add(copy);
            }
          }
        } catch (_) {}
      }

      nearby.sort(
        (a, b) =>
            (a['distance_m'] as double).compareTo(b['distance_m'] as double),
      );
      return nearby;
    }
    return [];
  }

  // ───────────────── Utils ─────────────────
  static double _distanceMeters(
      double lat1, double lon1, double lat2, double lon2) {
    const R = 6371000.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) *
            cos(_deg2rad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }
  static Future<Map<String, int>> getCrimeStats() async {
    final crimes = await getApprovedCrimes();

    int critical = 0;
    int moderate = 0;
    int minor = 0;

    for (var c in crimes) {
      final sev = (c["severity"] ?? "minor").toString().toLowerCase();
      if (sev == "critical") {
        critical++;
      } else if (sev == "moderate") {
        moderate++;
      } else {
        minor++;
      }
    }

    return {
      "critical": critical,
      "moderate": moderate,
      "minor": minor,
      "total": critical + moderate + minor,
    };
  }

  static Future<List<Map<String, dynamic>>> getPendingTips() async {
    final res = await client
        .from('anonymous_tips')
        .select()
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getMyTips() async {
    final userId = currentUser?['id'];
    if (userId == null) return [];

    final res = await client
        .from('anonymous_tips')
        .select('*, location_text:location')
        .eq('reporter_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(res);
  }

  static Future<void> approveTip(String tipId) async {
    // Get the tip first
    final tip = await client.from('anonymous_tips').select().eq('id', tipId).eq('status', 'pending').maybeSingle();
    if (tip == null) return;
    
    // Parse location from tip
    double lat = 0, lon = 0;
    final loc = tip['location'];
    if (loc is String) {
      final coords = loc.toString().replaceAll('POINT(', '').replaceAll(')', '').split(' ');
      if (coords.length >= 2) {
        lon = double.tryParse(coords[0]) ?? 0;
        lat = double.tryParse(coords[1]) ?? 0;
      }
    }
    
    // Insert into crime_data
    await client.from('crime_data').insert({
      'reporter_id': tip['reporter_id'],
      'reporter_name': tip['reporter_name'],
      'title': tip['title'],
      'description': tip['description'],
      'category': tip['category'] ?? 'general',
      'severity': tip['severity'] ?? 'minor',
      'status': 'verified',
      'city': tip['city'],
      'address': tip['address'],
      'location': loc ?? 'POINT($lon $lat)',
      'incident_time': tip['reported_at'],
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
    
    // Update tip status
    await client.from('anonymous_tips').update({
      'status': 'verified',
      'moderated_at': DateTime.now().toIso8601String(),
    }).eq('id', tipId);
    
    // Notify nearby users
    if (lat != 0 && lon != 0) {
      await notifyNearbyUsers(
        lat: lat,
        lon: lon,
        crimeTitle: tip['title'] ?? 'New tip approved',
        radiusMeters: 5000,
      );
    }
  }

  static Future<void> rejectTip(String tipId, String? notes) async {
    await client.from('anonymous_tips').update({
      'status': 'denied',
      'moderator_notes': notes,
      'moderated_at': DateTime.now().toIso8601String(),
    }).eq('id', tipId);
  }

  static Future<int> getActiveHelpRequestCount() async {
    final role = (currentUser?['role'] ?? '').toString().toLowerCase();
    if (role != 'admin' && role != 'police') return 0;

    final requests = await getHelpRequestsForResponder();
    return requests.where((request) => request['active'] == true).length;
  }

  // ADMIN USER MANAGEMENT
  static Future<List<Map<String, dynamic>>> getAdminUsers() async {
    final res = await client
        .from('users')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<Map<String, dynamic>?> createAdminUser({
    required String name,
    required String email,
    required String password,
    String? phone,
    String? dob,
    required String role,
    required bool isVerified,
  }) async {
    final inserted = await client
        .from('users')
        .insert({
          'name': name,
          'email': email,
          'phone': phone,
          'dob': dob,
          'role': role,
          'password_hash': password,
          'is_verified': isVerified,
        })
        .select()
        .maybeSingle();

    return inserted == null ? null : Map<String, dynamic>.from(inserted);
  }

  static Future<void> updateAdminUser({
    required String id,
    required String name,
    required String email,
    String? phone,
    String? dob,
    required String role,
    required bool isVerified,
    String? password,
  }) async {
    final selfId = currentUser?['id']?.toString();
    final currentRole = currentUser?['role']?.toString().toLowerCase();
    final nextRole = role.toLowerCase();

    if (selfId == id && currentRole == 'admin' && nextRole != 'admin') {
      throw Exception('You cannot remove your own admin role');
    }

    final data = <String, dynamic>{
      'name': name,
      'email': email,
      'phone': phone,
      'dob': dob,
      'role': role,
      'is_verified': isVerified,
    };
    if (password != null && password.trim().isNotEmpty) {
      data['password_hash'] = password.trim();
    }

    await client.from('users').update(data).eq('id', id);
    if (selfId == id && currentUser != null) {
      currentUser = {...currentUser!, ...data};
    }
  }

  static Future<void> deleteAdminUser(String id) async {
    if (currentUser?['id']?.toString() == id) {
      throw Exception('You cannot delete yourself from this screen');
    }
    await client.from('users').delete().eq('id', id);
  }

  // ───────────────── THRESHOLD-BASED DANGER ZONE (PostGIS) ─────────────────
  static Future<int> getCrimeCountInRadius({
    required double lat,
    required double lon,
    required int radiusMeters,
    String status = 'verified',
  }) async {
    try {
      final res = await client.rpc('get_crime_count_in_radius', params: {
        'lat': lat,
        'lon': lon,
        'radius': radiusMeters,
        'status_filter': status,
      });
      return res as int? ?? 0;
    } catch (_) {
      // Fallback: calculate locally
      final crimes = await getApprovedCrimes();
      int count = 0;
      for (var c in crimes) {
        double cLat = 0, cLon = 0;
        final loc = c['location'];
        if (loc is String) {
          final coords = loc.toString().replaceAll('POINT(', '').replaceAll(')', '').split(' ');
          if (coords.length >= 2) {
            cLon = double.tryParse(coords[0]) ?? 0;
            cLat = double.tryParse(coords[1]) ?? 0;
          }
        }
        if (cLat != 0 && cLon != 0) {
          final dist = _distanceMeters(lat, lon, cLat, cLon);
          if (dist <= radiusMeters) count++;
        }
      }
      return count;
    }
  }

  static Future<Map<String, dynamic>> checkDangerZone({
    required double lat,
    required double lon,
    int radius1km = 1000,
    int radius5km = 5000,
  }) async {
    final count1km = await getCrimeCountInRadius(lat: lat, lon: lon, radiusMeters: radius1km);
    final count5km = await getCrimeCountInRadius(lat: lat, lon: lon, radiusMeters: radius5km);
    
    String riskLevel = 'low';
    if (count5km >= 10 || count1km >= 5) {
      riskLevel = 'high';
    } else if (count5km >= 5 || count1km >= 3) {
      riskLevel = 'medium';
    }
    
    return {
      'risk_level': riskLevel,
      'count_1km': count1km,
      'count_5km': count5km,
    };
  }

  static Future<void> updateUserRiskLevel(String userId, String riskLevel) async {
    await client.from('users').update({
      'risk_level': riskLevel,
      'risk_updated_at': DateTime.now().toIso8601String(),
    }).eq('id', userId);
  }

  static Future<void> setCurrentUserRiskLevel(String riskLevel) async {
    if (currentUser != null) {
      await updateUserRiskLevel(currentUser!['id'], riskLevel);
    }
  }

  // ───────────────── REAL-TIME NEW CRIME CHECK ─────────────────
  static Future<List<Map<String, dynamic>>> getNewCrimesSince(DateTime since) async {
    final res = await client
        .from('crime_data')
        .select()
        .eq('status', 'verified')
        .gte('created_at', since.toIso8601String())
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<Map<String, dynamic>> getCrimeNearUser({
    required double lat,
    required double lon,
    int radiusMeters = 1000,
  }) async {
    final crimes = await getNearbyCrimes(lat, lon, radiusMeters: radiusMeters);
    if (crimes.isEmpty) return {};
    
    final nearest = crimes.first;
    double distance = 0;
    if (nearest['distance_m'] != null) {
      distance = (nearest['distance_m'] as num).toDouble();
    }
    
    return {
      'crime': nearest,
      'distance_m': distance,
    };
  }

  // ───────────────── NOTIFY NEARBY USERS ─────────────────
  static Future<void> notifyNearbyUsers({
    required double lat,
    required double lon,
    required String crimeTitle,
    required int radiusMeters,
  }) async {
    // Get nearby user tokens
    final tokens = await getNearbyUsersFCMTokens(lat, lon, radiusMeters: radiusMeters);
    
    // Send notification through FCM (requires server-side, placeholder here)
    // In production, you'd call your FCM cloud function
    for (var userToken in tokens) {
      final token = userToken['fcm_token']?.toString();
      if (token != null) {
        // TODO: Call FCM Cloud Function to send notification
        debugPrint("Would notify user: $token of new crime: $crimeTitle");
      }
    }
  }

  static double _deg2rad(double deg) => deg * pi / 180.0;

  static ({double lat, double lon})? _parseLocation(dynamic loc) {
    if (loc is Map && loc['coordinates'] is List) {
      final coords = loc['coordinates'] as List;
      if (coords.length >= 2) {
        final lon = _asDouble(coords[0]);
        final lat = _asDouble(coords[1]);
        if (lat != null && lon != null) return (lat: lat, lon: lon);
      }
    }

    if (loc is String) {
      final pointMatch = RegExp(
        r'POINT\s*\(\s*([-0-9.]+)[,\s]+([-0-9.]+)\s*\)',
        caseSensitive: false,
      ).firstMatch(loc);
      if (pointMatch != null) {
        final lon = double.tryParse(pointMatch.group(1)!);
        final lat = double.tryParse(pointMatch.group(2)!);
        if (lat != null && lon != null) return (lat: lat, lon: lon);
      }

      final coordinateMatch = RegExp(r'([-0-9.]+)\s*,\s*([-0-9.]+)').firstMatch(loc);
      if (coordinateMatch != null) {
        final lat = double.tryParse(coordinateMatch.group(1)!);
        final lon = double.tryParse(coordinateMatch.group(2)!);
        if (lat != null && lon != null) return (lat: lat, lon: lon);
      }

      return _parseWkbPoint(loc);
    }

    return null;
  }

  static ({double lat, double lon})? _parseWkbPoint(String hex) {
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
      if (lat.isFinite && lon.isFinite) return (lat: lat, lon: lon);
    } catch (e) {
      debugPrint("WKB parse error: $e for hex: $hex");
    }

    return null;
  }

  static double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  // ───────────────── CATEGORY-WISE RISK CALCULATION ─────────────────
  static final Map<String, int> _severityWeights = {
    'minor': 1,
    'moderate': 2,
    'critical': 3,
  };

  static int _getSeverityWeight(String? severity) {
    return _severityWeights[severity?.toLowerCase()] ?? 1;
  }

  static final Map<int, Map<String, int>> _riskThresholds = {
    5: {'low': 20, 'moderate': 50},
    10: {'low': 40, 'moderate': 100},
    20: {'low': 80, 'moderate': 200},
  };

  static String _getRiskLevelFromScore(int score, int radiusKm) {
    final thresholds = _riskThresholds[radiusKm] ?? _riskThresholds[20]!;
    if (score > thresholds['moderate']!) return 'high';
    if (score > thresholds['low']!) return 'moderate';
    return 'low';
  }

  static String _formatCategoryName(String category) {
    return category
        .split(RegExp(r'[\s_-]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .join(' ');
  }

  static Future<Map<String, dynamic>> calculateCategoryRisk({
    required double lat,
    required double lon,
    required int radiusKm,
    int daysBack = 7,
  }) async {
    var allCrimes = await getApprovedCrimes();
    debugPrint("calculateCategoryRisk: fetched ${allCrimes.length} crimes");
    
    // Debug: show first crime location
    if (allCrimes.isNotEmpty) {
      final firstCrime = allCrimes.first;
      debugPrint("First crime location raw: ${firstCrime['location']}");
    }
    
    final radiusMeters = radiusKm * 1000;
    final cutoffDate = DateTime.now().subtract(Duration(days: daysBack));
    
    // Filter crimes in radius and timeframe
    List<Map<String, dynamic>> filteredCrimes = [];
    for (var crime in allCrimes) {
      final dateValue = crime['created_at'] ?? crime['incident_time'] ?? crime['reported_at'];
      final crimeDate = DateTime.tryParse(dateValue?.toString() ?? '');
      if (crimeDate == null || crimeDate.isBefore(cutoffDate)) {
        continue;
      }

      double cLat = 0, cLon = 0;
      final loc = crime['location'] ?? crime['location_text'];
      
      final parsedLocation = _parseLocation(loc);
      if (parsedLocation != null) {
        cLat = parsedLocation.lat;
        cLon = parsedLocation.lon;
      }
      
      // Fallback: try lat/lng columns
      if (cLat == 0 || cLon == 0) {
        cLat = _asDouble(crime['latitude'] ?? crime['lat']) ?? 0;
        cLon = _asDouble(crime['longitude'] ?? crime['lng'] ?? crime['lon']) ?? 0;
      }
      
      if (cLat != 0 && cLon != 0) {
        final dist = _distanceMeters(lat, lon, cLat, cLon);
        if (dist <= radiusMeters) {
          filteredCrimes.add(crime);
        }
      }
    }
    
    debugPrint("calculateCategoryRisk: ${filteredCrimes.length} crimes within ${radiusKm}km");
    debugPrint("User location: lat=$lat, lon=$lon");
    
    // Calculate overall score
    int totalScore = 0;
    for (var crime in filteredCrimes) {
      totalScore += _getSeverityWeight(crime['severity']);
    }
    
    // Calculate category-wise scores and case counts
    Map<String, int> categoryScores = {};
    Map<String, int> categoryCaseCounts = {};
    for (var crime in filteredCrimes) {
      final category = (crime['category'] ?? 'other').toString().trim().toLowerCase();
      final weight = _getSeverityWeight(crime['severity']);
      categoryScores[category] = (categoryScores[category] ?? 0) + weight;
      categoryCaseCounts[category] = (categoryCaseCounts[category] ?? 0) + 1;
    }
    
    // Find dominant category
    String? dominantCategory;
    int dominantScore = 0;
    for (var entry in categoryScores.entries) {
      if (entry.value > dominantScore) {
        dominantScore = entry.value;
        dominantCategory = entry.key;
      }
    }
    
    // Calculate percentage
    double dominantPercentage = 0;
    if (totalScore > 0 && dominantCategory != null) {
      dominantPercentage = (dominantScore / totalScore) * 100;
    }
    
    // Determine risk level
    String overallRisk = _getRiskLevelFromScore(totalScore, radiusKm);
    
    String? categoryAlert;
    final hasDominantCategory = dominantCategory != null && dominantPercentage > 40;
    final formattedCategory = dominantCategory == null ? null : _formatCategoryName(dominantCategory);
    if (overallRisk == 'high') {
      categoryAlert = hasDominantCategory
          ? 'High Risk Zone due to $formattedCategory 🚨'
          : 'High Risk Area 🚨';
    } else if (overallRisk == 'moderate') {
      categoryAlert = hasDominantCategory
          ? 'Moderate Risk due to $formattedCategory ⚠️'
          : 'Moderate Risk Area ⚠️';
    } else {
      categoryAlert = null;
    }
    
    return {
      'overall_risk': overallRisk,
      'total_score': totalScore,
      'total_crimes': filteredCrimes.length,
      'category_scores': categoryScores,
      'category_case_counts': categoryCaseCounts,
      'dominant_category': dominantCategory,
      'dominant_score': dominantScore,
      'dominant_percentage': dominantPercentage.toStringAsFixed(1),
      'category_alert': categoryAlert,
      'radius_km': radiusKm,
      'days_back': daysBack,
    };
  }

  // ───────────────── SAFETY TIPS ─────────────────
  static Future<String?> getSafetyTip({String? category, String? city}) async {
    try {
      if (category != null) {
        final res = await client
            .from('safety_tips')
            .select()
            .eq('category', category)
            .limit(1)
            .maybeSingle();
        return res?['tip'] ?? res?['content'];
      }
      final res = await client.from('safety_tips').select().limit(1).maybeSingle();
      return res?['tip'] ?? res?['content'];
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getSafetyTipForCategory(String category) async {
    try {
      final res = await client
          .from('safety_tips')
          .select()
          .eq('category', category)
          .limit(1)
          .maybeSingle();
      return res?['tip'] ?? res?['content'];
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getSafetyTipsByCategory(String category) async {
    try {
      final res = await client
          .from('safety_tips')
          .select()
          .eq('category', category);
      return List<Map<String, dynamic>>.from(res);
    } catch (_) {
      return [];
    }
  }
}
