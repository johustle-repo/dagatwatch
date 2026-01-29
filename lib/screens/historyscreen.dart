// lib/screens/history.dart
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:daget_watch_app/widgets/drawerpage.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

const String HISTORY_NODE = 'dagetwatch-sensor-reading';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _metric = 'doValue'; // doValue | temperature | phValue | tdsValue | ammoniaPPM | env_temp | env_hum
  int _hours = 24;

  List<_Point> _raw = [];
  List<_Point> _points = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final snap = await FirebaseDatabase.instance.ref(HISTORY_NODE).get();
      if (snap.value == null) {
        setState(() {
          _raw = [];
          _points = [];
          _loading = false;
          _error = 'No history found at $HISTORY_NODE';
        });
        return;
      }

      final raw = snap.value as Map<dynamic, dynamic>;
      final all = <_Point>[];
      for (final e in raw.entries) {
        final v = e.value;
        if (v is Map) {
          final ts = v['timestamp'] ?? v['Timestamp'] ?? v['time'];
          final dt = _parseTs(ts);
          if (dt == null) continue;
          all.add(_Point(dt, _toDouble(v[_metric])));
        }
      }
      all.sort((a, b) => a.t.compareTo(b.t));
      _raw = all;
      _applyWindow();

      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to load history: $e';
      });
    }
  }

  void _applyWindow() {
    final cutoff = DateTime.now().subtract(Duration(hours: _hours));
    _points = _raw.where((p) => p.t.isAfter(cutoff)).toList();
    if (_points.isEmpty && _raw.isNotEmpty) {
      _points = _raw.takeLast(200);
    }
    setState(() {});
  }

  // Helpers
  double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  DateTime? _parseTs(dynamic ts) {
    if (ts == null) return null;
    final s = ts.toString().trim();
    try {
      final iso = DateTime.parse(s.contains('T') ? s : s.replaceAll(' ', 'T'));
      return iso.isUtc ? iso.toLocal() : iso;
    } catch (_) {}
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parseUtc(s).toLocal();
    } catch (_) {}
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parse(s);
    } catch (_) {}
    return null;
  }

  _MetricMeta get meta {
    switch (_metric) {
      case 'doValue':
        return const _MetricMeta('Dissolved Oxygen', 'mg/L', color: Colors.green, safeLine: 4.0, safeNote: 'Safe > 4.0 mg/L');
      case 'temperature':
        return const _MetricMeta('Water Temp', '°C', color: Colors.orange);
      case 'phValue':
        return const _MetricMeta('pH', '', color: Colors.teal, safeNote: 'Target 7.8 – 8.6');
      case 'tdsValue':
        return const _MetricMeta('TDS', 'ppm', color: Colors.indigo);
      case 'ammoniaPPM':
        return const _MetricMeta('Ammonia', 'ppm', color: Colors.deepPurple, safeNote: '< 0.05 ppm preferred');
      case 'env_temp':
        return const _MetricMeta('Air Temp', '°C', color: Colors.brown);
      case 'env_hum':
        return const _MetricMeta('Humidity', '%', color: Colors.blueGrey);
      default:
        return const _MetricMeta('Value', '', color: Colors.blueGrey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;

    // Global text downscale (safe clamp)
    final textFactor = 0.92; // ~8% smaller overall
    final clamped = mq.copyWith(
      textScaler: TextScaler.linear(
        (mq.textScaler.textScaleFactor * textFactor).clamp(0.88, 0.98),
      ),
    );

    // Compact chart height, adaptive
    final double chartH = (size.height * 0.32).clamp(220.0, 300.0);

    final theme = Theme.of(context).copyWith(
      visualDensity: VisualDensity.compact,
      textTheme: Theme.of(context).textTheme.apply(fontSizeFactor: 0.92),
      chipTheme: Theme.of(context).chipTheme.copyWith(
        labelStyle: Theme.of(context).textTheme.bodySmall,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
    );

    return MediaQuery(
      data: clamped,
      child: Theme(
        data: theme,
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 48,
            backgroundColor: const Color(0xFF3E0108),
            title: const Text('History',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            actionsIconTheme: const IconThemeData(color: Colors.white, size: 20),
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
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
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? _GlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_error!, style: const TextStyle(fontSize: 12))),
                      ],
                    ),
                  ),
                )
                    : Column(
                  children: [
                    // Controls
                    _GlassCard(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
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
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _winChip('24h', 24),
                                const SizedBox(width: 6),
                                _winChip('48h', 48),
                                const SizedBox(width: 6),
                                _winChip('72h', 72),
                                const Spacer(),
                                Text('${_points.length} pts',
                                    style: const TextStyle(color: Colors.black54, fontSize: 11)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Chart
                    _GlassCard(
                      child: SizedBox(
                        height: chartH,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 10, 12, 6),
                          child: _TimeSeriesChart(points: _points, meta: meta),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Expanded history list (metric-aware)
                    Expanded(
                      child: _HistoryList(
                        limit: 150,
                        metric: _metric,
                      ),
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

  // UI helpers
  Widget _chip(String label, String key) {
    final selected = _metric == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        onSelected: (v) {
          if (!v) return;
          setState(() => _metric = key);
          _load(); // refetch with new metric series
        },
      ),
    );
  }

  Widget _winChip(String label, int hours) {
    final selected = _hours == hours;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (v) {
        if (!v) return;
        setState(() => _hours = hours);
        _applyWindow();
      },
    );
  }
}

/// === Line chart ===
class _TimeSeriesChart extends StatelessWidget {
  final List<_Point> points;
  final _MetricMeta meta;
  const _TimeSeriesChart({required this.points, required this.meta});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Text('No data in the selected window.', style: TextStyle(fontSize: 12)),
        ),
      );
    }

    final labels = <int, String>{};
    final dfShort = DateFormat('MM-dd HH:mm');
    final dfTick = DateFormat('HH:mm');
    final n = points.length;

    final step = max(1, (n / 6).floor());
    for (int i = 0; i < n; i += step) {
      labels[i] = dfTick.format(points[i].t);
    }
    labels[n - 1] = dfShort.format(points.last.t);

    final minY = points.map((e) => e.y).reduce(min);
    final maxY = points.map((e) => e.y).reduce(max);
    final pad = (maxY - minY).abs() * 0.15;
    final viewMinY = (minY - pad).floorToDouble();
    final viewMaxY = (maxY + pad).ceilToDouble();

    final color = meta.color;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (n - 1).toDouble(),
        minY: viewMinY.isFinite ? viewMinY : 0,
        maxY: viewMaxY.isFinite ? viewMaxY : 1,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: max(1, (viewMaxY - viewMinY) / 4),
          getDrawingHorizontalLine: (_) => const FlLine(color: Colors.black12, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (x, _) {
                final idx = x.round();
                final label = labels[idx];
                if (label == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(label, style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (y, _) => Text(y.toStringAsFixed(0), style: const TextStyle(fontSize: 10)),
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            getTooltipItems: (spots) => spots.map((s) {
              final idx = s.x.round().clamp(0, n - 1);
              final p = points[idx];
              final ts = DateFormat('yyyy-MM-dd HH:mm:ss').format(p.t);
              return LineTooltipItem(
                '${meta.name}\n$ts\n${p.y.toStringAsFixed(2)} ${meta.unit}',
                const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              );
            }).toList(),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (meta.safeLine != null)
              HorizontalLine(
                y: meta.safeLine!,
                color: Colors.green.withOpacity(.6),
                strokeWidth: 2,
                dashArray: const [6, 6],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.centerRight,
                  style: const TextStyle(fontSize: 10, color: Colors.black87),
                  labelResolver: (_) => meta.safeNote ?? 'Safe',
                ),
              ),
          ],
        ),
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(n, (i) => FlSpot(i.toDouble(), points[i].y)),
            isCurved: true,
            color: color,
            barWidth: 2.5, // thinner line
            dotData: FlDotData(show: n <= 100),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [color.withOpacity(.22), color.withOpacity(.02)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
        borderData: FlBorderData(show: true, border: Border.all(color: Colors.black12)),
      ),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }
}

/// === Metric-aware, filterable history list ===
class _HistoryList extends StatefulWidget {
  const _HistoryList({super.key, this.limit = 100, required this.metric});
  final int limit;
  final String metric;

  @override
  State<_HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends State<_HistoryList> {
  bool loading = true;
  String? error;
  bool alertsOnly = false;

  List<_Reading> _all = [];
  List<_Reading> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _HistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.metric != widget.metric) {
      _applyFilter();
    }
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final snap = await FirebaseDatabase.instance.ref(HISTORY_NODE).get();
      if (snap.value == null) {
        setState(() {
          _all = [];
          _items = [];
          loading = false;
        });
        return;
      }

      final raw = snap.value as Map<dynamic, dynamic>;
      final list = <_Reading>[];
      for (final e in raw.entries) {
        final m = e.value;
        if (m is Map) {
          final dt = _parseTs(m['timestamp'] ?? m['Timestamp'] ?? m['time']);
          if (dt == null) continue;
          list.add(_Reading(
            t: dt,
            doValue: _toDouble(m['doValue']),
            waterTemp: _toDouble(m['temperature']),
            phValue: _toDouble(m['phValue']),
            tdsValue: _toDouble(m['tdsValue']),
            ammoniaPPM: _toDouble(m['ammoniaPPM']),
            airTemp: _toDouble(m['env_temp']),
            humidity: _toDouble(m['env_hum']),
          ));
        }
      }

      list.sort((a, b) => b.t.compareTo(a.t)); // newest first
      _all = list.take(widget.limit).toList();
      _applyFilter();

      setState(() => loading = false);
    } catch (e) {
      setState(() {
        error = 'Failed to load history list: $e';
        loading = false;
      });
    }
  }

  void _applyFilter() {
    var rows = List<_Reading>.from(_all);
    if (alertsOnly) rows = rows.where(_isAlertForMetric).toList();
    rows = rows.where((r) => _metricValue(r) != null).toList();
    setState(() => _items = rows);
  }

  // Metric helpers
  double? _metricValue(_Reading r) {
    switch (widget.metric) {
      case 'doValue':     return r.doValue;
      case 'temperature': return r.waterTemp;
      case 'phValue':     return r.phValue;
      case 'tdsValue':    return r.tdsValue;
      case 'ammoniaPPM':  return r.ammoniaPPM;
      case 'env_temp':    return r.airTemp;
      case 'env_hum':     return r.humidity;
      default:            return null;
    }
  }

  String _metricLabelShort() {
    switch (widget.metric) {
      case 'doValue':     return 'DO';
      case 'temperature': return 'WT';
      case 'phValue':     return 'pH';
      case 'tdsValue':    return 'TDS';
      case 'ammoniaPPM':  return 'NH₃';
      case 'env_temp':    return 'Air';
      case 'env_hum':     return 'Hum';
      default:            return '';
    }
  }

  String _metricUnit() {
    switch (widget.metric) {
      case 'doValue':     return 'mg/L';
      case 'temperature': return '°C';
      case 'phValue':     return '';
      case 'tdsValue':    return 'ppm';
      case 'ammoniaPPM':  return 'ppm';
      case 'env_temp':    return '°C';
      case 'env_hum':     return '%';
      default:            return '';
    }
  }

  Color _metricColor() {
    switch (widget.metric) {
      case 'doValue':     return Colors.green.shade700;
      case 'temperature': return Colors.orange.shade700;
      case 'phValue':     return Colors.teal.shade700;
      case 'tdsValue':    return Colors.indigo.shade700;
      case 'ammoniaPPM':  return Colors.deepPurple.shade700;
      case 'env_temp':    return Colors.brown.shade700;
      case 'env_hum':     return Colors.blueGrey.shade700;
      default:            return Colors.blueGrey.shade700;
    }
  }

  bool _isAlertForMetric(_Reading r) {
    switch (widget.metric) {
      case 'doValue': return r.doValue < 4.0;
      case 'phValue': return r.phValue < 7.8 || r.phValue > 8.6;
      case 'ammoniaPPM': return r.ammoniaPPM >= 0.05;
      default: return false;
    }
  }

  // local helpers
  DateTime? _parseTs(dynamic ts) {
    if (ts == null) return null;
    final s = ts.toString().trim();
    try {
      final iso = DateTime.parse(s.contains('T') ? s : s.replaceAll(' ', 'T'));
      return iso.isUtc ? iso.toLocal() : iso;
    } catch (_) {}
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parseUtc(s).toLocal();
    } catch (_) {}
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parse(s);
    } catch (_) {}
    return null;
  }

  double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('yyyy-MM-dd HH:mm:ss');

    if (loading) {
      return const _GlassCard(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (error != null) {
      return _GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.red),
              const SizedBox(width: 8),
              Expanded(child: Text(error!, style: const TextStyle(fontSize: 12))),
            ],
          ),
        ),
      );
    }
    if (_all.isEmpty) {
      return const _GlassCard(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Center(child: Text('No recent history.', style: TextStyle(fontSize: 12))),
        ),
      );
    }

    final unit = _metricUnit();
    final color = _metricColor();
    final label = _metricLabelShort();

    return _GlassCard(
      child: Column(
        children: [
          // Filter row
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All', style: TextStyle(fontSize: 12)),
                  selected: !alertsOnly,
                  onSelected: (v) {
                    if (v) {
                      alertsOnly = false;
                      _applyFilter();
                    }
                  },
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('Alerts only', style: TextStyle(fontSize: 12)),
                  selected: alertsOnly,
                  onSelected: (v) {
                    if (v) {
                      alertsOnly = true;
                      _applyFilter();
                    }
                  },
                ),
                const Spacer(),
                Text('${_items.length} shown',
                    style: const TextStyle(color: Colors.black54, fontSize: 11)),
              ],
            ),
          ),
          const Divider(height: 1),

          // List grows; shows only selected metric
          Expanded(
            child: _items.isEmpty
                ? const Center(child: Text('Nothing to show for this metric.', style: TextStyle(fontSize: 12)))
                : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final r = _items[i];
                final v = _metricValue(r) ?? 0;
                final isAlert = _isAlertForMetric(r);
                final tileColor = isAlert ? Colors.red.shade700 : color;

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: tileColor.withOpacity(.12),
                    child: Icon(
                      isAlert ? Icons.warning_amber_rounded : Icons.check_circle,
                      color: tileColor,
                      size: 18,
                    ),
                  ),
                  title: Text(df.format(r.t),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: tileColor.withOpacity(.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: tileColor.withOpacity(.25)),
                      ),
                      child: Text(
                        '$label ${_format(v, unit)}',
                        style: TextStyle(color: tileColor, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ),
                  trailing: Text(
                    _format(v, unit),
                    style: TextStyle(fontWeight: FontWeight.w800, color: tileColor, fontSize: 14),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _format(double v, String unit) {
    final str = (widget.metric == 'phValue')
        ? v.toStringAsFixed(2)
        : (widget.metric == 'tdsValue' || widget.metric == 'env_hum')
        ? v.toStringAsFixed(0)
        : v.toStringAsFixed(2);
    return unit.isEmpty ? str : '$str $unit';
  }
}

/// Models & visuals
class _Reading {
  final DateTime t;
  final double doValue;
  final double waterTemp;
  final double phValue;
  final double tdsValue;
  final double ammoniaPPM;
  final double airTemp;
  final double humidity;

  _Reading({
    required this.t,
    required this.doValue,
    required this.waterTemp,
    required this.phValue,
    required this.tdsValue,
    required this.ammoniaPPM,
    required this.airTemp,
    required this.humidity,
  });
}

class _Point {
  final DateTime t;
  final double y;
  _Point(this.t, this.y);
}

class _MetricMeta {
  final String name;
  final String unit;
  final String? safeNote;
  final double? safeLine;
  final Color color;
  const _MetricMeta(this.name, this.unit, {this.safeNote, this.safeLine, required this.color});
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14), // a bit tighter
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.90),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(.65)),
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

extension _TakeLast<E> on List<E> {
  List<E> takeLast(int n) {
    if (isEmpty) return <E>[];
    final start = length - n;
    return sublist(start < 0 ? 0 : start);
  }
}
