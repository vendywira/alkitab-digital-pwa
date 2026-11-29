import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../core/parser/book_aliases.dart';
import '../../core/parser/reference_parser.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Pilih referensi untuk disisipkan ke catatan tanpa membuka reader.
///
/// Mode Ketik menerima rentang (`yoh 3:16-18`). Null bila dibatalkan.
Future<({int startVerseId, int? endVerseId})?> pickReferenceForNote(
  BuildContext context,
) {
  final scope = AppScope.of(context);
  return showAppSheet<({int startVerseId, int? endVerseId})?>(
    context,
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.90,
      child: _ReferencePicker(
        scope: scope,
        actionWord: 'Sisipkan',
        onOpen: (ref) async {
          final name = resolveBookName(ref.bookQuery);
          final book = scope.bible.books
              .where((b) => b.name == name)
              .firstOrNull;
          if (book == null) return;
          final start = book.id * 1000000 + ref.chapter * 1000 + ref.startVerse;
          final end = ref.wholeChapter
              ? null
              : book.id * 1000000 + ref.chapter * 1000 + ref.endVerse;
          if (context.mounted) {
            Navigator.of(context).pop((startVerseId: start, endVerseId: end));
          }
        },
        onOpenVerse: (bookId, chapter, verse) async {
          if (context.mounted) {
            Navigator.of(context).pop((
              startVerseId: bookId * 1000000 + chapter * 1000 + verse,
              endVerseId: null,
            ));
          }
        },
      ),
    ),
  );
}

/// Sheet Pilih Ayat: mode Jelajahi (kitab/pasal/ayat) atau Ketik (`yoh 3:16-18`).
Future<void> showReferencePicker(BuildContext context) {
  final scope = AppScope.of(context);
  return showAppSheet<void>(
    context,
    child: SizedBox(
      height: MediaQuery.of(context).size.height * 0.90,
      child: _ReferencePicker(
        scope: scope,
        onOpen: (ref) async {
          await scope.bible.openReference(ref);
          if (context.mounted) {
            Navigator.of(context).pop();
            context.go('/baca');
          }
        },
        onOpenVerse: (bookId, chapter, verse) async {
          await scope.bible.openVerse(bookId, chapter, verse);
          if (context.mounted) {
            Navigator.of(context).pop();
            context.go('/baca');
          }
        },
      ),
    ),
  );
}

class _ReferencePicker extends StatefulWidget {
  const _ReferencePicker({
    required this.scope,
    required this.onOpen,
    required this.onOpenVerse,
    this.actionWord = 'Buka',
  });

  final dynamic scope;
  final Future<void> Function(VerseRef ref) onOpen;
  final Future<void> Function(int bookId, int chapter, int verse) onOpenVerse;
  final String actionWord;

  @override
  State<_ReferencePicker> createState() => _ReferencePickerState();
}

class _ReferencePickerState extends State<_ReferencePicker> {
  int mode = 0;
  int testament = 0;
  int? bookId;
  int chapter = 1;
  int verse = 1;
  VerseRef? typed;
  bool resolving = false;
  final controller = TextEditingController();
  final focus = FocusNode();
  List<VerseRow> chapterVerses = const [];

  @override
  void initState() {
    super.initState();
    bookId = widget.scope.bible.bookId;
    chapter = widget.scope.bible.chapter;
    _loadVerses();
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  /// Kitab yang namanya/aliasnya cocok, hanya saat input belum valid — supaya
  /// saran tidak menghalangi pengetikan pasal dan ayat.
  List<({String name, int order, int chapters, int chapter})>
  get _bookSuggestions {
    final text = controller.text.trim();
    if (text.isEmpty) return const [];
    if (parseReferenceOrBook(text) != null) return const [];
    return bookQueryHits(text);
  }

  void _pickBook(String name) {
    // Isi nama kitab saja; pengguna lanjut mengetik pasal/ayat.
    final next = completeBookQuery(controller.text, name);
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
      composing: TextRange.empty,
    );
    focus.requestFocus();
    setState(() => typed = parseReferenceOrBook(next));
    // Kembalinya fokus bisa membuat teks terseleksi semua; pastikan kursor
    // tetap di akhir agar ketikan berikutnya menambah, bukan menghapus.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    });
  }

  Future<void> _loadVerses() async {
    final id = bookId;
    if (id == null) return;
    final rows = await widget.scope.bible.db.chapterVerses(id, chapter);
    if (!mounted) return;
    setState(() {
      chapterVerses = rows;
      if (verse > rows.length) verse = rows.isEmpty ? 1 : rows.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (mode == 1)
              GestureDetector(
                onTap: () => setState(() => mode = 0),
                child: const Padding(
                  padding: EdgeInsets.only(right: AppTokens.space6),
                  child: Text(
                    '‹',
                    style: TextStyle(
                      fontFamily: AppTokens.fontFamily,
                      fontSize: AppTokens.fs18,
                      color: AppTokens.primary,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Text(
                mode == 0 ? 'Pilih Ayat' : 'Ketik Ayat',
                style: AppText.sheetTitle,
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: const Text(
                '×',
                style: TextStyle(
                  fontFamily: AppTokens.fontFamily,
                  fontSize: AppTokens.fs22,
                  height: 1.2,
                  color: AppTokens.textSoft,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space8),
        ModeTabs(
          labels: const ['Jelajahi', 'Ketik'],
          index: mode,
          onChanged: (i) => setState(() => mode = i),
        ),
        const SizedBox(height: AppTokens.space8),
        Expanded(child: mode == 0 ? _browse() : _type()),
      ],
    );
  }

  Widget _browse() {
    final books = widget.scope.bible.books as List<BookRow>;
    final filtered = books
        .where((b) => testament == 0 ? b.id <= 39 : b.id > 39)
        .toList();
    final book = books.where((b) => b.id == bookId).firstOrNull;
    final chapterCount = book?.chapterCount ?? 1;
    final verseCount = chapterVerses.length;
    final range = verseCount == 0 ? '1' : '1–$verseCount';

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Text(
          '${book?.name ?? 'Kejadian'} · $chapterCount pasal · '
          '$verseCount ayat di pasal $chapter',
          style: AppText.meta11,
        ),
        const SizedBox(height: AppTokens.space12),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => testament = 0),
                child: _testamentTab('Perjanjian Lama', testament == 0),
              ),
            ),
            const SizedBox(width: AppTokens.space8),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => testament = 1),
                child: _testamentTab('Perjanjian Baru', testament == 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space12),
        Text('Kitab', style: AppText.meta11.copyWith(fontSize: AppTokens.fs12)),
        const SizedBox(height: AppTokens.space8),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppTokens.space10,
          crossAxisSpacing: AppTokens.space8,
          childAspectRatio: 82 / 40,
          children: [
            for (final b in filtered)
              GestureDetector(
                onTap: () => setState(() {
                  bookId = b.id;
                  chapter = 1;
                  verse = 1;
                  _loadVerses();
                }),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: b.id == bookId
                        ? AppTokens.primary
                        : AppTokens.surfaceOf(context),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(
                      color: b.id == bookId
                          ? AppTokens.primary
                          : AppTokens.borderOf(context),
                    ),
                  ),
                  child: Text(
                    b.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta11.copyWith(
                      fontSize: AppTokens.fs12,
                      color: b.id == bookId
                          ? Colors.white
                          : AppTokens.textOf(context),
                      fontWeight: b.id == bookId
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppTokens.space12),
        Text(
          'Pasal · $chapterCount',
          style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
        ),
        const SizedBox(height: AppTokens.space8),
        _grid([
          for (var c = 1; c <= chapterCount; c++)
            _cell('$c', c == chapter, () {
              setState(() {
                chapter = c;
                verse = 1;
              });
              _loadVerses();
            }, fontSize: AppTokens.fs13),
        ]),
        const SizedBox(height: AppTokens.space12),
        Text(
          'Ayat · $range',
          style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
        ),
        const SizedBox(height: AppTokens.space8),
        _grid([
          for (var v = 1; v <= verseCount; v++)
            _cell(
              '$v',
              v == verse,
              () => setState(() => verse = v),
              fontSize: AppTokens.fs12,
            ),
        ]),
        const SizedBox(height: AppTokens.space16),
        AppButton(
          label:
              '${widget.actionWord} ${book?.name ?? 'Kejadian'} $chapter:$verse',
          onPressed: bookId == null
              ? null
              : () => widget.onOpenVerse(bookId!, chapter, verse),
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
    final count = typed == null
        ? '—'
        : typed!.wholeChapter
        ? 'Seluruh pasal'
        : '${typed!.endVerse - typed!.startVerse + 1} ayat';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: AppTokens.buttonHeight,
            padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
            decoration: BoxDecoration(
              color: AppTokens.surfaceOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: AppTokens.primary, width: 2),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: 18, color: AppTokens.primary),
                const SizedBox(width: AppTokens.space8),
                Expanded(
                  child: TextField(
                    key: const Key('pick-input'),
                    controller: controller,
                    focusNode: focus,
                    autofocus: true,
                    cursorColor: AppTokens.primary,
                    style: AppText.verse.copyWith(
                      fontSize: AppTokens.fs15,
                      color: AppTokens.textOf(context),
                    ),
                    onChanged: (v) =>
                        setState(() => typed = parseReferenceOrBook(v)),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: 'yoh 3:16-18',
                      hintStyle: AppText.verse.copyWith(
                        fontSize: AppTokens.fs15,
                        color: AppTokens.textFaint,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_bookSuggestions.isNotEmpty) ...[
            const SizedBox(height: AppTokens.space8),
            _suggestions(_bookSuggestions),
          ],
          const SizedBox(height: AppTokens.space12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: AppText.cardRef.copyWith(fontSize: AppTokens.fs13),
              ),
              Text(
                count,
                style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space8),
          Text(
            'Ketik kitab, pasal, lalu ayat atau rentang ayat.',
            style: AppText.meta11,
          ),
          const SizedBox(height: AppTokens.space12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final chip in const [
                  'Kej 1:1',
                  'Mzm 23:1-6',
                  'Yoh 3:16',
                  'Kej 1:1-5',
                ]) ...[
                  GestureDetector(
                    onTap: () {
                      controller.text = chip;
                      setState(() => typed = parseReference(chip));
                    },
                    child: Container(
                      height: AppTokens.pillHeight,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTokens.isDark(context)
                            ? AppTokens.darkSurface
                            : AppTokens.bg,
                        borderRadius: BorderRadius.circular(AppTokens.radius16),
                      ),
                      child: Text(chip, style: AppText.chip12),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space8),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space16),
          AppButton(
            label: '${widget.actionWord} $label',
            busy: resolving,
            onPressed: typed == null
                ? null
                : () async {
                    setState(() => resolving = true);
                    await widget.onOpen(typed!);
                    if (mounted) setState(() => resolving = false);
                  },
          ),
        ],
      ),
    );
  }

  Widget _suggestions(
    List<({String name, int order, int chapters, int chapter})> books,
  ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in books)
            GestureDetector(
              key: Key('pick-suggest-${b.order}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _pickBook(b.name),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.menu_book_outlined,
                      size: 15,
                      color: AppTokens.primary,
                    ),
                    const SizedBox(width: AppTokens.space8),
                    Expanded(
                      child: Text(
                        b.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body13.copyWith(
                          fontSize: AppTokens.fs13,
                          color: AppTokens.textOf(context),
                        ),
                      ),
                    ),
                    Text(
                      b.chapter == 1
                          ? '${b.chapters} pasal'
                          : 'pasal ${b.chapter}',
                      style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _testamentTab(String label, bool selected) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppTokens.primary : AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(
          color: selected ? AppTokens.primary : AppTokens.borderOf(context),
        ),
      ),
      child: Text(
        label,
        style: AppText.meta11.copyWith(
          fontSize: AppTokens.fs13,
          color: selected ? Colors.white : AppTokens.textSoft,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _grid(List<Widget> cells) {
    return Wrap(
      spacing: AppTokens.space6,
      runSpacing: AppTokens.space10,
      children: cells,
    );
  }

  Widget _cell(
    String label,
    bool selected,
    VoidCallback onTap, {
    required double fontSize,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: AppTokens.gridCell,
        height: AppTokens.gridCell,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTokens.primary : AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(
            color: selected ? AppTokens.primary : AppTokens.borderOf(context),
          ),
        ),
        child: Text(
          label,
          style: AppText.body13.copyWith(
            fontSize: fontSize,
            color: selected ? Colors.white : AppTokens.textOf(context),
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
