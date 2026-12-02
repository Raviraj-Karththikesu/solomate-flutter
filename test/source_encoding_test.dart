import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app source has no text damaged by a wrong encoding', () {
    // "â€" followed by a punctuation byte is what an em or en dash turns into
    // when UTF-8 is read as Windows-1252; users would see it on screen.
    final damaged = RegExp('â€');
    final offenders = <String>[
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            damaged.hasMatch(entity.readAsStringSync()))
          entity.path,
    ];

    expect(offenders, isEmpty);
  });
}
