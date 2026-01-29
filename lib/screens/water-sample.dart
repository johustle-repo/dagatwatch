// lib/screens/water_sample.dart
import 'dart:async';
import 'dart:ui';
import 'package:daget_watch_app/widgets/drawerpage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// ===== RTDB paths =====
const String COLOR_NODE = 'color-sensor-latest';
const String RELAY_STATUS_NODE = 'relay/status';
const String COMMANDS_NODE = 'commands';

class WaterSampleScreen extends StatefulWidget {
  const WaterSampleScreen({super.key});
  @override
  State<WaterSampleScreen> createState() => _WaterSampleScreenState();
}

class _WaterSampleScreenState extends State<WaterSampleScreen> {
  String? _lastNotifiedToken;

  // Debounced in-app alert when detectedColor == RED
  void _maybeNotifyRed(BuildContext context, Map<String, dynamic> data) {
    if (!mounted) return; // Guard against calls after widget is disposed
    final detected = (data['detectedColor'] ?? '').toString().trim().toUpperCase();
    if (detected != 'RED') return;

    final token =
        '${data['timestamp']}_${data['redValue']}_${data['greenValue']}_${data['blueValue']}';
    if (_lastNotifiedToken == token) return;
    _lastNotifiedToken = token;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ALERT: Color Sensor detected RED'),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 3),
      ),
    );

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Red Sample Detected'),
        content: const Text(
          'The color sensor reported RED. Please verify the sample and follow your SOP.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Acknowledge'),
          ),
        ],
      ),
    );
  }

  Future<void> _queueCollect() async {
    final root = FirebaseDatabase.instance.ref();
    await root.child('$COMMANDS_NODE/collect_water_sample').set({
      'requested_at': ServerValue.timestamp,
      'requested_by': FirebaseAuth.instance.currentUser?.email ?? 'unknown',
      'status': 'queued',
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Collect command queued')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref(COLOR_NODE);

    // ===== Responsive scale (phone → tablet) =====
    final w = MediaQuery.of(context).size.width;
    final s = _Scaler(w); // use s.space(), s.font(), s.icon(), s.box()

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text(
          'Water Sample',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
            child: Container(color: Colors.black.withOpacity(0.05)),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.science_outlined),
            tooltip: 'Collect Water Sample',
            onPressed: _queueCollect,
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: const AppDrawer(),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF3E0108), Color(0xFF5E0111), Color(0xFF730217)],
            stops: [0.0, 0.5, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              s.space(12), s.space(8), s.space(12), s.space(12),
            ),
            child: StreamBuilder<DatabaseEvent>(
              stream: ref.onValue,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const _CenterLoader();
                }
                if (snap.hasError) {
                  return _glassError('RTDB error: ${snap.error}');
                }
                if (!snap.hasData || snap.data!.snapshot.value == null) {
                  return _glassError('No data at /$COLOR_NODE');
                }

                // Normalize payload
                final raw = snap.data!.snapshot.value as Map<Object?, Object?>;
                final data = raw.map((k, v) => MapEntry(k.toString(), v));

                // Schedule side-effect safely after the build completes.
                scheduleMicrotask(() => _maybeNotifyRed(context, data));

                // Values
                final red = _asInt(data['redValue']);
                final green = _asInt(data['greenValue']);
                final blue = _asInt(data['blueValue']);
                final detected =
                (data['detectedColor'] ?? '').toString().trim().toUpperCase();
                final tsPretty = _formatTs(data['timestamp']);
                final danger = detected == 'RED';

                // Use the detected string to determine the color, ignoring the
                // problematic low RGB values for the swatch.
                final swatchColor = _getColorFromString(detected);


                return ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _GlassCard(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          s.space(16), s.space(16), s.space(16), s.space(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _Pill.chip('Color Sensor', Colors.deepPurple, s: s),
                                const Spacer(),
                                Icon(Icons.schedule, size: s.icon(16), color: Colors.black54),
                                SizedBox(width: s.space(6)),
                                Text(
                                  tsPretty,
                                  style: TextStyle(color: Colors.black54, fontSize: s.font(12)),
                                ),
                              ],
                            ),
                            SizedBox(height: s.space(14)),

                            // BIGGER controls group
                            _ControlsStrip(onCollect: _queueCollect, s: s),

                            if (danger) ...[
                              SizedBox(height: s.space(12)),
                              _BannerBar(
                                icon: Icons.warning_amber_rounded,
                                text: 'RED detected — investigate sample immediately',
                                color: Colors.red.shade700,
                                s: s,
                              ),
                            ],

                            SizedBox(height: s.space(14)),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _AnimatedSwatch(color: swatchColor, size: s.box(96, max: 132)),
                                SizedBox(width: s.space(16)),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.circle,
                                              size: s.icon(12),
                                              color: _colorForDetected(detected)),
                                          SizedBox(width: s.space(6)),
                                          Text(
                                            'Detected: $detected',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: s.font(18),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: s.space(10)),
                                      _RgbBar(
                                          label: 'R',
                                          value: red,
                                          color: Colors.red.shade700,
                                          s: s),
                                      SizedBox(height: s.space(8)),
                                      _RgbBar(
                                          label: 'G',
                                          value: green,
                                          color: Colors.green.shade700,
                                          s: s),
                                      SizedBox(height: s.space(8)),
                                      _RgbBar(
                                          label: 'B',
                                          value: blue,
                                          color: Colors.blue.shade700,
                                          s: s),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ===== helpers =====

  // This function maps the detected color string to a vibrant, predefined color.
  Color _getColorFromString(String detectedColor) {
    switch (detectedColor) {
      case 'RED':
        return const Color(0xFFD32F2F); // A strong red
      case 'GREEN':
        return const Color(0xFF388E3C); // A strong green
      case 'BLUE':
        return const Color(0xFF1976D2); // A strong blue
      case 'YELLOW':
        return const Color(0xFFFBC02D);
      case 'ORANGE':
        return const Color(0xFFF57C00);
      case 'BROWN':
        return const Color(0xFF5D4037);
      case 'BLACK':
        return const Color(0xFF212121);
      case 'WHITE':
        return const Color(0xFFFAFAFA);
      default:
      // Fallback to a dark gray if unknown, similar to original issue
        return const Color(0xFF37474F);
    }
  }

  int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  String _formatTs(dynamic ts) {
    if (ts == null) return '--';
    if (ts is int) {
      final dt = ts > 9999999999
          ? DateTime.fromMillisecondsSinceEpoch(ts)
          : DateTime.fromMillisecondsSinceEpoch(ts * 1000);
      return DateFormat('yyyy-MM-dd HH:mm:ss').format(dt.toLocal());
    }
    final s = ts.toString();
    try {
      final iso = DateTime.parse(s.contains('T') ? s : s.replaceAll(' ', 'T'));
      return DateFormat('yyyy-MM-dd HH:mm:ss').format(iso.toLocal());
    } catch (_) {
      try {
        return DateFormat('yyyy-MM-dd HH:mm:ss').format(
          DateFormat('yyyy-MM-dd HH:mm:ss').parseUtc(s).toLocal(),
        );
      } catch (_) {
        return s;
      }
    }
  }

  Color _colorForDetected(String detected) {
    switch (detected) {
      case 'RED':
        return Colors.red.shade700;
      case 'GREEN':
        return Colors.green.shade700;
      case 'BLUE':
        return Colors.blue.shade700;
      case 'YELLOW':
        return Colors.amber.shade700;
      case 'ORANGE':
        return Colors.orange.shade700;
      case 'BROWN':
        return Colors.brown.shade700;
      case 'BLACK':
        return Colors.black87;
      case 'WHITE':
        return Colors.grey.shade400;
      default:
        return Colors.blueGrey.shade700;
    }
  }
}

/// ===== Sizer for responsive UI =====
class _Scaler {
  final double w;
  _Scaler(this.w);

  // Base at ~390px width; clamp up for tablets
  double get _k => (w / 390).clamp(1.0, 1.8);

  double space(double v) => v * _k;
  double font(double v) => (v * (_k + 0.05)).clamp(v, v * 1.9);
  double icon(double v) => (v * (_k + 0.1)).clamp(v, v * 2.0);
  double box(double v, {double max = 999}) => (v * (_k + 0.15)).clamp(v, max);
}

/// ===== UI bits =====

class _ControlsStrip extends StatelessWidget {
  final VoidCallback onCollect;
  final _Scaler s;
  const _ControlsStrip({required this.onCollect, required this.s});

  @override
  Widget build(BuildContext context) {
    // Dial this up or down if you want.
    const double boost = 1.25;

    return _GlassInner(
      padding: EdgeInsets.all(s.space(16) * boost),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // BIG, WIDE Collect button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onCollect,
              icon: Icon(Icons.science, size: s.icon(24) * boost),
              label: Padding(
                padding: EdgeInsets.symmetric(vertical: s.space(2) * boost),
                child: Text(
                  'Collect Water Sample',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: s.font(9) * boost,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .2,
                  ),
                ),
              ),
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFF3E0108),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(
                  horizontal: s.space(11) * boost,
                  vertical: s.space(7) * boost,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          SizedBox(height: s.space(14) * boost),

          // BIG Relay control
          Align(
            alignment: Alignment.centerLeft,
            child: _RelayControlFancy(s: s, boost: boost),
          ),
        ],
      ),
    );
  }
}

class _RelayControlFancy extends StatelessWidget {
  final _Scaler s;
  final double boost;
  const _RelayControlFancy({required this.s, this.boost = 1.0});

  Future<void> _setRelay(BuildContext context, bool value) async {
    final ref = FirebaseDatabase.instance.ref(RELAY_STATUS_NODE);
    try {
      await ref.set(value);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Relay ${value ? "OFF" : "ON"} command sent')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update relay: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref(RELAY_STATUS_NODE);
    return StreamBuilder<DatabaseEvent>(
      stream: ref.onValue,
      builder: (context, snap) {
        final bool relayOn = (snap.data?.snapshot.value == true);

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: s.space(14) * boost,
            vertical: s.space(12) * boost,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black12),
          ),
          child: Wrap(
            spacing: s.space(12) * boost,
            runSpacing: s.space(12) * boost,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Pill.chip('Relay', relayOn ? Colors.green : Colors.red, s: s),
              IntrinsicWidth(
                child: Row(
                  mainAxisSize: MainAxisSize.max, // Allows children to expand
                  children: [
                    Expanded(
                      child: _SegButton(
                        label: 'OFF',
                        selected: relayOn,
                        onTap: () => _setRelay(context, true),
                        s: s,
                        boost: boost,
                        minWidth: 0, // minWidth is less critical with Expanded
                      ),
                    ),
                    Expanded(
                      child: _SegButton(
                        label: 'ON',
                        selected: !relayOn,
                        onTap: () => _setRelay(context, false),
                        s: s,
                        boost: boost,
                        minWidth: 0, // minWidth is less critical with Expanded
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SegButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final _Scaler s;
  final double boost;
  final double minWidth;
  const _SegButton({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.s,
    this.boost = 1.0,
    this.minWidth = 60,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: minWidth * boost),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.symmetric(
            horizontal: s.space(16) * boost,
            vertical: s.space(10) * boost,
          ),
          decoration: BoxDecoration(
            color: selected ? Colors.black.withOpacity(0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: s.font(14) * boost,
              letterSpacing: .2,
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedSwatch extends StatelessWidget {
  final Color color;
  final double size;
  const _AnimatedSwatch({required this.color, required this.size});
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black12),
        boxShadow: [
          BoxShadow(color: color.withOpacity(.25), blurRadius: 24, spreadRadius: 1),
        ],
      ),
    );
  }
}

class _RgbBar extends StatelessWidget {
  final String label;
  final int value; // 0..255
  final Color color;
  final _Scaler s;
  const _RgbBar({required this.label, required this.value, required this.color, required this.s});

  @override
  Widget build(BuildContext context) {
    final pct = (value.clamp(0, 255)) / 255.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          SizedBox(
            width: s.space(22),
            child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: s.font(13))),
          ),
          SizedBox(width: s.space(8)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: s.space(14),
                backgroundColor: color.withOpacity(.14),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          SizedBox(width: s.space(10)),
          SizedBox(
            width: s.space(44),
            child: Text(
              '$value',
              textAlign: TextAlign.right,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: s.font(13)),
            ),
          ),
        ]),
      ],
    );
  }
}

class _BannerBar extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final _Scaler s;
  const _BannerBar({required this.icon, required this.text, required this.color, required this.s});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: s.space(14), vertical: s.space(12)),
      decoration: BoxDecoration(
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: s.icon(18)),
          SizedBox(width: s.space(8)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: s.font(14)),
            ),
          ),
        ],
      ),
    );
  }
}

/// ===== shared glass widgets =====
class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(.65)),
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
        color: Colors.white.withOpacity(.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(.65)),
      ),
      child: child,
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final _Scaler s;
  const _Pill({required this.label, required this.color, required this.s});
  factory _Pill.chip(String label, Color color, {required _Scaler s}) =>
      _Pill(label: label, color: color, s: s);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: s.space(12), vertical: s.space(7)),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(CupertinoIcons.dot_radiowaves_left_right, size: s.icon(16), color: color),
        SizedBox(width: s.space(6)),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: s.font(12)),
        ),
      ]),
    );
  }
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

Widget _glassError(String message) {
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