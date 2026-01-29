// lib/screens/homescreen.dart
import 'dart:ui';
import 'package:daget_watch_app/widgets/drawerpage.dart'; // Make sure this file exists
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';

const String LATEST_NODE = 'dagetwatch-latest_data';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String role = 'reporter';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is String) role = arg;
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final isPhone = width < 600;
    final isTiny = width < 340;
    final fontSizeFactor = isTiny ? 0.9 : (isPhone ? 0.95 : 1.0);

    // Clamp big system text & tighten density
    final clampedMedia = mq.copyWith(
      textScaler: TextScaler.linear(
        (mq.textScaler.textScaleFactor * fontSizeFactor).clamp(0.88, 1.02),
      ),
    );

    final title = switch (role) {
      'admin' => 'Admin Console',
      'moderator' => 'Moderator Dashboard',
      _ => 'Dashboard'
    };

    return MediaQuery(
      data: clampedMedia,
      child: Theme(
        data: Theme.of(context).copyWith(visualDensity: VisualDensity.compact),
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 48,
            titleSpacing: 4,
            title: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            backgroundColor: const Color(0xFF3E0108),
            iconTheme: const IconThemeData(color: Colors.white),
            actionsIconTheme: const IconThemeData(size: 20, color: Colors.white),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => setState(() {}),
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Sign out',
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
              ),
            ],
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
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: const _LatestDataStream(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LatestDataStream extends StatelessWidget {
  const _LatestDataStream();

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref(LATEST_NODE);
    return StreamBuilder<DatabaseEvent>(
      stream: ref.onValue,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _CenterLoader();
        }
        if (snap.hasError) {
          return _GlassError(message: 'RTDB error: ${snap.error}');
        }
        if (!snap.hasData || snap.data!.snapshot.value == null) {
          return const _GlassError(
            message: 'No data at Realtime Database / dagetwatch-latest_data',
          );
        }

        // RTDB Map<Object?, Object?> → Map<String, dynamic>
        final raw = snap.data!.snapshot.value as Map<Object?, Object?>;
        final data = raw.map((k, v) => MapEntry(k.toString(), v));

        return _Dashboard(data: data);
      },
    );
  }
}

class _Dashboard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _Dashboard({required this.data});

  double _num(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble().isFinite ? v.toDouble() : 0;
    final parsed = double.tryParse(v.toString());
    if (parsed == null || !parsed.isFinite) return 0;
    return parsed;
  }

  @override
  Widget build(BuildContext context) {
    final double doValue     = _num(data['doValue']);
    final double temperature = _num(data['temperature']);
    final double phValue     = _num(data['phValue']);
    final double tdsValue    = _num(data['tdsValue']);
    final double ammoniaPPM  = _num(data['ammoniaPPM']);
    final double envTemp     = _num(data['env_temp']);
    final double envHum      = _num(data['env_hum']);
    final String status      = (data['dss_status'] ?? 'UNKNOWN').toString();
    final String warning     = (data['warning_message'] ?? '').toString().trim();

    final String tsPretty = _formatTimestamp(data['timestamp'] ?? data['Timestamp']);
    final String tsAgo    = _ago(tsPretty);

    final badge = _statusBadge(status, doValue: doValue);

    return RefreshIndicator(
      onRefresh: () async => FirebaseDatabase.instance.ref(LATEST_NODE).get(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        children: [
          // ===== Header / Status =====
          _GlassCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      _StatusPill(label: badge.text, color: badge.color),
                      const Spacer(),
                      const Icon(Icons.schedule, size: 14, color: Colors.black54),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          tsPretty,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Latest Reading',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tsAgo.isEmpty ? 'Updated just now' : 'Updated $tsAgo',
                      style: const TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  ),
                  if (warning.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _WarningPill(text: warning),
                  ],
                  const SizedBox(height: 10),
                  _DoGauge(value: doValue),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // ===== Metrics Grid (denser) =====
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 250,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
            ),
            children: [
              _MetricTile(
                title: 'Water Temp',
                value: temperature.toStringAsFixed(2),
                unit: '°C',
                icon: Icons.thermostat,
                color: Colors.orange.shade700,
              ),
              _MetricTile(
                title: 'pH',
                value: phValue.toStringAsFixed(2),
                unit: '',
                icon: Icons.water_drop_outlined,
                color: Colors.teal.shade700,
                footer: 'Target 7.8 – 8.6',
              ),
              _MetricTile(
                title: 'TDS',
                value: tdsValue.toStringAsFixed(0),
                unit: 'ppm',
                icon: Icons.scatter_plot,
                color: Colors.indigo.shade700,
              ),
              _MetricTile(
                title: 'Ammonia',
                value: ammoniaPPM.toStringAsFixed(2),
                unit: 'ppm',
                icon: Icons.flare,
                color: Colors.deepPurple.shade700,
                footer: '< 0.05 ppm preferred',
              ),
              _MetricTile(
                title: 'Air Temp',
                value: envTemp.toStringAsFixed(1),
                unit: '°C',
                icon: Icons.device_thermostat,
                color: Colors.brown.shade700,
              ),
              _MetricTile(
                title: 'Humidity',
                value: envHum.toStringAsFixed(0),
                unit: '%',
                icon: Icons.water_drop,
                color: Colors.blueGrey.shade700,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===== Time helpers =====
  String _formatTimestamp(dynamic ts) {
    final dt = _parseTs(ts);
    if (dt == null) return '--';
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(dt);
  }

  DateTime? _parseTs(dynamic ts) {
    if (ts == null) return null;

    // epoch millis / seconds
    if (ts is int) {
      if (ts > 9999999999) return DateTime.fromMillisecondsSinceEpoch(ts).toLocal();
      return DateTime.fromMillisecondsSinceEpoch(ts * 1000).toLocal();
    }
    if (ts is num) {
      final i = ts.toInt();
      if (i > 9999999999) return DateTime.fromMillisecondsSinceEpoch(i).toLocal();
      return DateTime.fromMillisecondsSinceEpoch(i * 1000).toLocal();
    }

    final s = ts.toString().trim();
    try {
      final iso = DateTime.parse(s.contains('T') ? s : s.replaceAll(' ', 'T'));
      return iso.isUtc ? iso.toLocal() : iso;
    } catch (_) {}
    try {
      final utc = DateFormat('yyyy-MM-dd HH:mm:ss').parseUtc(s).toLocal();
      return utc;
    } catch (_) {}
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parse(s);
    } catch (_) {}
    return null;
  }

  String _ago(String pretty) {
    try {
      final dt = DateFormat('yyyy-MM-dd HH:mm:ss').parse(pretty, true).toLocal();
      Duration diff = DateTime.now().difference(dt);
      if (diff.isNegative) diff = Duration.zero;
      if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return '';
    }
  }

  _Badge _statusBadge(String status, {required double doValue}) {
    final s = status.toUpperCase().trim();
    if (s.contains('CRIT')) return _Badge('CRITICAL', Colors.red.shade700);
    if (s.contains('WARN') || s.contains('ALERT') || s.contains('ORANGE')) {
      return _Badge('ALERT', Colors.orange.shade700);
    }
    if (s.contains('SAFE') || s.contains('GREEN') || (doValue >= 4.0 && s == 'UNKNOWN')) {
      return _Badge('SAFE', Colors.green.shade700);
    }
    return _Badge(s.isEmpty ? 'UNKNOWN' : s, Colors.blueGrey.shade700);
  }
}

// ===== Fancy UI pieces (cards/pills compact) =====

class _MetricTile extends StatelessWidget {
  final String title;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;
  final String? footer;
  const _MetricTile({
    required this.title,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(10), // tighter
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                decoration: BoxDecoration(
                  color: color.withOpacity(.15),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(6),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ]),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge // slightly smaller than headline
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    unit,
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ),
              ],
            ),
            if (footer != null) ...[
              const SizedBox(height: 4),
              Text(
                footer!,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12), // was 18
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), // lighter
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(.6)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlassInner extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _GlassInner({required this.child, this.padding = EdgeInsets.zero});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(.65)),
      ),
      child: child,
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusPill({required this.label, required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.security, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
        ),
      ]),
    );
  }
}

class _WarningPill extends StatelessWidget {
  final String text;
  const _WarningPill({required this.text});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

class _Badge {
  final String text;
  final Color color;
  const _Badge(this.text, this.color);
}

class _CenterLoader extends StatelessWidget {
  const _CenterLoader();
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
    );
  }
}

class _GlassError extends StatelessWidget {
  final String message;
  const _GlassError({required this.message});
  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(children: [
          Icon(Icons.error_outline, color: Colors.red.shade700),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ]),
      ),
    );
  }
}

// ===== DO Gauge (FIXED) =====
class _DoGauge extends StatelessWidget {
  final double value; // mg/L
  const _DoGauge({required this.value});

  @override
  Widget build(BuildContext context) {
    // thresholds → color
    final Color color = value >= 5
        ? Colors.green.shade700
        : value >= 4
        ? Colors.amber.shade700
        : value > 0
        ? Colors.orange.shade700
        : Colors.red.shade700;

    // Normalize for the gauge (max 8 mg/L for visual)
    const double max = 8.0;
    final double v = value.clamp(0, max);
    final double pct = (v / max).clamp(0.0, 1.0);

    return _GlassInner(
      padding: const EdgeInsets.all(18),
      child: LayoutBuilder(
        builder: (context, c) {
          // Responsive sizing
          final double size = (c.maxWidth * 0.30).clamp(120.0, 200.0);
          final double numberSize = (size / 4.1).clamp(28, 48);
          final double unitSize = (size / 11.5).clamp(12, 18);
          final double lineW = (size / 20).clamp(15, 22);

          return Row(
            children: [
              CircularPercentIndicator(
                radius: size / 2,
                lineWidth: lineW,
                percent: pct,
                animation: true,
                animateFromLastPercent: true,
                circularStrokeCap: CircularStrokeCap.round,
                backgroundColor: color.withOpacity(.15),
                progressColor: color,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value.toStringAsFixed(2),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontSize: numberSize,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                    SizedBox(height: size * 0.02),
                    Text('mg/L',
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: unitSize,
                          height: 1.0,
                        )),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.bubble_chart, color: color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Dissolved Oxygen',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    const Text('Safe > 4.0 mg/L',
                        style: TextStyle(color: Colors.black54)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}