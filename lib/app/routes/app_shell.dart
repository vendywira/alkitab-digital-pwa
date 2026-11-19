import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/bottom_nav.dart';

const tabRoutes = ['/baca', '/cari', '/koleksi', '/setelan'];

/// Kerangka 4 tab: konten + bottom nav 80px.
class AppShell extends StatelessWidget {
  const AppShell({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  static int indexOf(String location) {
    final i = tabRoutes.indexWhere((r) => location.startsWith(r));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      bottomNavigationBar: AppBottomNav(
        currentIndex: indexOf(location),
        onTap: (i) => context.go(tabRoutes[i]),
      ),
    );
  }
}
