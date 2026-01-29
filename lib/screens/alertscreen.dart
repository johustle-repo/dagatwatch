// lib/screens/alerts_realtime_screen.dart
import 'dart:ui' show ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart' hide Query;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:daget_watch_app/widgets/drawerpage.dart';

/// ==== NODES / COLLECTIONS ====================================================
const String SENSOR_NODE = 'dagetwatch-sensor-reading'; // Realtime DB node
const String REPORTS_COLLECTION = 'reports';            // Firestore collection
const String USERS_COLLECTION = 'users';                // Firestore collection

/// =============================================================================
/// SCREEN
/// =============================================================================
class AlertsRealtimeScreen extends StatefulWidget {
  const AlertsRealtimeScreen({super.key});
  @override
  State<AlertsRealtimeScreen> createState() => _AlertsRealtimeScreenState();
}

class _AlertsRealtimeScreenState extends State<AlertsRealtimeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  // Sensor alerts filter
  String _metric = 'doValue';

  // Reports filters
  String _sev = 'All';
  String _status = 'All';

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final isPhone = width < 600;

    // global clamp: slightly smaller type for tight UIs
    final textFactor = isPhone ? 0.92 : 0.95;
    final clamped = mq.copyWith(
      textScaler: TextScaler.linear(
        (mq.textScaler.textScaleFactor * textFactor).clamp(0.90, 1.00),
      ),
    );

    final theme = Theme.of(context).copyWith(
      visualDensity: VisualDensity.compact,
      inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
        isDense: true,
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: Theme.of(context).chipTheme.copyWith(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: Theme.of(context).textTheme.bodySmall,
      ),
    );

    return MediaQuery(
      data: clamped,
      child: Theme(
        data: theme,
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 48,
            title: const Text(
              'Alerts & Reports',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            foregroundColor: Colors.white,
            backgroundColor: const Color(0xFF3E0108),
            bottom: TabBar(
              controller: _tab,
              isScrollable: true,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              labelPadding: const EdgeInsets.symmetric(horizontal: 12),
              labelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              unselectedLabelStyle: const TextStyle(fontSize: 12),
              tabs: const [
                Tab(text: 'Sensor Alerts'),
                Tab(text: 'Reports'),
              ],
            ),
          ),
          drawer: const AppDrawer(),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF3E0108), Color(0xFF730217)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: TabBarView(
                  controller: _tab,
                  children: [
                    // ==================== SENSOR ALERTS ====================
                    Column(
                      children: [
                        _GlassCard(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Filter by sensor',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 6),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      _chip('DO', 'doValue'),
                                      _chip('Temp', 'temperature'),
                                      _chip('pH', 'phValue'),
                                      _chip('TDS', 'tdsValue'),
                                      _chip('NH₃', 'ammoniaPPM'),
                                      _chip('Air', 'env_temp'),
                                      _chip('Hum', 'env_hum'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: _GlassCard(
                            child: _SensorAlertsList(metric: _metric),
                          ),
                        ),
                      ],
                    ),

                    // ==================== REPORTS ==========================
                    Column(
                      children: [
                        _GlassCard(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding:
                                        EdgeInsets.only(bottom: 6, left: 2),
                                        child: Text(
                                          'Severity',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ),
                                      _dd<String>(
                                        label: 'Severity',
                                        value: _sev,
                                        items: const [
                                          'All',
                                          'Low',
                                          'Moderate',
                                          'High',
                                          'Critical',
                                        ],
                                        onChanged: (v) =>
                                            setState(() => _sev = v),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding:
                                        EdgeInsets.only(bottom: 6, left: 2),
                                        child: Text(
                                          'Status',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ),
                                      _dd<String>(
                                        label: 'Status',
                                        value: _status,
                                        items: const [
                                          'All',
                                          'submitted',
                                          'acknowledged',
                                          'resolved',
                                        ],
                                        onChanged: (v) =>
                                            setState(() => _status = v),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: _GlassCard(
                            child: _ReportsList(
                                severity: _sev, status: _status),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, String key) {
    final selected = _metric == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onSelected: (v) {
          if (!v) return;
          setState(() => _metric = key);
        },
      ),
    );
  }
}

/// =============================================================================
/// WIDGETS & HELPERS
/// =============================================================================

/// Readable dropdown (white menu & dark text)
Widget _dd<T>({
  required String label,
  required T value,
  required List<T> items,
  required ValueChanged<T> onChanged,
}) {
  return DropdownButtonFormField<T>(
    value: value,
    isDense: true,
    menuMaxHeight: 320,
    dropdownColor: Colors.white,
    iconEnabledColor: Colors.black87,
    iconDisabledColor: Colors.black45,
    style: const TextStyle(
      fontSize: 13,
      color: Colors.black87,
      fontWeight: FontWeight.w600,
    ),
    decoration: const InputDecoration(
      isDense: true,
      labelText: '',
      floatingLabelBehavior: FloatingLabelBehavior.never,
      filled: true,
      fillColor: Colors.white,
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    items: items
        .map(
          (e) => DropdownMenuItem<T>(
        value: e,
        child: Text(
          e.toString(),
          style: const TextStyle(fontSize: 13, color: Colors.black87),
        ),
      ),
    )
        .toList(),
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.95),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.black.withOpacity(.05)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.12),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

Widget _err(String msg) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Text(msg, style: const TextStyle(fontSize: 12)),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String? text;
  final Widget? child;
  final Color? color;

  const _InfoRow({required this.icon, this.text, this.child, this.color});

  @override
  Widget build(BuildContext context) {
    final textColor = color ?? Colors.black54;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: textColor),
        const SizedBox(width: 6),
        Expanded(
          child: child ??
              Text(
                text ?? 'N/A',
                style: TextStyle(
                  fontSize: 12,
                  color: textColor,
                  fontWeight:
                  color != null ? FontWeight.bold : FontWeight.normal,
                ),
              ),
        ),
      ],
    );
  }
}

class _ReporterInfo extends StatelessWidget {
  final String userId;
  const _ReporterInfo({required this.userId});

  @override
  Widget build(BuildContext context) {
    if (userId.isEmpty) {
      return const Text(
        'Unknown Reporter',
        style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
      );
    }
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance
          .collection(USERS_COLLECTION)
          .doc(userId)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Text(
            'Loading reporter...',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          );
        }
        final data = snapshot.data?.data();
        if (data == null) {
          return const Text(
            'Unknown Reporter',
            style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
          );
        }
        final reporterName = data['name'] ?? data['email'] ?? 'Unknown Reporter';
        return Text(reporterName, style: const TextStyle(fontSize: 12));
      },
    );
  }
}

/// =============================================================================
/// SENSOR ALERTS LIST (Realtime DB)
/// =============================================================================
class _SensorAlertsList extends StatelessWidget {
  const _SensorAlertsList({required this.metric});
  final String metric;

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref(SENSOR_NODE);

    return StreamBuilder<DatabaseEvent>(
      stream: ref.onValue,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: CircularProgressIndicator(),
            ),
          );
        }
        if (snap.hasError) return _err('Failed to load: ${snap.error}');

        final data = snap.data?.snapshot.value;
        if (data == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child:
              Text('No sensor data found.', style: TextStyle(fontSize: 12)),
            ),
          );
        }

        final map = data as Map<dynamic, dynamic>;
        final List<Reading> all = [];
        for (final e in map.entries) {
          final v = e.value;
          if (v is Map) {
            try {
              all.add(Reading.fromMap(
                  Map<String, dynamic>.from(v.cast<String, dynamic>())));
            } catch (_) {/* skip */}
          }
        }

        all.sort((a, b) => b.t.compareTo(a.t));
        final items = all.where((r) => _isAlertFor(metric, r)).toList();

        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('No alerts for this sensor.',
                  style: TextStyle(fontSize: 12)),
            ),
          );
        }

        final df = DateFormat('yyyy-MM-dd HH:mm:ss');
        final color = _colorFor(metric);
        final label = _labelFor(metric);
        final unit = _unitFor(metric);

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: items.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final r = items[i];
            final val = _valueFor(metric, r);

            return ListTile(
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.red.shade700.withOpacity(.12),
                child: Icon(Icons.warning_amber_rounded,
                    color: Colors.red.shade700, size: 18),
              ),
              title: Text(df.format(r.t),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: color.withOpacity(.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: color.withOpacity(.25)),
                      ),
                      child: Text(
                        '$label ${_fmt(metric, val)}$unit',
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                            fontSize: 12),
                      ),
                    ),
                    if (r.warning.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          r.warning,
                          style: const TextStyle(
                              color: Colors.black54, fontSize: 12),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              trailing: Text(
                '${_fmt(metric, val)}$unit',
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            );
          },
        );
      },
    );
  }

  // thresholds
  static bool _isAlertFor(String m, Reading r) {
    switch (m) {
      case 'doValue':
        return r.doValue < 4.0;
      case 'phValue':
        return r.phValue < 7.8 || r.phValue > 8.6;
      case 'ammoniaPPM':
        return r.ammoniaPPM >= 0.05;
    // Add more thresholds as needed
      case 'temperature':
      case 'tdsValue':
      case 'env_temp':
      case 'env_hum':
      default:
        return false;
    }
  }

  static String _labelFor(String m) {
    switch (m) {
      case 'doValue':
        return 'DO';
      case 'temperature':
        return 'WT';
      case 'phValue':
        return 'pH';
      case 'tdsValue':
        return 'TDS';
      case 'ammoniaPPM':
        return 'NH₃';
      case 'env_temp':
        return 'Air';
      case 'env_hum':
        return 'Hum';
      default:
        return 'Val';
    }
  }

  static String _unitFor(String m) {
    switch (m) {
      case 'doValue':
        return ' mg/L';
      case 'temperature':
        return ' °C';
      case 'phValue':
        return '';
      case 'tdsValue':
        return ' ppm';
      case 'ammoniaPPM':
        return ' ppm';
      case 'env_temp':
        return ' °C';
      case 'env_hum':
        return ' %';
      default:
        return '';
    }
  }

  static Color _colorFor(String m) {
    switch (m) {
      case 'doValue':
        return Colors.green.shade700;
      case 'temperature':
        return Colors.orange.shade700;
      case 'phValue':
        return Colors.teal.shade700;
      case 'tdsValue':
        return Colors.indigo.shade700;
      case 'ammoniaPPM':
        return Colors.deepPurple.shade700;
      case 'env_temp':
        return Colors.brown.shade700;
      case 'env_hum':
        return Colors.blueGrey.shade700;
      default:
        return Colors.blueGrey.shade700;
    }
  }

  static double _valueFor(String m, Reading r) {
    switch (m) {
      case 'doValue':
        return r.doValue;
      case 'temperature':
        return r.waterTemp;
      case 'phValue':
        return r.phValue;
      case 'tdsValue':
        return r.tdsValue;
      case 'ammoniaPPM':
        return r.ammoniaPPM;
      case 'env_temp':
        return r.airTemp;
      case 'env_hum':
        return r.humidity;
      default:
        return double.nan;
    }
  }

  static String _fmt(String m, double v) {
    if (m == 'phValue') return v.toStringAsFixed(2);
    if (m == 'tdsValue' || m == 'env_hum') return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }
}

/// =============================================================================
/// REPORTS LIST (Firestore)
/// =============================================================================

class _ReportsList extends StatelessWidget {
  const _ReportsList({required this.severity, required this.status});
  final String severity;
  final String status;

  @override
  Widget build(BuildContext context) {
    Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection(REPORTS_COLLECTION)
        .where('type', isEqualTo: 'red_tide')
        .orderBy('createdAt', descending: true)
        .limit(200);

    if (severity != 'All') {
      query = query.where('severity', isEqualTo: severity);
    }
    if (status != 'All') {
      query = query.where('status', isEqualTo: status);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return _err('Failed to load reports: ${snap.error}');
        }
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(14.0),
              child: Text('No reports match the filters.',
                  style: TextStyle(fontSize: 12)),
            ),
          );
        }

        final items = docs.map((d) => Report.fromFirestore(d)).toList();
        final df = DateFormat('yyyy-MM-dd, hh:mm a');

        return ListView.builder(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final r = items[i];

            final sevColor = _sevColor(r.severity);
            final statusColors = _statusPill(r.status);

            return InkWell(
              onTap: () {
                // TODO: Navigate to details screen if desired
              },
              child: Container(
                margin:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.black.withOpacity(.06)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(.06),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badges
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Badge(
                          text: r.severity,
                          icon: Icons.warning_amber_rounded,
                          fg: sevColor,
                          bg: sevColor.withOpacity(.10),
                          border: sevColor.withOpacity(.25),
                        ),
                        _Badge(
                          text: r.status,
                          icon: Icons.task_alt_outlined,
                          fg: statusColors.fg,
                          bg: statusColors.bg,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Title / description
                    Text(
                      r.description.isEmpty
                          ? 'Red Tide Report'
                          : r.description,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),

                    // Meta rows
                    _InfoRow(
                        icon: Icons.person_outline,
                        child: _ReporterInfo(userId: r.userID)),
                    const SizedBox(height: 4),
                    _InfoRow(
                        icon: Icons.pin_drop_outlined, text: r.locationText),
                    const SizedBox(height: 4),
                    _InfoRow(
                        icon: Icons.calendar_today_outlined,
                        text: df.format(r.t)),

                    Align(
                      alignment: Alignment.centerRight,
                      child: Icon(Icons.chevron_right,
                          color: Colors.grey.shade400),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// =============================================================================
/// MODELS + PARSERS
/// =============================================================================

double _toDouble(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

DateTime _parseTsAny(dynamic raw) {
  if (raw == null) return DateTime.now();
  if (raw is Timestamp) return raw.toDate().toLocal(); // Firestore Timestamp
  if (raw is DateTime) return raw.toLocal();
  if (raw is String) {
    try {
      return DateTime.parse(raw).toLocal();
    } catch (_) {}
  }
  // Fallback: try common patterns
  final s = raw.toString().trim();
  for (final fmt in const ['yyyy-MM-dd HH:mm:ss', 'yyyy-MM-dd HH:mm']) {
    try {
      return DateFormat(fmt).parse(s).toLocal();
    } catch (_) {}
    try {
      return DateFormat(fmt).parseUtc(s).toLocal();
    } catch (_) {}
  }
  return DateTime.now();
}

class Reading {
  final DateTime t;
  final double doValue;
  final double waterTemp;
  final double phValue;
  final double tdsValue;
  final double ammoniaPPM;
  final double airTemp;
  final double humidity;
  final String status;
  final String warning;

  Reading({
    required this.t,
    required this.doValue,
    required this.waterTemp,
    required this.phValue,
    required this.tdsValue,
    required this.ammoniaPPM,
    required this.airTemp,
    required this.humidity,
    required this.status,
    required this.warning,
  });

  factory Reading.fromMap(Map<String, dynamic> m) {
    return Reading(
      t: _parseTsAny(m['timestamp'] ?? m['Timestamp']),
      doValue: _toDouble(m['doValue'] ?? m['do'] ?? m['dissolved_oxygen']),
      waterTemp:
      _toDouble(m['temperature'] ?? m['water_temp'] ?? m['wt'] ?? m['temp']),
      phValue: _toDouble(m['phValue'] ?? m['pH'] ?? m['ph']),
      tdsValue: _toDouble(m['tdsValue'] ?? m['tds']),
      ammoniaPPM: _toDouble(m['ammoniaPPM'] ?? m['ammonia'] ?? m['nh3']),
      airTemp: _toDouble(m['env_temp'] ?? m['air_temp']),
      humidity: _toDouble(m['env_hum'] ?? m['humidity']),
      status: (m['dss_status'] ?? '').toString(),
      warning: (m['warning_message'] ?? '').toString(),
    );
  }
}

class Report {
  final String id;
  final DateTime t;
  final String type;
  final String severity;
  final String status;
  final String description;
  final String locationText;
  final List<String> images;
  final String userID;

  Report({
    required this.id,
    required this.t,
    required this.type,
    required this.severity,
    required this.status,
    required this.description,
    required this.locationText,
    required this.images,
    required this.userID,
  });

  factory Report.fromFirestore(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return Report(
      id: doc.id,
      t: _parseTsAny(data['createdAt']),
      type: (data['type'] ?? 'red_tide').toString(),
      severity: (data['severity'] ?? 'Unknown').toString(),
      status: (data['status'] ?? 'submitted').toString(),
      description: (data['description'] ?? '').toString(),
      locationText:
      (data['location_text'] ?? 'No location provided').toString(),
      images: (data['images'] is List)
          ? List<String>.from(data['images'])
          : const <String>[],
      userID: (data['userID'] ?? '').toString(),
    );
  }
}

/// =============================================================================
/// BADGES / COLORS
/// =============================================================================

Color _sevColor(String s) {
  switch (s.toLowerCase()) {
    case 'critical':
      return Colors.red.shade900;
    case 'high':
      return Colors.red.shade700;
    case 'moderate':
      return Colors.orange.shade700;
    case 'low':
      return Colors.green.shade700;
    default:
      return Colors.blueGrey.shade700;
  }
}

Color _statusColor(String s) {
  switch (s.toLowerCase()) {
    case 'submitted':
      return Colors.blueGrey;
    case 'acknowledged':
      return Colors.blue;
    case 'resolved':
      return Colors.green.shade700;
    default:
      return Colors.black54;
  }
}

class _PillColors {
  final Color bg;
  final Color fg;
  const _PillColors(this.bg, this.fg);
}

_PillColors _statusPill(String s) {
  switch (s.toLowerCase()) {
    case 'resolved':
      return _PillColors(Colors.green.shade100, Colors.green.shade800);
    case 'acknowledged':
      return _PillColors(Colors.blue.shade100, Colors.blue.shade800);
    case 'submitted':
      return _PillColors(Colors.blueGrey.shade100, Colors.blueGrey.shade800);
    default:
      return _PillColors(Colors.grey.shade200, Colors.grey.shade800);
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? fg;
  final Color? bg;
  final Color? border;
  final EdgeInsets padding;

  const _Badge({
    required this.text,
    this.icon,
    this.fg,
    this.bg,
    this.border,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg ?? Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: border != null ? Border.all(color: border!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg ?? Colors.black87),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: fg ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
