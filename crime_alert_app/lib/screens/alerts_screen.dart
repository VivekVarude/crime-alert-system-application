import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../services/supabase_service.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});
  @override State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final messageCtrl = TextEditingController(
    text: 'Need help at my current location. Please respond urgently.',
  );

  List<Map<String, dynamic>> helpRequests = [];
  bool loading = true;
  bool sending = false;
  bool actionLoading = false;
  Timer? pollTimer;

  bool get _isResponder {
    final role = (SupabaseService.currentUser?['role'] ?? '').toString().toLowerCase();
    return role == 'police' || role == 'admin';
  }

  @override
  void initState() {
    super.initState();
    loadAlerts();
    pollTimer = Timer.periodic(const Duration(seconds: 15), (_) => loadAlerts(silent: true));
  }

  @override
  void dispose() {
    pollTimer?.cancel();
    messageCtrl.dispose();
    super.dispose();
  }

  Future<void> loadAlerts({bool silent = false}) async {
    final previousActive = helpRequests.where((request) => request['active'] == true).length;
    if (!silent) setState(() => loading = true);
    try {
      helpRequests = _isResponder
          ? await SupabaseService.getHelpRequestsForResponder()
          : await SupabaseService.getMyHelpRequests();
      final nextActive = helpRequests.where((request) => request['active'] == true).length;
      if (silent && _isResponder && nextActive > previousActive && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New active help request received'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      debugPrint(e.toString());
      helpRequests = [];
    }
    if (!mounted) return;
    setState(() => loading = false);
  }

  Future<void> _sendHelpRequest() async {
    if (messageCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a help message')),
      );
      return;
    }

    setState(() => sending = true);
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      await SupabaseService.sendHelpRequest(
        lat: pos.latitude,
        lon: pos.longitude,
        message: messageCtrl.text.trim(),
      );
      await loadAlerts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Help request sent to responders')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send help request: $e')),
      );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _acknowledge(String alertId) async {
    setState(() => actionLoading = true);
    try {
      await SupabaseService.acknowledgeHelpRequest(alertId);
      await loadAlerts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request acknowledged')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not acknowledge request: $e')),
      );
    } finally {
      if (mounted) setState(() => actionLoading = false);
    }
  }

  Future<void> _resolve(String alertId) async {
    setState(() => actionLoading = true);
    try {
      await SupabaseService.resolveHelpRequest(alertId);
      await loadAlerts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request marked resolved')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not resolve request: $e')),
      );
    } finally {
      if (mounted) setState(() => actionLoading = false);
    }
  }

  void _openLocation(Map<String, dynamic> alert) {
    final position = _locationLatLng(alert);
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location is not available for this request')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _HelpRequestLocationScreen(
          position: position,
          title: alert['title']?.toString() ?? 'Help Request Location',
          subtitle: _locationText(alert) ?? '${position.latitude}, ${position.longitude}',
        ),
      ),
    );
  }

  Future<void> _copyReporterPhone(Map<String, dynamic>? creator) async {
    final phone = creator?['phone']?.toString();
    if (phone == null || phone.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: phone));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reporter phone copied')));
  }

  @override
  Widget build(BuildContext context) {
    final title = _isResponder ? 'Help Requests' : 'Need Help';
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: _isResponder ? const Color(0xFF7B6CFF) : Colors.red,
        actions: [
          IconButton(onPressed: loadAlerts, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7B6CFF)))
          : RefreshIndicator(
              onRefresh: loadAlerts,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_isResponder) _responderHeader() else _touristHelpForm(),
                  const SizedBox(height: 16),
                  Text(
                    _isResponder ? 'Live queue' : 'Your recent help requests',
                    style: const TextStyle(
                      color: Color(0xFF1F243B),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (helpRequests.isEmpty) _emptyState(),
                  ...helpRequests.map(_helpRequestCard),
                ],
              ),
            ),
    );
  }

  Widget _responderHeader() {
    final activeCount = helpRequests.where((a) => a['active'] == true).length;
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.support_agent, color: Color(0xFF7B6CFF), size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$activeCount active help request${activeCount == 1 ? '' : 's'}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _touristHelpForm() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.emergency_share, color: Colors.red),
                SizedBox(width: 8),
                Text('Send urgent help request', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'This sends your live location and message to police/admin responders.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: messageCtrl,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Help message',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: sending ? null : _sendHelpRequest,
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send),
                label: const Text('Send Help Request'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(_isResponder ? Icons.check_circle : Icons.history, size: 52, color: Colors.green),
            const SizedBox(height: 12),
            Text(
              _isResponder ? 'No help requests in queue' : 'No help requests sent yet',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _helpRequestCard(Map<String, dynamic> alert) {
    final active = alert['active'] == true;
    final acknowledged = alert['acknowledged_by'] != null;
    final creator = alert['creator_user'] as Map<String, dynamic>?;
    final responder = alert['acknowledged_user'] as Map<String, dynamic>?;
    final locationText = _locationText(alert);
    final hasLocation = _locationLatLng(alert) != null;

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
                Expanded(
                  child: Text(
                    alert['title']?.toString() ?? 'Help Request',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                _statusChip(active, acknowledged),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              alert['message']?.toString() ?? '',
              style: const TextStyle(color: Colors.black87),
            ),
            if (acknowledged) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF3FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Acknowledged by ${responder?['name'] ?? 'a responder'}',
                  style: const TextStyle(color: Color(0xFF39406A)),
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (_isResponder && creator != null) _reporterInfo(creator),
            if (locationText != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(child: Text(locationText, style: const TextStyle(color: Colors.grey))),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Sent ${_formatDate(alert['created_at'])}',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            if (_isResponder && active) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: hasLocation ? () => _openLocation(alert) : null,
                  icon: const Icon(Icons.map),
                  label: const Text('Open Location'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              if ((creator?['phone'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _copyReporterPhone(creator),
                    icon: const Icon(Icons.call),
                    label: const Text('Call Reporter'),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!acknowledged)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: actionLoading ? null : () => _acknowledge(alert['id'].toString()),
                        icon: const Icon(Icons.task_alt),
                        label: const Text('Acknowledge'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B4BFF),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  if (!acknowledged) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: actionLoading ? null : () => _resolve(alert['id'].toString()),
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Resolve'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusChip(bool active, bool acknowledged) {
    final label = !active ? 'Resolved' : acknowledged ? 'Acknowledged' : 'Active';
    final color = !active ? Colors.green : acknowledged ? const Color(0xFF5B4BFF) : Colors.red;
    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      backgroundColor: color,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _reporterInfo(Map<String, dynamic> creator) {
    final contact = [
      creator['phone']?.toString(),
      creator['email']?.toString(),
    ].where((v) => v != null && v.isNotEmpty).join(' | ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${creator['name'] ?? 'Reporter'} (${creator['role'] ?? 'user'})${contact.isEmpty ? '' : '\n$contact'}',
        style: const TextStyle(color: Color(0xFF39406A)),
      ),
    );
  }

  String? _locationText(Map<String, dynamic> alert) {
    final position = _locationLatLng(alert);
    if (position != null) return '${position.latitude}, ${position.longitude}';
    return alert['city']?.toString();
  }

  LatLng? _locationLatLng(Map<String, dynamic> alert) {
    final parsedLat = _asDouble(alert['latitude'] ?? alert['lat']);
    final parsedLon = _asDouble(alert['longitude'] ?? alert['lng'] ?? alert['lon']);
    if (parsedLat != null && parsedLon != null) {
      return LatLng(parsedLat, parsedLon);
    }

    final loc = alert['location'];
    if (loc is Map) {
      final coordinates = loc['coordinates'];
      if (coordinates is List && coordinates.length >= 2) {
        final lon = _asDouble(coordinates[0]);
        final lat = _asDouble(coordinates[1]);
        if (lat != null && lon != null) return LatLng(lat, lon);
      }
      final lat = _asDouble(loc['lat'] ?? loc['latitude']);
      final lon = _asDouble(loc['lng'] ?? loc['lon'] ?? loc['longitude']);
      if (lat != null && lon != null) return LatLng(lat, lon);
    }

    if (loc is String) {
      return _parseLocationString(loc);
    }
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

    final coordinateMatch = RegExp(
      r'([-0-9.]+)\s*,\s*([-0-9.]+)',
    ).firstMatch(value);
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

  String _formatDate(dynamic value) {
    if (value == null) return 'just now';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    final local = parsed.toLocal();
    return '${local.day}/${local.month}/${local.year}, ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _HelpRequestLocationScreen extends StatelessWidget {
  final LatLng position;
  final String title;
  final String subtitle;

  const _HelpRequestLocationScreen({
    required this.position,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help Location'),
        backgroundColor: const Color(0xFF7B6CFF),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: position, zoom: 17),
            markers: {
              Marker(
                markerId: const MarkerId('help_request_location'),
                position: position,
                infoWindow: InfoWindow(title: title, snippet: subtitle),
              ),
            },
            myLocationButtonEnabled: true,
            zoomControlsEnabled: true,
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, color: Colors.red),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(subtitle, style: const TextStyle(color: Colors.grey)),
                        ],
                      ),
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
}
