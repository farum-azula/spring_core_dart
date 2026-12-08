// With this starter and Flutter imported, `Size` is `dart:ui`'s and the
// validation constraint on a length is the core's `Length`: no name is
// hidden or renamed for it.
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';

void main() {
  test('Size is the one of dart:ui', () {
    const size = Size(2, 3);
    expect(size, isA<ui.Size>());
    expect(size.width, 2);
  });

  test('Length is the validation constraint', () {
    const length = Length(min: 1, max: 3);
    expect(length, isA<Constraint>());
    expect(length.name, 'Length');
    expect(length.interpolatedMessage(), 'length must be between 1 and 3');
  });

  test('Length on an introspected field is checked by the validator', () {
    final validator = BeanValidator(
      introspector: Introspector(introspections: $application.introspections),
    );
    BookCard card(int editions) => BookCard(
      title: 'Dune',
      author: 'Frank Herbert',
      year: 1965,
      editions: [for (var i = 0; i < editions; i++) BookEdition(format: '$i')],
    );

    expect(validator.validateObject(card(2)), isEmpty);
    final violation = validator.validateObject(card(1)).single;
    expect(violation.propertyPath, 'editions');
    expect(violation.constraint, isA<Length>());
  });
}
