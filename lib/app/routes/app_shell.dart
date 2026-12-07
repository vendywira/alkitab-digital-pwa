import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/bottom_nav.dart';

const tabRoutes = ['/baca', '/cari', '/koleksi', '/setelan'];

/// Area tepi layar untuk geser antar tab. Tengah layar dibiarkan bebas agar
/// gestur konten (mis. geser pasal di Baca) tetap jalan.
const double tabSwipeEdge = 32;

/// Kerangka 4 tab: konten + bottom nav 80px.
class AppShell extends StatefulWidget {
  const AppShell({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  static int indexOf(String location) {
    final i = tabRoutes.indexWhere((r) => location.startsWith(r));
    return i < 0 ? 0 : i;
  }

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Offset? _down;

  void _onDown(PointerDownEvent event) => _down = event.position;

  void _onUp(PointerUpEvent event) {
    final start = _down;
    _down = null;
    if (start == null || !mounted) return;
    final dx = event.position.dx - start.dx;
    final dy = event.position.dy - start.dy;
    if (dx.abs() < 60 || dx.abs() < dy.abs() * 2) return;
    final width = MediaQuery.sizeOf(context).width;
    if (start.dx > tabSwipeEdge && start.dx < width - tabSwipeEdge) return;
    _goRelative(dx < 0 ? 1 : -1);
  }

  /// Pindah `delta` tab dari tab aktif: `+1` ke kanan, `-1` ke kiri.
  void _goRelative(int delta) {
    final next = AppShell.indexOf(widget.location) + delta;
    if (next < 0 || next >= tabRoutes.length) return;
    context.go(tabRoutes[next]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onDown,
        onPointerUp: _onUp,
        onPointerCancel: (_) => _down = null,
        child: widget.child,
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: AppShell.indexOf(widget.location),
        onTap: (i) => context.go(tabRoutes[i]),
        // Geser di tab bar: tarik ke kiri = tab kanan, tarik ke kanan = tab
        // kiri, searah dengan geser dari tepi layar.
        onSwipe: _goRelative,
      ),
    );
  }
}
