import 'dart:ui' show ImageFilter;
import 'package:daget_watch_app/widgets/drawerpage.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  Future<void> _safeLaunch(Uri uri, BuildContext context) async {
    final ok = await canLaunchUrl(uri);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF3E0108),
      ),
      drawer: AppDrawer(),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF3E0108), Color(0xFF730217)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.question_answer, color: cs.primary),
                          const SizedBox(width: 8),
                          Text('Quick FAQ',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const _FaqItem(
                        q: 'Why is my dashboard not updating?',
                        a: 'Check internet connectivity and ensure your device is sending data. '
                            'If you changed database keys, re-open the app to refresh listeners.',
                      ),
                      const _FaqItem(
                        q: 'How are alerts calculated?',
                        a: 'Defaults: DO < 4.0 mg/L, pH outside 7.8–8.6, NH₃ ≥ 0.05 ppm. '
                            'You can adjust thresholds in Settings → Alert thresholds.',
                      ),
                      const _FaqItem(
                        q: 'How do I report a red tide event?',
                        a: 'Go to Dashboard → Report Red Tide. You can add photos and GPS location.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.contact_support, color: cs.primary),
                          const SizedBox(width: 8),
                          Text('Contact',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ListTile(
                        leading: const Icon(Icons.email_outlined),
                        title: const Text('Email support'),
                        subtitle: const Text('support@dagetwatch.app'),
                        onTap: () => _safeLaunch(
                          Uri.parse('mailto:support@dagetwatch.app?subject=DagetWatch%20Support'),
                          context,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.link_outlined),
                        title: const Text('Documentation / Wiki'),
                        subtitle: const Text('Guides and troubleshooting'),
                        onTap: () => _safeLaunch(
                          Uri.parse('https://example.com/dagetwatch/docs'),
                          context,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: const Text('Privacy Policy'),
                        onTap: () => _safeLaunch(
                          Uri.parse('https://example.com/dagetwatch/privacy'),
                          context,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: const Text('Terms of Service'),
                        onTap: () => _safeLaunch(
                          Uri.parse('https://example.com/dagetwatch/terms'),
                          context,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: cs.primary),
                          const SizedBox(width: 8),
                          Text('About',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'DagetWatch is an IoT-powered red tide monitoring system. '
                            'It aggregates sensor readings, community reports, and alerts to help '
                            'operators make fast decisions.',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          _Tag('Version 1.0.0'),
                          _Tag('Made with Flutter'),
                        ],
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
}

class _FaqItem extends StatelessWidget {
  const _FaqItem({required this.q, required this.a});
  final String q;
  final String a;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      title: Text(q, style: const TextStyle(fontWeight: FontWeight.w700)),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(a),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(.05),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.black.withOpacity(.12)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }
}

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
