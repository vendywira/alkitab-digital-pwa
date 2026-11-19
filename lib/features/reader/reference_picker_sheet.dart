import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/parser/reference_parser.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Pilih Ayat: mode Jelajahi (kitab/pasal/ayat) atau Ketik (`yoh 3:16-18`).
Future<void> showReferencePicker(BuildContext context) {
  final scope = AppScope.of(context);
  return showAppSheet<void>(
    context,
    isScrollControlled: true,
    child: SizedBox(
      height: MediaQuery.of(context).size.height * 0.62,
      child: _ReferencePicker(scope: scope, onOpen: (ref) async {
        await scope.bible.openReference(ref);
        if (context.mounted) {
          Navigator.of(context).pop();
          context.go('/baca');
        }
      }),
    ),
  );
}

class _ReferencePicker extends StatefulWidget {
  const _ReferencePicker({required this.scope, required this.onOpen});

  final dynamic scope;
  final Future<void> Function(VerseRef ref) onOpen;

  @override
  State<_ReferencePicker> createState() => _ReferencePickerState();
}

class _ReferencePickerState extends State<_ReferencePicker> {
  int mode = 0;
  final controller = TextEditingController();
  int? bookId;
  int chapter = 1;
  VerseRef? typed;
  bool resolving = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _onType(String value) {
    setState(() => typed = parseReference(value));
  }

  @override
  Widget build(BuildContext context) {
    final bible = widget.scope.bible;
    final books = bible.books;
    bookId ??= bible.bookId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Pilih Ayat', style: AppText.sheetTitle)),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Jelajahi')),
                ButtonSegment(value: 1, label: Text('Ketik')),
              ],
              selected: {mode},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => mode = v.first),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space12),
        Expanded(child: mode == 0 ? _browse(books) : _type()),
      ],
    );
  }

  Widget _browse(List<dynamic> books) {
    final book = books.where((b) => b.id == bookId).firstOrNull;
    final chapterCount = book?.chapterCount ?? 1;
    return Column(
      children: [
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: books.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppTokens.space6),
            itemBuilder: (context, i) {
              final b = books[i];
              final selected = b.id == bookId;
              return InkWell(
                onTap: () => setState(() {
                  bookId = b.id;
                  chapter = 1;
                }),
                child: Container(
                  width: 84,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: selected ? AppTokens.primary : AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  ),
                  child: Center(
                    child: Text(
                      b.name,
                      textAlign: TextAlign.center,
                      style: AppText.meta.copyWith(
                        color: selected ? Colors.white : AppTokens.primary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppTokens.space12),
        Text('Pasal', style: AppText.meta),
        const SizedBox(height: AppTokens.space6),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: chapterCount,
            separatorBuilder: (_, __) => const SizedBox(width: AppTokens.space6),
            itemBuilder: (context, i) => _pill(
              '${i + 1}',
              chapter == i + 1,
              () => setState(() => chapter = i + 1),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space12),
        Text('Ayat', style: AppText.meta),
        const SizedBox(height: AppTokens.space6),
        Expanded(
          child: GridView.count(
            crossAxisCount: 8,
            mainAxisSpacing: AppTokens.space6,
            crossAxisSpacing: AppTokens.space6,
            children: [
              for (var v = 1; v <= 31; v++)
                _pill('$v', false, () {
                  final name = books
                      .where((b) => b.id == bookId)
                      .map((b) => b.name)
                      .firstOrNull;
                  widget.onOpen(VerseRef(
                    bookQuery: resolveKeyFor(name),
                    chapter: chapter,
                    startVerse: v,
                    endVerse: v,
                  ));
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _type() {
    final label = typed == null || resolving
        ? '—'
        : formatReference(
            resolveBookName(typed!.bookQuery) ?? '',
            typed!.chapter,
            typed!.startVerse,
            typed!.endVerse,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('pick-input'),
          controller: controller,
          autofocus: true,
          onChanged: _onType,
          decoration: InputDecoration(
            hintText: 'yoh 3:16-18',
            prefixIcon: const Icon(Icons.keyboard, size: 20),
            filled: true,
            fillColor: AppTokens.primarySoft,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space12),
        Text(label, style: AppText.pericope),
        const SizedBox(height: AppTokens.space6),
        if (typed != null)
          Text(
            typed!.wholeChapter ? 'Seluruh pasal' : '${typed!.endVerse - typed!.startVerse + 1} ayat',
            style: AppText.meta,
          ),
        const Spacer(),
        FilledButton(
          onPressed: typed == null
              ? null
              : () async {
                  setState(() => resolving = true);
                  await widget.onOpen(typed!);
                  if (mounted) setState(() => resolving = false);
                },
          style: FilledButton.styleFrom(
            backgroundColor: AppTokens.primary,
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text('Buka $label'),
        ),
      ],
    );
  }

  Widget _pill(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppTokens.primary : Colors.transparent,
          border: Border.all(color: AppTokens.border),
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        ),
        child: Text(
          label,
          style: AppText.meta.copyWith(
            color: selected ? Colors.white : AppTokens.text,
          ),
        ),
      ),
    );
  }
}

/// `Yohanes` → alias kunci (`yoh`).
String resolveKeyFor(String? name) {
  const map = {
    'Kejadian': 'kej',
    'Keluaran': 'kel',
    'Mazmur': 'mzm',
    'Yohanes': 'yoh',
    'Rut': 'rut',
    'Matius': 'mat',
    'Roma': 'rom',
    'Wahyu': 'why',
  };
  return map[name] ?? (name ?? '').toLowerCase();
}
