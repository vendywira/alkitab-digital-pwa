import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

const shareBackgrounds = [
  (label: 'Latar Navy', color: Color(0xFF1A237E), onColor: Colors.white),
  (label: 'Senja', color: Color(0xFFFF7043), onColor: Colors.white),
  (label: 'Alam', color: Color(0xFF2E7D32), onColor: Colors.white),
  (label: 'Gelap', color: Color(0xFF121212), onColor: Colors.white),
];

/// Sheet Bagikan: kartu pratinjau + pilihan latar + kanal.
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
        return SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppTokens.space24),
              decoration: BoxDecoration(
                color: bg.color,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    verseText,
                    style: AppText.verse.copyWith(
                      color: bg.onColor,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space12),
                  Text(
                    '$reference · $translation',
                    style: AppText.meta.copyWith(
                      color: bg.onColor.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            Row(
              children: [
                for (var i = 0; i < shareBackgrounds.length; i++) ...[
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => background = i),
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                          border: Border.all(
                            color: i == background
                                ? AppTokens.primary
                                : AppTokens.border,
                            width: i == background ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: shareBackgrounds[i].color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(height: AppTokens.space4),
                            Text(
                              shareBackgrounds[i].label.replaceFirst('Latar ', ''),
                              style: AppText.meta.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (i < shareBackgrounds.length - 1)
                    const SizedBox(width: AppTokens.space8),
                ],
              ],
            ),
            const SizedBox(height: AppTokens.space8),
            SheetAction(
              icon: Icons.chat,
              label: 'WhatsApp',
              onTap: () => SharePlus.instance.share(
                ShareParams(text: '"$verseText" — $reference ($translation)'),
              ),
            ),
            SheetAction(
              icon: Icons.auto_awesome,
              label: 'Instagram Story',
              onTap: () => SharePlus.instance.share(
                ShareParams(text: '"$verseText" — $reference ($translation)'),
              ),
            ),
            SheetAction(
              icon: Icons.copy,
              label: 'Salin Teks',
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(text: '"$verseText" — $reference ($translation)'),
                );
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Teks disalin')),
                  );
                }
              },
            ),
          ],
          ),
        );
      },
    ),
  );
}
