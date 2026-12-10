/// Satu ayat dalam timeline audio pasal.
class VerseTiming {
  const VerseTiming({
    required this.verse,
    required this.begin,
    required this.end,
  });

  final int verse;
  final double begin;
  final double end;

  factory VerseTiming.fromJson(Map<String, dynamic> json) => VerseTiming(
    verse: (json['verse'] as num).toInt(),
    begin: (json['begin'] as num).toDouble(),
    end: (json['end'] as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'verse': verse,
    'begin': begin,
    'end': end,
  };
}

/// Timing + URL audio untuk satu pasal.
class AudioChapter {
  const AudioChapter({required this.audioUrl, required this.verses});

  final String audioUrl;
  final List<VerseTiming> verses;

  factory AudioChapter.fromJson(Map<String, dynamic> json) => AudioChapter(
    audioUrl: '${json['audio_url'] ?? ''}',
    verses: [
      for (final item in (json['verses'] as List? ?? const []))
        if (item is Map<String, dynamic>) VerseTiming.fromJson(item),
    ],
  );

  Map<String, dynamic> toJson() => {
    'audio_url': audioUrl,
    'verses': [for (final v in verses) v.toJson()],
  };
}

/// Nomor ayat pada [position]; null bila audio sudah lewat ayat terakhir.
int? verseAt(Duration position, List<VerseTiming> timings) {
  if (timings.isEmpty) return null;
  final seconds = position.inMilliseconds / 1000.0;
  if (seconds < timings.first.begin) return timings.first.verse;

  // Timing terurut berdasarkan `begin`; cari indeks terbesar dengan begin <=
  // seconds lewat binary search, lalu cek apakah masih di dalam interval.
  var lo = 0;
  var hi = timings.length - 1;
  var idx = 0;
  while (lo <= hi) {
    final mid = (lo + hi) ~/ 2;
    if (timings[mid].begin <= seconds) {
      idx = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  final t = timings[idx];
  if (seconds < t.end) return t.verse;
  return null;
}
