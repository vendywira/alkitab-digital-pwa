import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/tokens.dart';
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
  ShareBackground(
    'Latar Navy',
    [Color(0xFF283593), Color(0xFF1A237E)],
    Colors.white,
  ),
  ShareBackground(
    'Senja',
    [Color(0xFFFF7043), Color(0xFFAD1457)],
    Colors.white,
  ),
  ShareBackground(
    'Alam',
    [Color(0xFF43A047), Color(0xFF1B5E20)],
    Colors.white,
  ),
  ShareBackground(
    'Gelap',
    [Color(0xFF37474F), Color(0xFF121212)],
    Colors.white,
  ),
];

/// Sheet Bagikan: kartu gradien 220 px, 5 pilihan latar, 3 kanal.
Future<void> showShareSheet(
  BuildContext context, {
  required String reference,
  required String verseText,
  String translation = 'TB',
}) {
  var background = 0;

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
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(AppTokens.space20),
                  decoration: BoxDecoration(
                    gradient: bg.gradient,
                    borderRadius: BorderRadius.circular(AppTokens.radius16),
                  ),
                  child: Column(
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
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Text('Latar kartu', style: AppText.meta11.copyWith(fontSize: AppTokens.fs12)),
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
                    onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Galeri latar belum tersedia di demo.'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              SheetAction(
                icon: Icons.chat_outlined,
                label: 'WhatsApp',
                onTap: () => SharePlus.instance.share(ShareParams(text: payload)),
              ),
              const SizedBox(height: AppTokens.space8),
              SheetAction(
                icon: Icons.auto_awesome_outlined,
                label: 'Instagram Story',
                onTap: () => SharePlus.instance.share(ShareParams(text: payload)),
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
              Center(
                child: GestureDetector(
                  onTap: () => SharePlus.instance.share(
                    ShareParams(text: '"$verseText" — $reference ($translation)'),
                  ),
                  child: Text(
                    'Bagikan 1 ayat saja',
                    style: AppText.buttonSm.copyWith(color: AppTokens.primary),
                  ),
                ),
              ),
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
  const _GalleryTile({required this.onTap});

  final VoidCallback onTap;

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
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.photo_library_outlined, size: 16, color: AppTokens.textSoft),
            const SizedBox(height: AppTokens.space2),
            Text('Galeri',
                style: AppText.meta10.copyWith(fontSize: AppTokens.fs9)),
          ],
        ),
      ),
    );
  }
}
