import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';
import 'harness.dart';

void main() {
  testWidgets('daftar terjemahan panjang bisa dicari dan digulir', (
    tester,
  ) async {
    final zip = buildZip(const [1]);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    server.catalogueOverride = [
      server.entry(),
      for (var i = 0; i < 30; i++)
        server.entry(id: 'v$i', name: 'Versi $i', abbreviation: 'V$i'),
      server.entry(
        id: 'milt',
        name: 'Modified Indonesian Literal Translation',
        abbreviation: 'MILT',
      ),
    ];
    final api = ApiClient(dio: Dio()..httpClientAdapter = server);
    final h = await makeHarness(client: api);
    addTearDown(h.close);
    await h.deps.downloads.prefs.setString(
      installedTranslationsKey,
      '{"v5":2}',
    );

    await tester.pumpWidget(h.app('/setelan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terjemahan default'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('translation-search')), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.headphones_outlined), findsWidgets);

    // Terjemahan terunduh (v5) tampil di atas yang belum terunduh (v0).
    final dyInstalled = tester
        .getTopLeft(find.byKey(const Key('translation-v5')))
        .dy;
    final dyOther = tester
        .getTopLeft(find.byKey(const Key('translation-v0')))
        .dy;
    expect(dyInstalled, lessThan(dyOther));

    await tester.enterText(find.byKey(const Key('translation-search')), 'milt');
    await tester.pumpAndSettle();

    expect(
      find.text('Modified Indonesian Literal Translation'),
      findsOneWidget,
    );
    expect(find.text('Versi 3'), findsNothing);
  });
}
