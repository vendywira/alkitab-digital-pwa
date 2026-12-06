import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/db_manager.dart';
import '../../core/db/package_file.dart';
import '../../core/network/api_client.dart';
import '../../core/services/audio_chapter_service.dart';
import '../../core/services/content_package.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/kit.dart';

/// Layar Unduhan offline: daftar terjemahan & audio yang tersimpan, bisa
/// dihapus untuk membebaskan ruang.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _TranslationDownload {
  _TranslationDownload({
    required this.id,
    required this.version,
    required this.name,
    required this.abbreviation,
    required this.bytes,
    required this.active,
  });

  final String id;
  final int version;
  final String name;
  final String abbreviation;
  final int bytes;
  final bool active;
}

class _AudioGroup {
  _AudioGroup({
    required this.audioId,
    required this.name,
    required this.bytes,
    required this.items,
    required this.labels,
  });

  final String audioId;
  final String name;
  final int bytes;
  final List<AudioDownloadInfo> items;
  final List<String> labels;
}

class _DownloadScreenState extends State<DownloadScreen> {
  bool _loading = true;
  List<_TranslationDownload> _translations = const [];
  List<_AudioGroup> _audio = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final scope = AppScope.of(context);
    final downloads = scope.downloads;
    if (downloads.translations.isEmpty) {
      await downloads.loadTranslations();
    }
    if (!mounted) return;

    final prefs = downloads.prefs;
    final installed = installedTranslations(prefs);
    final manifests = {
      for (final m in downloads.translations) m.translationId: m,
    };

    final translations = <_TranslationDownload>[];
    for (final entry in installed.entries) {
      final m = manifests[entry.key];
      final bytes = await scope.storage.readFile(
        packageKey(entry.value, translation: entry.key),
      );
      translations.add(
        _TranslationDownload(
          id: entry.key,
          version: entry.value,
          name: m?.translationName ?? entry.key.toUpperCase(),
          abbreviation: m?.abbreviation ?? entry.key.toUpperCase(),
          bytes: bytes?.length ?? 0,
          active: entry.key == downloads.activeTranslation,
        ),
      );
    }
    translations.sort((a, b) => a.name.compareTo(b.name));

    final bookNames = {for (final b in scope.bible.books) b.id: b.name};
    final byId = <String, List<AudioDownloadInfo>>{};
    for (final info in audioDownloads(prefs)) {
      byId.putIfAbsent(info.audioId, () => []).add(info);
    }
    final audio = <_AudioGroup>[];
    for (final entry in byId.entries) {
      final items = entry.value
        ..sort(
          (a, b) => a.bookId == b.bookId
              ? a.chapter.compareTo(b.chapter)
              : a.bookId.compareTo(b.bookId),
        );
      String? name;
      for (final m in downloads.translations) {
        if (m.audio?.id == entry.key) {
          name = m.audio!.name;
          break;
        }
      }
      audio.add(
        _AudioGroup(
          audioId: entry.key,
          name: name ?? 'Audio ${entry.key.toUpperCase()}',
          bytes: items.fold(0, (sum, e) => sum + e.bytes),
          items: items,
          labels: [
            for (final e in items)
              '${bookNames[e.bookId] ?? 'Kitab ${e.bookId}'} ${e.chapter}',
          ],
        ),
      );
    }
    audio.sort((a, b) => a.name.compareTo(b.name));

    if (!mounted) return;
    setState(() {
      _translations = translations;
      _audio = audio;
      _loading = false;
    });
  }

  Future<bool> _confirm(String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _deleteTranslation(_TranslationDownload item) async {
    final scope = AppScope.of(context);
    if (!await _confirm(
      'Hapus ${item.abbreviation}?',
      'Paket ${item.name} versi ${item.version} akan dihapus dari perangkat.',
    )) {
      return;
    }
    await scope.storage.deleteFile(
      packageKey(item.version, translation: item.id),
    );
    await deletePackageDb(
      DbManager.contentDbName(item.version, translation: item.id),
    );
    await unmarkInstalled(scope.downloads.prefs, item.id);
    await _load();
  }

  Future<void> _deleteAudio(_AudioGroup group) async {
    final scope = AppScope.of(context);
    if (!await _confirm(
      'Hapus audio ${group.name}?',
      '${group.items.length} pasal audio (${_size(group.bytes)}) akan dihapus.',
    )) {
      return;
    }
    for (final info in group.items) {
      await removeAudioDownload(scope.storage, scope.downloads.prefs, info);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Unduhan Offline', showBack: true),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(AppTokens.space16),
                children: [
                  const SectionLabel('Terjemahan'),
                  const SizedBox(height: AppTokens.space8),
                  if (_translations.isEmpty)
                    Text(
                      'Belum ada terjemahan yang diunduh.',
                      style: AppText.meta11,
                    ),
                  for (final item in _translations) ...[
                    _DownloadTile(
                      icon: Icons.menu_book_outlined,
                      title: '${item.name} (${item.abbreviation})',
                      subtitle:
                          'Versi ${item.version} · ${_size(item.bytes)}'
                          '${item.active ? ' · Dipakai' : ''}',
                      onDelete: item.active
                          ? null
                          : () => _deleteTranslation(item),
                    ),
                    const SizedBox(height: AppTokens.space8),
                  ],
                  const SizedBox(height: AppTokens.space12),
                  const SectionLabel('Audio'),
                  const SizedBox(height: AppTokens.space8),
                  if (_audio.isEmpty)
                    Text(
                      'Belum ada audio yang diunduh.',
                      style: AppText.meta11,
                    ),
                  for (final group in _audio) ...[
                    _DownloadTile(
                      icon: Icons.headphones_outlined,
                      title: group.name,
                      subtitle:
                          '${group.items.length} pasal · ${_size(group.bytes)}',
                      detail: _previewLabels(group.labels),
                      onDelete: () => _deleteAudio(group),
                    ),
                    const SizedBox(height: AppTokens.space8),
                  ],
                  const SizedBox(height: AppTokens.space12),
                  Text(
                    'Hapus terjemahan/audio yang tidak dipakai untuk '
                    'membebaskan ruang. Terjemahan aktif tidak bisa dihapus.',
                    style: AppText.meta11.copyWith(height: 1.4),
                  ),
                ],
              ),
            ),
    );
  }

  static String _previewLabels(List<String> labels) {
    if (labels.length <= 4) return labels.join(', ');
    return '${labels.take(4).join(', ')} +${labels.length - 4} lainnya';
  }

  static String _size(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / 1024 / 1024;
    return mb < 0.1
        ? '${(bytes / 1024).round()} KB'
        : '${mb.toStringAsFixed(1)} MB';
  }
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.detail,
    this.onDelete,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? detail;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space12,
        vertical: AppTokens.space10,
      ),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: Row(
        children: [
          IconBadge(icon: icon),
          const SizedBox(width: AppTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body13.copyWith(
                    color: AppTokens.textOf(context),
                  ),
                ),
                const SizedBox(height: AppTokens.space2),
                Text(subtitle, style: AppText.meta11),
                if (detail != null) ...[
                  const SizedBox(height: AppTokens.space2),
                  Text(
                    detail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta11.copyWith(color: AppTokens.textFaint),
                  ),
                ],
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline, size: 20),
              color: AppTokens.danger,
              onPressed: onDelete,
            )
          else
            const Icon(
              Icons.lock_outline,
              size: 18,
              color: AppTokens.textFaint,
              semanticLabel: 'Dipakai',
            ),
        ],
      ),
    );
  }
}
