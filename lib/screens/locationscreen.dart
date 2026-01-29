import 'dart:async';
import 'dart:convert'; // <-- NEW: For JSON decoding
import 'dart:ui' show ImageFilter;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http; // <-- NEW: HTTP client
import 'package:latlong2/latlong.dart';

import '../widgets/drawerpage.dart';

// --- Data Model for GPS Data ---
// (This class is unchanged)
class GpsData {
  final LatLng position;
  final double altitude;
  final int satellites;
  final String timestamp;

  GpsData({
    required this.position,
    required this.altitude,
    required this.satellites,
    required this.timestamp,
  });

  factory GpsData.fromMap(Map<String, dynamic> map) {
    double lat = (map['gps_latitude'] as num?)?.toDouble() ?? 0.0;
    double lng = (map['gps_longitude'] as num?)?.toDouble() ?? 0.0;

    return GpsData(
      position: LatLng(lat, lng),
      altitude: (map['gps_altitude'] as num?)?.toDouble() ?? 0.0,
      satellites: (map['gps_satellites'] as num?)?.toInt() ?? 0,
      timestamp: map['Timestamp'] as String? ?? 'N/A',
    );
  }

  static GpsData get initial => GpsData(
    position: LatLng(16.026088667, 120.226068667), // Default center
    altitude: 0,
    satellites: 0,
    timestamp: 'Loading...',
  );

  bool get hasValidPosition =>
      position.latitude != 0.0 && position.longitude != 0.0;
}

// --- Location Screen Widget ---

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _db = FirebaseDatabase.instance;
  final _mapController = MapController();
  StreamSubscription<DatabaseEvent>? _gpsSubscription;

  GpsData _latestData = GpsData.initial;
  bool _isLoading = true;

  // --- NEW State Variables for Address ---
  String _currentAddress = 'Waiting for location...'; // <-- NEW
  bool _isFetchingAddress = false; // <-- NEW: Prevents spamming the API

  // <-- NEW: Your app's package name (MUST MATCH THE ONE IN TileLayer)
  final String _myPackageName = 'com.example.daget_watch_app';

  @override
  void initState() {
    super.initState();
    _listenToGps();
  }

  @override
  void dispose() {
    _gpsSubscription?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  /// Subscribes to the 'latest-gps-data' path in RTDB.
  void _listenToGps() {
    _gpsSubscription = _db.ref('latest-gps-data').onValue.listen(
          (event) {
        if (event.snapshot.value == null) {
          if (mounted) setState(() => _isLoading = false);
          _snack('GPS data path is empty or does not exist.');
          return;
        }

        final map = Map<String, dynamic>.from(event.snapshot.value as Map);
        final newData = GpsData.fromMap(map);
        final bool mapWasAlreadyLoaded = !_isLoading;

        if (mounted) {
          setState(() {
            _latestData = newData;
            _isLoading = false;
          });
        }

        if (mapWasAlreadyLoaded && newData.hasValidPosition) {
          _mapController.move(newData.position, 15.0);
        }

        // <-- NEW: Fetch address after getting GPS data
        if (newData.hasValidPosition && !_isFetchingAddress) {
          _fetchAddress(newData.position);
        }
      },
      onError: (e) {
        if (mounted) setState(() => _isLoading = false);
        _snack('Failed to load GPS data: $e');
      },
    );
  }

  // --- NEW: Function to fetch address from coordinates ---
  Future<void> _fetchAddress(LatLng position) async {
    setState(() {
      _isFetchingAddress = true;
      // Show loading state immediately if it's the first time
      if (_currentAddress == 'Waiting for location...') {
        _currentAddress = 'Fetching address...';
      }
    });

    try {
      // Nominatim API URL for reverse geocoding
      final url = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${position.latitude}&lon=${position.longitude}');

      // Make the API request
      final response = await http.get(
        url,
        headers: {
          // IMPORTANT: Nominatim requires a valid User-Agent
          'User-Agent': 'Flutter app ($_myPackageName)',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final displayName = data['display_name'] as String?;
        if (mounted) {
          setState(() {
            _currentAddress = displayName ?? 'Address not found';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _currentAddress = 'Failed to fetch address';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currentAddress = 'Address lookup error: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isFetchingAddress = false;
        });
      }
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final mapCenter = _latestData.hasValidPosition
        ? _latestData.position
        : GpsData.initial.position;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Location'),
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF3E0108),
      ),
      drawer: AppDrawer(),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: const [Color(0xFF3E0108), Color(0xFF730217)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: _isLoading
              ? const Center(
            child: CircularProgressIndicator(color: Colors.white),
          )
              : ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // --- MAP CARD ---
              _GlassCard(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 550, // Your increased height
                    child: FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: mapCenter,
                        initialZoom: 20.0,
                        maxZoom: 18.0,
                      ),
                      children: [
                        // OpenStreetMap Tile Layer
                        TileLayer(
                          urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          // MODIFIED: Use the variable
                          userAgentPackageName: _myPackageName,
                          maxZoom: 19,
                          minZoom: 3,
                          retinaMode:
                          MediaQuery.of(context).devicePixelRatio >
                              1.2,
                        ),
                        // Marker Layer
                        MarkerLayer(
                          markers: [
                            if (_latestData.hasValidPosition)
                              Marker(
                                width: 80.0,
                                height: 80.0,
                                point: _latestData.position,
                                child: const Icon(
                                  Icons.location_pin,
                                  color: Colors.red,
                                  size: 40.0,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // --- DATA CARD ---
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(
                        context,
                        Icons.gps_fixed,
                        'Latest Data',
                      ),
                      const SizedBox(height: 12),
                      _buildDataRow(
                        Icons.pin_drop,
                        'Position',
                        _latestData.hasValidPosition
                            ? '${_latestData.position.latitude.toStringAsFixed(6)}, ${_latestData.position.longitude.toStringAsFixed(6)}'
                            : 'No valid signal',
                      ),
                      // --- NEW: Address Row ---
                      _buildDataRow(
                        Icons.place, // NEW icon
                        'Address',
                        _currentAddress, // NEW state variable
                      ),
                      _buildDataRow(
                        Icons.satellite_alt,
                        'Satellites',
                        _latestData.satellites.toString(),
                      ),
                      _buildDataRow(
                        Icons.layers,
                        'Altitude',
                        '${_latestData.altitude.toStringAsFixed(1)} m',
                      ),
                      _buildDataRow(
                        Icons.access_time,
                        'Last Update',
                        _latestData.timestamp,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- UI helpers (Copied from settings.dart) ---
  // (This section is unchanged)
  Widget _sectionTitle(BuildContext context, IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _buildDataRow(IconData icon, String title, String value) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start, // <-- MODIFIED: for long addresses
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
          const SizedBox(width: 12),
          Text(
            title,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(color: Colors.black54),
              // MODIFIED: Allow multiple lines for long addresses
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable glass card (Copied from settings.dart)
// (This class is unchanged)
class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(.70)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.18),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}