import 'package:alkitab_pwa/core/db/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('contentDbName memakai prefix pkg', () {
    expect(DbManager.contentDbName(3), 'alkitab_content_pkg3');
  });
}
