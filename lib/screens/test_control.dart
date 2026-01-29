import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// A ready-to-drop-in control screen for offline ESP8266 control over HTTP.
///
/// Assumes the ESP8266 is running a SoftAP HTTP server at 192.168.4.1
/// with endpoints:
///   GET /status -> {"status":"ON"|"OFF"}
///   GET /relay/ON
///   GET /relay/OFF
///
/// Usage:
///   MaterialApp(home: ControlScreen())
///
class ControlScreen extends StatefulWidget {
  const ControlScreen({super.key});

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  final TextEditingController _ipCtrl = TextEditingController(text: '192.168.4.1');
  String _status = 'unknown';
  bool _isOn = false;
  bool _busy = false;
  DateTime? _lastPing;
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    _poller = Timer.periodic(const Duration(seconds: 8), (_) => _refreshStatus());
  }

  @override
  void dispose() {
    _poller?.cancel();
    _ipCtrl.dispose();
    super.dispose();
  }

  Uri _uri(String path) => Uri.parse('http://${_ipCtrl.text.trim()}$path');

  Future<void> _refreshStatus() async {
    setState(() => _busy = true);
    try {
      final r = await http.get(_uri('/status')).timeout(const Duration(seconds: 3));
      if (r.statusCode == 200) {
        final js = jsonDecode(r.body) as Map<String, dynamic>;
        final s = (js['status'] ?? '').toString().toUpperCase();
        setState(() {
          _status = s.isEmpty ? 'unknown' : s;
          _isOn = s == 'ON';
          _lastPing = DateTime.now();
        });
      } else {
        _showToast('Status error ${r.statusCode}');
      }
    } catch (e) {
      _showToast('ESP not reachable');
      setState(() {
        _status = 'offline';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRelay(bool turnOn) async {
    setState(() => _busy = true);
    try {
      final path = turnOn ? '/relay/ON' : '/relay/OFF';
      final r = await http.get(_uri(path)).timeout(const Duration(seconds: 3));
      if (r.statusCode == 200) {
        await _refreshStatus();
      } else {
        _showToast('Command error ${r.statusCode}');
      }
    } catch (e) {
      _showToast('Failed to send command');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshStatus,
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 120,
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsetsDirectional.only(start: 16, bottom: 12),
                  title: Row(
                    children: [
                      Icon(Icons.router, size: 18, color: Colors.white.withOpacity(0.9)),
                      const SizedBox(width: 8),
                      const Text('ESP8266 Controller'),
                    ],
                  ),
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [Colors.blueGrey.shade900, Colors.blueGrey.shade700]
                            : [Colors.indigo.shade400, Colors.blue.shade400],
                      ),
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: _busy ? null : _refreshStatus,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: _ConnectionCard(
                    ipCtrl: _ipCtrl,
                    busy: _busy,
                    status: _status,
                    lastPing: _lastPing,
                    onTest: _refreshStatus,
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: _RelayCard(
                    isOn: _isOn,
                    busy: _busy,
                    onToggle: (v) => _setRelay(v),
                  ),
                ),
              ),

              // You can add more cards here (e.g., PWM slider, sensor readouts)
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.ipCtrl,
    required this.busy,
    required this.status,
    required this.lastPing,
    required this.onTest,
  });

  final TextEditingController ipCtrl;
  final bool busy;
  final String status;
  final DateTime? lastPing;
  final Future<void> Function() onTest;

  @override
  Widget build(BuildContext context) {
    final ok = status.toUpperCase() == 'ON' || status.toLowerCase() == 'off' || status == 'unknown' || status == 'offline' ? status : status; // keep raw

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.wifi_tethering),
                const SizedBox(width: 8),
                const Text('Connection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const Spacer(),
                _StatusChip(status: status),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ipCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'ESP IP / Host',
                hintText: 'e.g., 192.168.4.1',
                prefixIcon: Icon(Icons.link),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: busy ? null : onTest,
                  icon: const Icon(Icons.event_busy),
                  label: const Text('Test /status'),
                ),
                const SizedBox(width: 12),
                if (lastPing != null)
                  Text(
                    'Last: ${_fmtTime(lastPing!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const Spacer(),
                Text('Raw: $ok', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class _RelayCard extends StatelessWidget {
  const _RelayCard({required this.isOn, required this.busy, required this.onToggle});

  final bool isOn;
  final bool busy;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.power_settings_new),
                const SizedBox(width: 8),
                const Text('Relay Control', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const Spacer(),
                _GlowDot(active: isOn),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(
                      color: isOn ? Colors.green.withOpacity(0.12) : theme.colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isOn ? Colors.green : theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(isOn ? 'ON' : 'OFF', style: theme.textTheme.titleMedium),
                        Switch(
                          value: isOn,
                          onChanged: busy ? null : onToggle,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.icon(
                  onPressed: busy || isOn ? null : () => onToggle(true),
                  icon: const Icon(Icons.flash_on),
                  label: const Text('Turn ON'),
                ),
                OutlinedButton.icon(
                  onPressed: busy || !isOn ? null : () => onToggle(false),
                  icon: const Icon(Icons.flash_off),
                  label: const Text('Turn OFF'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    Color bg;
    String label;

    if (s == 'on') {
      bg = Colors.green;
      label = 'ONLINE';
    } else if (s == 'off') {
      bg = Colors.orange;
      label = 'RESPONDED';
    } else if (s == 'offline') {
      bg = Colors.red;
      label = 'OFFLINE';
    } else {
      bg = Colors.grey;
      label = status.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    );
  }
}

class _GlowDot extends StatefulWidget {
  const _GlowDot({required this.active});
  final bool active;

  @override
  State<_GlowDot> createState() => _GlowDotState();
}

class _GlowDotState extends State<_GlowDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? Colors.green : Colors.grey;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.5, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: color.withOpacity(0.6), blurRadius: 8, spreadRadius: 1),
          ],
        ),
      ),
    );
  }
}
