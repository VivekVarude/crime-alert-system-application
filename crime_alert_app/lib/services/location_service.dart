// lib/services/location_service.dart
import 'package:geolocator/geolocator.dart';
import 'supabase_service.dart';

class LocationService {
  static Stream<Position>? _stream;

  static Future<void> startTracking() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      return;
    }
    
    _stream ??= Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 50,
      ),
    ).asBroadcastStream();
    
    _stream!.listen((pos) async {
      final user = SupabaseService.currentUser;
      if (user == null) return;
      await SupabaseService.updateUserLocation(
        userId: user['id'], 
        lat: pos.latitude, 
        lon: pos.longitude,
        accuracy: pos.accuracy,
      );
    });
  }
}
