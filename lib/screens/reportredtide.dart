// lib/screens/report_redtide.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:daget_watch_app/widgets/drawerpage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

// ---------------- Cloudinary config ----------------
// NOTE: For production, prefer signed uploads via your backend.
const String CLOUDINARY_CLOUD_NAME = 'dqezoipdk';
const String CLOUDINARY_UPLOAD_PRESET = 'dqezoipdk';
const String CLOUDINARY_BASE =
    'https://api.cloudinary.com/v1_1/$CLOUDINARY_CLOUD_NAME/image/upload';
// ---------------------------------------------------

class ReportRedTideScreen extends StatefulWidget {
  const ReportRedTideScreen({super.key});

  @override
  State<ReportRedTideScreen> createState() => _ReportRedTideScreenState();
}

class _ReportRedTideScreenState extends State<ReportRedTideScreen> {
  final _formKey = GlobalKey<FormState>();

  String _severity = 'Moderate'; // Low | Moderate | High | Critical
  final _description = TextEditingController();
  final _contact = TextEditingController();
  final _locationText = TextEditingController();

  double? _lat;
  double? _lng;

  final List<XFile> _images = [];
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    _contact.dispose();
    _locationText.dispose();
    super.dispose();
  }

  Future<void> _showSettingsDialog({
    required String title,
    required String message,
    bool offerLocationSettings = false,
  }) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          if (offerLocationSettings)
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await Geolocator.openLocationSettings();
              },
              child: const Text('Location settings'),
            ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Geolocator.openAppSettings();
            },
            child: const Text('Open App Settings'),
          ),
        ],
      ),
    );
  }

  void _setError(String msg) {
    setState(() => _error = msg);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------- Permissions: location ----------
  Future<bool> _ensureLocationReady() async {
    final svcEnabled = await Geolocator.isLocationServiceEnabled();
    if (!svcEnabled) {
      await _showSettingsDialog(
        title: 'Turn on Location',
        message: 'Location services are disabled. Enable GPS to tag reports accurately.',
        offerLocationSettings: true,
      );
      return false;
    }

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }

    if (perm == LocationPermission.denied) {
      _setError('Location permission denied.');
      return false;
    }
    if (perm == LocationPermission.deniedForever) {
      await _showSettingsDialog(
        title: 'Location blocked',
        message:
        'You have permanently denied location permission. Enable it in Settings to use current location.',
      );
      return false;
    }

    return true;
  }

  // ---------- GPS / reverse geocode ----------
  Future<void> _useCurrentLocation() async {
    setState(() => _error = null);
    try {
      final ok = await _ensureLocationReady();
      if (!ok) return;

      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      _lat = pos.latitude;
      _lng = pos.longitude;

      try {
        final placemarks = await placemarkFromCoordinates(_lat!, _lng!);
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final addr = [
            p.street,
            p.subLocality,
            p.locality,
            p.administrativeArea,
            p.country
          ].where((s) => (s ?? '').trim().isNotEmpty).join(', ');
          _locationText.text = addr;
        } else {
          _locationText.text = '$_lat, $_lng';
        }
      } catch (_) {
        _locationText.text = '$_lat, $_lng';
      }

      setState(() {});
    } catch (e) {
      _setError('Failed to get location: $e');
    }
  }

  // ---------- Image picking ----------
  Future<void> _pickImage(ImageSource src) async {
    if (_images.length >= 4) return;

    try {
      final picker = ImagePicker();
      final img = await picker.pickImage(
        source: src,
        imageQuality: 82,
        maxWidth: 2000,
      );
      if (img != null) {
        setState(() => _images.add(img));
      }
    } on PlatformException {
      await _showSettingsDialog(
        title: 'Permission needed',
        message:
        'We need ${src == ImageSource.camera ? 'Camera' : 'Photos'} access so you can attach images to your report.',
      );
      _setError('Access to ${src == ImageSource.camera ? 'camera' : 'photos'} was denied.');
    } catch (e) {
      _setError('Failed to pick image: $e');
    }
  }

  // ---------- Cloudinary upload ----------
  Future<String> _uploadToCloudinary({
    required File file,
    required String folder,
  }) async {
    final uri = Uri.parse(CLOUDINARY_BASE);
    final req = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = CLOUDINARY_UPLOAD_PRESET
      ..fields['folder'] = folder
      ..files.add(await http.MultipartFile.fromPath(
        'file',
        file.path,
        contentType: MediaType('image', 'jpeg'),
      ));

    final res = await req.send();
    final body = await res.stream.bytesToString();
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final map = jsonDecode(body) as Map<String, dynamic>;
      final url = (map['secure_url'] ?? map['url'])?.toString() ?? '';
      if (url.isEmpty) throw 'Cloudinary response missing secure_url.';
      return url;
    } else {
      throw 'Cloudinary upload failed (${res.statusCode}): $body';
    }
  }

  // ---------- Submit ----------
  Future<void> _submit() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _setError('You must be signed in to report.');
      return;
    }
    if (!mounted) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final reports = FirebaseFirestore.instance.collection('reports');
      final docRef = reports.doc();

      final urls = <String>[];
      for (int i = 0; i < _images.length; i++) {
        final file = File(_images[i].path);
        final folder = 'dagetwatch/reports/$uid/${docRef.id}';
        final url = await _uploadToCloudinary(file: file, folder: folder);
        urls.add(url);
      }

      final now = DateTime.now();
      final payload = {
        'type': 'red_tide',
        'severity': _severity,
        'description': _description.text.trim(),
        'contact': _contact.text.trim().isEmpty ? null : _contact.text.trim(),
        'images': urls,
        'userId': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'createdAtLocal': DateFormat('yyyy-MM-dd HH:mm:ss').format(now),
        'status': 'submitted',
        'location_text': _locationText.text.trim().isEmpty ? null : _locationText.text.trim(),
        'location': (_lat != null && _lng != null) ? {'lat': _lat, 'lng': _lng} : null,
        'storage': 'cloudinary',
        'cloudinary_folder': 'dagetwatch/reports/$uid/${docRef.id}',
      };

      await docRef.set(payload);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report submitted. Thank you!')),
      );
      Navigator.pop(context);
    } catch (e) {
      _setError('Failed to submit: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final isPhone = width < 600;

    // Global clamp: smaller typography everywhere, compact inputs
    final textFactor = isPhone ? 0.92 : 0.95; // trim 5–8%
    final clamped = mq.copyWith(
      textScaler: TextScaler.linear(
        (mq.textScaler.textScaleFactor * textFactor).clamp(0.88, 0.98),
      ),
    );

    final theme = Theme.of(context).copyWith(
      visualDensity: VisualDensity.compact,
      textTheme: Theme.of(context).textTheme.apply(fontSizeFactor: textFactor),
      inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: Theme.of(context).chipTheme.copyWith(
        labelStyle: Theme.of(context).textTheme.bodySmall,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );

    final cs = theme.colorScheme;

    return MediaQuery(
      data: clamped,
      child: Theme(
        data: theme,
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 48,
            backgroundColor: const Color(0xFF3E0108),
            title: const Text(
              'Report Red Tide',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            iconTheme: const IconThemeData(color: Colors.white),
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
                child: Column(
                  children: [
                    _GlassCard(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.warning_amber_rounded, color: cs.primary, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    'New Red Tide Report',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              Text('Severity', style: theme.textTheme.labelLarge),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _sevChip('Low', Colors.green.shade700),
                                  _sevChip('Moderate', Colors.orange.shade700),
                                  _sevChip('High', Colors.red.shade700),
                                  _sevChip('Critical', Colors.red.shade900),
                                ],
                              ),

                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _description,
                                minLines: 3,
                                maxLines: 6,
                                decoration: const InputDecoration(
                                  labelText: 'What did you observe?',
                                  hintText: 'Color of water, fish mortality, smell, extent, etc.',
                                  alignLabelWithHint: true,
                                ),
                                validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Description is required' : null,
                              ),
                              const SizedBox(height: 10),

                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _locationText,
                                      decoration: const InputDecoration(
                                        labelText: 'Location (optional)',
                                        hintText: 'Barangay / Sitio / Landmark',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.filledTonal(
                                    onPressed: _useCurrentLocation,
                                    icon: const Icon(Icons.my_location, size: 18),
                                    tooltip: 'Use current location',
                                  ),
                                ],
                              ),
                              if (_lat != null && _lng != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'GPS: ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                                  ),
                                ),

                              const SizedBox(height: 10),

                              TextFormField(
                                controller: _contact,
                                decoration: const InputDecoration(
                                  labelText: 'Contact info (optional)',
                                  hintText: 'Mobile no. or email for follow-up',
                                ),
                              ),

                              const SizedBox(height: 12),

                              Text('Photos (optional)', style: theme.textTheme.labelLarge),
                              const SizedBox(height: 6),
                              _ImageGrid(
                                files: _images,
                                onAddCamera: () => _pickImage(ImageSource.camera),
                                onAddGallery: () => _pickImage(ImageSource.gallery),
                                onRemove: (i) => setState(() => _images.removeAt(i)),
                              ),

                              if (_error != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: cs.error.withOpacity(.08),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: cs.error.withOpacity(.40)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.error_outline, color: cs.error, size: 18),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _error!,
                                          style: TextStyle(color: cs.error, fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    SizedBox(
                      width: double.infinity,
                      height: 44, // was 48
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                            : const Icon(Icons.send_rounded, size: 18),
                        label: const Text('Submit report'),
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

  Widget _sevChip(String label, Color color) {
    final selected = _severity == label;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => setState(() => _severity = label),
      labelStyle: TextStyle(
        color: selected ? Colors.white : color,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: color,
      backgroundColor: color.withOpacity(.10),
      side: BorderSide(color: color.withOpacity(.35)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

// ===== Small widgets =====
class _ImageGrid extends StatelessWidget {
  const _ImageGrid({
    required this.files,
    required this.onAddCamera,
    required this.onAddGallery,
    required this.onRemove,
  });

  final List<XFile> files;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;
  final void Function(int index) onRemove;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Responsive tile size: aim for 3–4 per row on phones
      final w = c.maxWidth;
      final targetPerRow = w < 360 ? 3 : 4;
      final spacing = 10.0;
      final tile = ((w - (spacing * (targetPerRow - 1))) / targetPerRow)
          .clamp(72.0, 96.0); // min..max

      final tiles = <Widget>[];

      for (int i = 0; i < files.length; i++) {
        tiles.add(Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(files[i].path),
                width: tile,
                height: tile,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: InkWell(
                onTap: () => onRemove(i),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(.55),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(4),
                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                ),
              ),
            )
          ],
        ));
      }

      if (files.length < 4) {
        tiles.add(_AddTile(icon: Icons.photo_camera, label: 'Camera', onTap: onAddCamera, size: tile));
        tiles.add(_AddTile(icon: Icons.photo_library, label: 'Gallery', onTap: onAddGallery, size: tile));
      }

      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: tiles,
      );
    });
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.label, required this.onTap, required this.size});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.black.withOpacity(.04),
          border: Border.all(color: Colors.black.withOpacity(.12)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20),
            const SizedBox(height: 4),
            const Text('Add', style: TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

/// Glass card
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
