/// `id = book_order * 1_000_000 + chapter * 1_000 + verse` (kontrak backend).
int verseId(int bookOrder, int chapter, int verse) =>
    bookOrder * 1000000 + chapter * 1000 + verse;
