import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/book_data.dart';
import '../../core/services/captured_media.dart';
import '../../core/services/file_download.dart';
import '../../core/services/media_picker.dart';
import '../../core/services/share_file.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Ukuran logis kartu; dicetak 3x menjadi 1080×1920 (rasio story 9:16).
const _cardWidth = 360.0;
const _cardHeight = 640.0;
const _cardPixelRatio = 3.0;

/// Alamat publik yang ikut tercetak di kaki kartu.
const _shareUrl = 'alkitabdigital.my.id';

/// Tautan lengkap ayat di caption, kitab memakai slug yang terbaca manusia:
/// `https://alkitabdigital.my.id/<terjemahan>/<kitab>/<pasal>/<ayat>`
/// (mis. `.../tb/yoh/3/16`). Rentang memakai `ayat-akhir` (`.../tb/kej/1/1-3`).
String verseShareLink({
  required String translationId,
  required int bookId,
  required int chapter,
  required int verse,
  int? endVerse,
}) {
  final book = bookSlugOf(bookId) ?? '$bookId';
  final span =
      endVerse != null && endVerse > verse ? '$verse-$endVerse' : '$verse';
  return 'https://alkitabdigital.my.id/$translationId/$book/$chapter/$span';
}

class ShareBackground {
  const ShareBackground(this.label, this.colors, this.onColor);

  final String label;
  final List<Color> colors;
  final Color onColor;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
  );
}

const shareBackgrounds = [
  ShareBackground('Malam', [
    Color(0xFF1B4A7A),
    Color(0xFF061B3A),
  ], Colors.white),
  ShareBackground('Senja', [
    Color(0xFFFF8A65),
    Color(0xFFAD1457),
  ], Colors.white),
  ShareBackground('Hutan', [
    Color(0xFF2E7D32),
    Color(0xFF0F3D20),
  ], Colors.white),
  ShareBackground('Samudra', [
    Color(0xFF26A69A),
    Color(0xFF004D40),
  ], Colors.white),
  ShareBackground('Ungu', [Color(0xFF7E57C2), Color(0xFF311B92)], Colors.white),
  ShareBackground('Arang', [
    Color(0xFF37474F),
    Color(0xFF101418),
  ], Colors.white),
  ShareBackground('Pasir', [
    Color(0xFFF7DFB4),
    Color(0xFFD89B6C),
  ], Color(0xFF3E2723)),
];

/// Sheet Bagikan Ayat: pratinjau kartu story 9:16, pilihan latar, lalu
/// bagikan ke WhatsApp (termasuk Status)/media sosial lewat lembar sistem.
Future<void> showShareSheet(
  BuildContext context, {
  required String reference,
  required String verseText,
  required String translationId,
  required int bookId,
  required int chapter,
  required int verse,
  int? endVerse,
  String translation = 'TB',
}) {
  final shareLink = verseShareLink(
    translationId: translationId,
    bookId: bookId,
    chapter: chapter,
    verse: verse,
    endVerse: endVerse,
  );
  var background = 0;
  Uint8List? customBackground;
  var busy = false;
  final cardKey = GlobalKey();
  final text = verseText.trim();

  Future<Uint8List?> captureCard() async {
    final boundary = cardKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    final image = await boundary.toImage(pixelRatio: _cardPixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  return showAppSheet<void>(
    context,
    title: 'Bagikan',
    child: StatefulBuilder(
      builder: (context, setState) {
        final bg = shareBackgrounds[background];
        final caption =
            '"$text"\n— $reference ($translation)\n\n'
            'Dibagikan dari aplikasi Alkitab\n$shareLink';
        final messenger = ScaffoldMessenger.of(context);

        Future<void> finish(
          Future<void> Function(Uint8List bytes) action, {
          required String success,
        }) async {
          setState(() => busy = true);
          final bytes = await captureCard();
          if (bytes == null) {
            if (!context.mounted) return;
            setState(() => busy = false);
            messenger.showSnackBar(
              const SnackBar(content: Text('Gambar ayat gagal dibuat.')),
            );
            return;
          }
          var message = success;
          try {
            await action(bytes);
          } catch (e) {
            message = 'Gagal menyiapkan gambar: $e';
          }
          if (!context.mounted) return;
          setState(() => busy = false);
          Navigator.of(context).pop();
          messenger.showSnackBar(SnackBar(content: Text(message)));
        }

        Future<void> sharePng() async {
          setState(() => busy = true);
          final bytes = await captureCard();
          if (bytes == null) {
            if (!context.mounted) return;
            setState(() => busy = false);
            messenger.showSnackBar(
              const SnackBar(content: Text('Gambar ayat gagal dibuat.')),
            );
            return;
          }
          final shared = await shareBytesFile(
            'alkitab-ayat.png',
            bytes,
            mime: 'image/png',
            text: caption,
          );
          var message = 'Gambar ayat siap dibagikan';
          if (!shared) {
            // Browser/perangkat tanpa berbagi file: unduh saja gambarnya.
            try {
              await saveBytesFile('alkitab-ayat.png', bytes, mime: 'image/png');
              message = 'Berbagi tidak didukung; gambar diunduh';
            } catch (e) {
              message = 'Gagal menyimpan gambar: $e';
            }
          }
          if (!context.mounted) return;
          setState(() => busy = false);
          Navigator.of(context).pop();
          messenger.showSnackBar(SnackBar(content: Text(message)));
        }

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox(
                  height: 300,
                  child: AspectRatio(
                    aspectRatio: _cardWidth / _cardHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTokens.radius16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppTokens.radius16),
                        child: FittedBox(
                          fit: BoxFit.fill,
                          child: RepaintBoundary(
                            key: cardKey,
                            child: Container(
                              width: _cardWidth,
                              height: _cardHeight,
                              color: Colors.black,
                              child: _VerseCard(
                                verseText: text,
                                reference: reference,
                                translation: translation,
                                background: bg,
                                photo: customBackground,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              Center(
                child: Text(
                  'Story 9:16 · 1080 × 1920 px · $_shareUrl',
                  style: AppText.meta10.copyWith(
                    color: AppTokens.textFaint,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                'Latar kartu',
                style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
              ),
              const SizedBox(height: AppTokens.space8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < shareBackgrounds.length; i++) ...[
                      _Backdrop(
                        key: Key('share-bg-$i'),
                        colors: shareBackgrounds[i].colors,
                        label: shareBackgrounds[i].label,
                        selected: customBackground == null && i == background,
                        onTap: () => setState(() {
                          customBackground = null;
                          background = i;
                        }),
                      ),
                      const SizedBox(width: AppTokens.space8),
                    ],
                    _GalleryTile(
                      selected: customBackground != null,
                      onTap: () async {
                        final picked = await pickMediaFile(
                          kind: MediaKind.photo,
                        );
                        if (picked == null) return;
                        if (!context.mounted) return;
                        // Pastikan foto sudah ter-decode sebelum kartu
                        // diambil, supaya hasil PNG tidak kosong.
                        await precacheImage(MemoryImage(picked.bytes), context);
                        if (!context.mounted) return;
                        setState(() => customBackground = picked.bytes);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              AppButton(
                label: busy ? 'Menyiapkan gambar…' : 'Bagikan Ayat',
                icon: Icons.ios_share,
                busy: busy,
                onPressed: busy ? null : sharePng,
              ),
              const SizedBox(height: AppTokens.space8),
              Text(
                'Lembar berbagi terbuka: pilih WhatsApp lalu Status, Instagram, '
                'Facebook, Telegram, atau simpan ke Galeri.',
                style: AppText.meta10.copyWith(
                  height: 1.45,
                  color: AppTokens.textFaint,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              SheetAction(
                icon: Icons.download_outlined,
                label: 'Simpan gambar',
                onTap: busy
                    ? null
                    : () => finish(
                        (bytes) => saveBytesFile(
                          'alkitab-ayat.png',
                          bytes,
                          mime: 'image/png',
                        ),
                        success: 'Gambar ayat disimpan',
                      ),
              ),
              const SizedBox(height: AppTokens.space8),
              SheetAction(
                icon: Icons.copy_outlined,
                label: 'Salin teks ayat',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: caption));
                  if (!context.mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Teks ayat disalin')),
                  );
                },
              ),
              const SizedBox(height: AppTokens.space16),
            ],
          ),
        );
      },
    ),
  );
}

/// Kartu kutipan yang dicetak menjadi gambar: wordmark di kaki kartu,
/// tanda kutip besar, teks ayat di tengah, dan pil referensi.
class _VerseCard extends StatelessWidget {
  const _VerseCard({
    required this.verseText,
    required this.reference,
    required this.translation,
    required this.background,
    required this.photo,
  });

  final String verseText;
  final String reference;
  final String translation;
  final ShareBackground background;
  final Uint8List? photo;

  double get _fontSize {
    // Rentang beberapa ayat membuat teks jauh lebih panjang: turunkan ukuran
    // huruf bertahap supaya seluruh kutipan tetap muat di kartu.
    final length = verseText.length;
    if (length <= 90) return 30;
    if (length <= 140) return 26;
    if (length <= 200) return 23;
    if (length <= 280) return 20;
    if (length <= 400) return 18;
    if (length <= 560) return 16;
    return 15;
  }

  @override
  Widget build(BuildContext context) {
    final ink = background.onColor;
    final fontSize = _fontSize;
    final maxLines = math.max(6, (400 / (fontSize * 1.4)).floor());
    return Stack(
      fit: StackFit.expand,
      children: [
        if (photo == null)
          DecoratedBox(decoration: BoxDecoration(gradient: background.gradient))
        else ...[
          Image.memory(
            photo!,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.45),
                  Colors.black.withValues(alpha: 0.32),
                  Colors.black.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 36, 32, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '“',
                        style: TextStyle(
                          fontFamily: AppTokens.fontFamily,
                          fontSize: 64,
                          height: 0.8,
                          fontWeight: FontWeight.w700,
                          color: ink.withValues(alpha: 0.38),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        verseText,
                        textAlign: TextAlign.center,
                        maxLines: maxLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTokens.verseFontFamily,
                          fontSize: fontSize,
                          height: 1.4,
                          letterSpacing: 0.1,
                          fontWeight: FontWeight.w500,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: ink.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: ink.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Text(
                          '$reference  ·  $translation',
                          style: TextStyle(
                            fontFamily: AppTokens.fontFamily,
                            fontSize: 12,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(height: 1, color: ink.withValues(alpha: 0.18)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 13,
                    color: ink.withValues(alpha: 0.9),
                  ),
                  const SizedBox(width: 6),
                  // Alamat situs jadi atribusi supaya penerima gambar tahu
                  // di mana bisa membaca ayatnya.
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _shareUrl,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: AppTokens.fontFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: ink.withValues(alpha: 0.92),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ALKITAB · $translation',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTokens.fontFamily,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: ink.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({
    required this.colors,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final List<Color> colors;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(AppTokens.radius10),
              border: Border.all(
                color: selected
                    ? AppTokens.accent
                    : AppTokens.borderOf(context),
                width: selected ? 2 : 1,
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          Text(
            label,
            style: AppText.meta10.copyWith(
              fontSize: AppTokens.fs9,
              color: selected ? AppTokens.primary : AppTokens.textFaint,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.onTap, this.selected = false});

  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTokens.bgOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radius10),
              border: Border.all(
                color: selected
                    ? AppTokens.accent
                    : AppTokens.borderOf(context),
                width: selected ? 2 : 1,
              ),
            ),
            child: const Icon(
              Icons.photo_library_outlined,
              size: 18,
              color: AppTokens.textSoft,
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          Text(
            'Galeri',
            style: AppText.meta10.copyWith(fontSize: AppTokens.fs9),
          ),
        ],
      ),
    );
  }
}
