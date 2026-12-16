// Validator.forInstanceOf and Validator.forType: a validator written as a
// function of the typed object, as Spring 6.1's factories make one.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

class Shape {
  Shape(this.name);
  String name;
}

class Circle extends Shape {
  Circle(super.name, this.radius);
  double radius;
}

void _checkName(Shape shape, Errors errors) {
  if (shape.name.isEmpty) {
    errors.rejectValue('name', 'required');
  }
}

void main() {
  group('Validator.forInstanceOf', () {
    final validator = Validator.forInstanceOf<Shape>(_checkName);

    test('supports an instance of the type and of its subtypes', () {
      expect(validator.supports(Shape('a')), isTrue);
      expect(validator.supports(Circle('a', 1)), isTrue);
      expect(validator.supports('a shape'), isFalse);
    });

    test('validates the object as its type, recording the errors', () {
      final errors = MapBindingResult({'name': ''}, 'shape');
      validator.validate(Shape(''), errors);
      expect(errors.fieldError('name')!.code, 'required');
      final valid = MapBindingResult({'name': 'disc'}, 'shape');
      validator.validate(Circle('disc', 2), valid);
      expect(valid.hasErrors, isFalse);
    });

    test('DataBinder runs it on a supported target', () {
      final binder = DataBinder(Shape(''), objectName: 'shape')
        ..validators.add(validator)
        ..validate();
      expect(binder.bindingResult.fieldError('name')!.code, 'required');
    });

    test('ValidationUtils.invokeValidator refuses an unsupported target', () {
      expect(
        () => ValidationUtils.invokeValidator(
          validator,
          42,
          MapBindingResult({}, 'number'),
        ),
        throwsArgumentError,
      );
    });
  });

  group('Validator.forType', () {
    final validator = Validator.forType<Shape>(_checkName);

    test('supports an object of exactly the type, not of a subtype', () {
      expect(validator.supports(Shape('a')), isTrue);
      expect(validator.supports(Circle('a', 1)), isFalse);
      expect(validator.supports('a shape'), isFalse);
    });

    test('validates the object as its type, recording the errors', () {
      final errors = MapBindingResult({'name': ''}, 'shape');
      validator.validate(Shape(''), errors);
      expect(errors.fieldError('name')!.code, 'required');
    });
  });
}
