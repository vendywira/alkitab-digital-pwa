import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../app/theme/tokens.dart';
import '../../core/services/captured_media.dart';
import '../../core/services/file_download.dart';
import '../../core/services/media_picker.dart';
import '../../shared/widgets/sheet.dart';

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
  ShareBackground('Latar Navy', [
    Color(0xFF1976D2),
    Color(0xFF0D47A1),
  ], Colors.white),
  ShareBackground('Senja', [
    Color(0xFFFF7043),
    Color(0xFFAD1457),
  ], Colors.white),
  ShareBackground('Alam', [Color(0xFF43A047), Color(0xFF1B5E20)], Colors.white),
  ShareBackground('Gelap', [
    Color(0xFF37474F),
    Color(0xFF121212),
  ], Colors.white),
];

/// Sheet Bagikan: kartu gradien 220 px, 5 pilihan latar, 3 kanal.
Future<void> showShareSheet(
  BuildContext context, {
  required String reference,
  required String verseText,
  String translation = 'TB',
}) {
  var background = 0;
  Uint8List? customBackground;
  final cardKey = GlobalKey();

  Future<Uint8List?> captureCard() async {
    final boundary = cardKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> shareCard(
    BuildContext context, {
    String fileSuffix = 'ayat',
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final bytes = await captureCard();
    if (bytes == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Gambar ayat gagal dibuat.')),
      );
      return;
    }
    try {
      await saveBytesFile('alkitab-$fileSuffix.png', bytes, mime: 'image/png');
      messenger.showSnackBar(
        SnackBar(content: Text('Gambar ayat siap (${bytes.length} byte)')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal menyimpan gambar: $e')),
      );
    }
  }

  return showAppSheet<void>(
    context,
    title: 'Bagikan Ayat',
    child: StatefulBuilder(
      builder: (context, setState) {
        final bg = shareBackgrounds[background];
        final payload = '"$verseText" — $reference ($translation)';
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: RepaintBoundary(
                  key: cardKey,
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(AppTokens.space20),
                    decoration: BoxDecoration(
                      gradient: customBackground == null ? bg.gradient : null,
                      color: customBackground == null ? null : Colors.black,
                      borderRadius: BorderRadius.circular(AppTokens.radius16),
                    ),
                    child: Stack(
                      children: [
                        if (customBackground != null)
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppTokens.radius10,
                              ),
                              child: Image.memory(
                                customBackground!,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        if (customBackground != null)
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radius10,
                                ),
                                color: Colors.black.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              verseText,
                              maxLines: 8,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body14.copyWith(
                                height: 1.45,
                                color: bg.onColor,
                              ),
                            ),
                            const SizedBox(height: AppTokens.space12),
                            Text(
                              '$reference · Alkitab',
                              style: AppText.meta10.copyWith(
                                fontSize: AppTokens.fs10,
                                color: const Color(0xFFC5CAE9),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                'Latar kartu',
                style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
              ),
              const SizedBox(height: AppTokens.space8),
              Row(
                children: [
                  for (var i = 0; i < shareBackgrounds.length; i++) ...[
                    _Backdrop(
                      colors: shareBackgrounds[i].colors,
                      selected: i == background,
                      onTap: () => setState(() => background = i),
                    ),
                    const SizedBox(width: AppTokens.space8),
                  ],
                  _GalleryTile(
                    selected: customBackground != null,
                    onTap: () async {
                      final picked = await pickMediaFile(kind: MediaKind.photo);
                      if (picked == null) return;
                      setState(() {
                        customBackground = picked.bytes;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              SheetAction(
                icon: Icons.image_outlined,
                label: 'Simpan gambar kartu',
                onTap: () => shareCard(context),
              ),
              const SizedBox(height: AppTokens.space8),
              SheetAction(
                icon: Icons.auto_awesome_outlined,
                label: 'Bagikan sebagai gambar',
                onTap: () => shareCard(context, fileSuffix: 'ayat-bagikan'),
              ),
              const SizedBox(height: AppTokens.space8),
              SheetAction(
                icon: Icons.copy_outlined,
                label: 'Salin Teks',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: payload));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Teks disalin')),
                    );
                  }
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

class _Backdrop extends StatelessWidget {
  const _Backdrop({
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final List<Color> colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
            color: selected ? AppTokens.accent : AppTokens.borderOf(context),
            width: selected ? 2 : 1,
          ),
        ),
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
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AppTokens.bgOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radius10),
          border: Border.all(
            color: selected ? AppTokens.accent : AppTokens.borderOf(context),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              size: 16,
              color: AppTokens.textSoft,
            ),
            const SizedBox(height: AppTokens.space2),
            Text(
              'Galeri',
              style: AppText.meta10.copyWith(fontSize: AppTokens.fs9),
            ),
          ],
        ),
      ),
    );
  }
}
