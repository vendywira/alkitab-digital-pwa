import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Panduan pasang PWA. iOS: Safari. Android dipakai saat browser tidak
/// menyediakan prompt instalasi otomatis.
///
/// "Screenshot" digambar sebagai mock widget supaya ikut tema dan tidak
/// menambah aset; ganti dengan gambar asli bila sudah tersedia.
Future<void> showInstallGuide(BuildContext context, {required bool ios}) {
  return showAppSheet<void>(
    context,
    title: ios ? 'Pasang di iPhone/iPad' : 'Pasang di Android',
    subtitle: ios
        ? 'Lewat Safari, 4 langkah singkat.'
        : 'Lewat Chrome, 4 langkah singkat.',
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final step in ios ? _iosSteps : _androidSteps) ...[
            _StepCard(step: step),
            const SizedBox(height: AppTokens.space12),
          ],
          const SizedBox(height: AppTokens.space4),
          SizedBox(
            height: 46,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Mengerti'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _GuideStep {
  const _GuideStep(this.text, this.art);

  final String text;
  final Widget art;
}

final _iosSteps = [
  _GuideStep(
    'Buka halaman ini di Safari, lalu ketuk ikon Bagikan di toolbar.',
    _SafariBar(),
  ),
  _GuideStep(
    'Gulir menu dan pilih “Tambahkan ke Layar Utama”.',
    _SheetMock(
      items: const ['Salin', 'Tambahkan ke Layar Utama', 'Cetak'],
      highlight: 1,
    ),
  ),
  _GuideStep('Ketuk “Tambah” di kanan atas.', _DialogMock()),
  _GuideStep(
    'Ikon Alkitab muncul di layar utama. Buka dari sana.',
    _HomeMock(),
  ),
];

final _androidSteps = [
  _GuideStep('Buka halaman ini di Chrome.', _ChromeBar()),
  _GuideStep('Ketuk menu ⋮ di kanan atas.', _MenuMock()),
  _GuideStep(
    'Pilih “Instal aplikasi” atau “Tambahkan ke layar utama”.',
    _SheetMock(
      items: const ['Instal aplikasi', 'Bagikan', 'Setelan'],
      highlight: 0,
    ),
  ),
  _GuideStep(
    'Ikon Alkitab muncul di layar utama. Buka dari sana.',
    _HomeMock(),
  ),
];

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step});

  final _GuideStep step;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        step.art,
        const SizedBox(height: AppTokens.space8),
        Text(
          step.text,
          style: AppText.body13.copyWith(
            fontSize: AppTokens.fs13,
            height: 1.4,
            color: AppTokens.textOf(context),
          ),
        ),
      ],
    );
  }
}

/// Bar bawah Safari; ikon Bagikan disorot.
class _SafariBar extends StatelessWidget {
  const _SafariBar();

  @override
  Widget build(BuildContext context) {
    return _MockFrame(
      height: 56,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          const Icon(
            Icons.arrow_back_ios_new,
            size: 16,
            color: AppTokens.textSoft,
          ),
          const Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: AppTokens.textFaint,
          ),
          _Highlighted(
            child: Icon(Icons.ios_share, size: 20, color: AppTokens.primary),
          ),
          const Icon(Icons.book_outlined, size: 20, color: AppTokens.textSoft),
          const Icon(Icons.grid_view, size: 18, color: AppTokens.textSoft),
        ],
      ),
    );
  }
}

/// Toolbar Chrome; menu ⋮ disorot.
class _ChromeBar extends StatelessWidget {
  const _ChromeBar();

  @override
  Widget build(BuildContext context) {
    return _MockFrame(
      height: 48,
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'alkitab.app',
              style: TextStyle(fontSize: 12, color: AppTokens.textSoft),
            ),
          ),
          _Highlighted(
            child: Icon(Icons.more_vert, size: 20, color: AppTokens.primary),
          ),
        ],
      ),
    );
  }
}

class _MenuMock extends StatelessWidget {
  const _MenuMock();

  @override
  Widget build(BuildContext context) {
    return _MockFrame(
      height: 72,
      child: Align(
        alignment: Alignment.centerRight,
        child: _Highlighted(
          child: Icon(Icons.more_vert, size: 22, color: AppTokens.primary),
        ),
      ),
    );
  }
}

/// Menu daftar dengan satu baris disorot.
class _SheetMock extends StatelessWidget {
  const _SheetMock({required this.items, required this.highlight});

  final List<String> items;
  final int highlight;

  @override
  Widget build(BuildContext context) {
    return _MockFrame(
      height: 92,
      pad: const EdgeInsets.symmetric(vertical: AppTokens.space4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < items.length; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space10,
                vertical: AppTokens.space4,
              ),
              decoration: BoxDecoration(
                color: i == highlight
                    ? AppTokens.primarySoft
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppTokens.radius6),
              ),
              child: Text(
                items[i],
                style: AppText.meta11.copyWith(
                  fontSize: AppTokens.fs12,
                  color: i == highlight
                      ? AppTokens.primary
                      : AppTokens.textSoft,
                  fontWeight: i == highlight
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dialog konfirmasi "Tambah" di pojok kanan atas.
class _DialogMock extends StatelessWidget {
  const _DialogMock();

  @override
  Widget build(BuildContext context) {
    return _MockFrame(
      height: 56,
      child: Row(
        children: [
          const Text(
            'Layar Utama',
            style: TextStyle(fontSize: 12, color: AppTokens.textSoft),
          ),
          const Spacer(),
          _Highlighted(
            child: Text(
              'Tambah',
              style: AppText.meta11.copyWith(
                fontSize: AppTokens.fs12,
                fontWeight: FontWeight.bold,
                color: AppTokens.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Layar utama dengan ikon aplikasi.
class _HomeMock extends StatelessWidget {
  const _HomeMock();

  @override
  Widget build(BuildContext context) {
    return _MockFrame(
      height: 96,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E60C8), AppTokens.primary],
              ),
              borderRadius: BorderRadius.circular(AppTokens.radius10),
            ),
            child: const Icon(
              Icons.auto_stories_outlined,
              size: 22,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          const Text(
            'Alkitab',
            style: TextStyle(fontSize: 10, color: AppTokens.textSoft),
          ),
        ],
      ),
    );
  }
}

class _MockFrame extends StatelessWidget {
  const _MockFrame({
    required this.height,
    required this.child,
    this.pad = const EdgeInsets.symmetric(horizontal: AppTokens.space16),
  });

  final double height;
  final Widget child;
  final EdgeInsets pad;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: pad,
      decoration: BoxDecoration(
        color: AppTokens.isDark(context)
            ? AppTokens.darkBg
            : const Color(0xFFF1F3F6),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: child,
    );
  }
}

/// Cincin sorotan di sekitar kontrol yang harus diketuk.
class _Highlighted extends StatelessWidget {
  const _Highlighted({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.space6),
      decoration: BoxDecoration(
        color: AppTokens.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: AppTokens.primary, width: 2),
      ),
      child: child,
    );
  }
}
