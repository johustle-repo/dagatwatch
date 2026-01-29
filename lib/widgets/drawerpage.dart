// lib/widgets/drawer.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// App-wide navigation drawer
class AppDrawer extends StatelessWidget {
  /// Optionally pass the current route to highlight the active item.
  final String? currentRoute;

  /// Optionally pass the user's role (e.g., 'admin', 'moderator', 'reporter')
  final String? role;

  const AppDrawer({super.key, this.currentRoute, this.role});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: Drawer(
        child: Column(
          children: [
            // Header with account info
            _AccountHeader(role: role),
        
            const Divider(height: 1),
        
            // NAV
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _NavTile(
                    icon: Icons.dashboard_outlined,
                    label: 'Dashboard',
                    isActive: currentRoute == '/home',
                    onTap: () => _go(context, '/home'),
                  ),
                  _NavTile(
                    icon: Icons.show_chart,
                    label: 'History (24–72h)',
                    isActive: currentRoute == '/history',
                    onTap: () => _go(context, '/history'),
                  ),
                  _NavTile(
                    icon: Icons.add_a_photo,
                    label: 'Report Red Tide',
                    isActive: currentRoute == '/report/new',
                    onTap: () => _go(context, '/report/new'),
                  ),
                  _NavTile(
                    icon: Icons.notifications_active_outlined,
                    label: 'Alerts',
                    isActive: currentRoute == '/alerts',
                    onTap: () => _go(context, '/alerts'),
                  ),
                  _NavTile(
                    icon: Icons.water,
                    label: 'Water Testing',
                    isActive: currentRoute == '/testing',
                    onTap: () => _go(context, '/testing'),
                  ),
                  // _NavTile(
                  //   icon: Icons.water,
                  //   label: 'Test Control',
                  //   isActive: currentRoute == '/control',
                  //   onTap: () => _go(context, '/control'),
                  // ),
                  _NavTile(
                    icon: Icons.location_on,
                    label: 'Device Location',
                    isActive: currentRoute == '/location',
                    onTap: () => _go(context, '/location'),
                  ),
                  _NavTile(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    isActive: currentRoute == '/settings',
                    onTap: () => _go(context, '/settings'),
                  ),
                ],
              ),
            ),
        
            // Footer actions
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Help & about'),
              onTap: () => _go(context, '/about'),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              textColor: cs.error,
              iconColor: cs.error,
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _go(BuildContext context, String route) {
    Navigator.pop(context); // close drawer first
    if (ModalRoute.of(context)?.settings.name == route) return;
    Navigator.pushReplacementNamed(context, route);
  }
}

/// Header with user avatar/name/email + optional role chip
class _AccountHeader extends StatelessWidget {
  final String? role;
  const _AccountHeader({this.role});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, snap) {
        final user = snap.data ?? FirebaseAuth.instance.currentUser;
        final display = (user?.displayName?.trim().isNotEmpty ?? false)
            ? user!.displayName!
            : (user?.email ?? 'User');
        final email = user?.email ?? '';

        return UserAccountsDrawerHeader(
          decoration: BoxDecoration(
            color: cs.primary,
            gradient: LinearGradient(
              colors: [Color(0xFF3E0108), Color(0xFF730217)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          margin: EdgeInsets.zero,
          currentAccountPicture: CircleAvatar(
            backgroundColor: cs.onPrimary.withOpacity(.12),
            child: Text(
              (display.isNotEmpty ? display[0] : '?').toUpperCase(),
              style: TextStyle(
                color: cs.onPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 22,
              ),
            ),
          ),
          accountName: Row(
            children: [
              Expanded(
                child: Text(
                  display,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (role != null && role!.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: cs.onPrimary.withOpacity(.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: cs.onPrimary.withOpacity(.25)),
                  ),
                  child: Text(
                    role!.toUpperCase(),
                    style: TextStyle(
                      color: cs.onPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .6,
                    ),
                  ),
                ),
            ],
          ),
          accountEmail: Text(email, maxLines: 1, overflow: TextOverflow.ellipsis),
        );
      },
    );
  }
}

/// Reusable nav tile with active highlight
class _NavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activeColor = cs.primary;

    return ListTile(
      leading: Icon(icon, color: isActive ? activeColor : null),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          color: isActive ? activeColor : null,
        ),
      ),
      selected: isActive,
      selectedTileColor: cs.primary.withOpacity(.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: onTap,
    );
  }
}
