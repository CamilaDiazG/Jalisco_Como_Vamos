import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/https_only.dart';

void main() {
  test('una URL http:// falla antes de conectar', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final client = HttpClient();
      try {
        await expectLater(
          client.getUrl(Uri.parse('http://example.com/')),
          throwsA(
            isA<HttpException>().having(
              (e) => e.message,
              'message',
              'Cleartext traffic blocked',
            ),
          ),
        );
      } finally {
        client.close(force: true);
      }
    }, HttpsOnlyOverrides());
  });
}
