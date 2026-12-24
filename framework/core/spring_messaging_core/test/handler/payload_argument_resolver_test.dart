import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  final notBlank = Validator.forInstanceOf<String>((text, errors) {
    if (text.trim().isEmpty) {
      errors.reject('NotBlank', defaultMessage: 'must not be blank');
    }
  });
  final noDuplicates = Validator.forInstanceOf<List<String>>((names, errors) {
    if (names.toSet().length != names.length) {
      errors.reject('Unique', defaultMessage: 'must not repeat');
    }
  });

  MessageArgument checked(
    TypeInfo<Object?> type,
    Validator validator,
  ) => PayloadArgumentResolver(validator: validator).bind(
    IntrospectedParameter(
      'notes',
      type: type,
      annotations: const [Valid()],
    ),
    [],
  );

  Matcher failsWith<E extends MessagingException>(String message) => throwsA(
    isA<E>().having(
      (exception) => exception.message,
      'message',
      message,
    ),
  );

  test('the values of a @Valid() map are checked one by one', () {
    final notes = checked(
      const MapType(ClassType<String>(), ClassType<String>()),
      notBlank,
    );
    expect(notes(GenericMessage({'first': 'milk'})), {'first': 'milk'});
    expect(
      () => notes(GenericMessage({'first': 'milk', 'second': ' '})),
      failsWith<MessageArgumentNotValidException>(
        'The argument notes[second] is not valid: 1 error (must not be '
        'blank)',
      ),
    );
  });

  test('a collection the validator has rules for is checked as a whole', () {
    final names = checked(
      const ListType(ClassType<String>()),
      noDuplicates,
    );
    expect(
      () => names(GenericMessage(['ann', 'ann'])),
      failsWith<MessageArgumentNotValidException>(
        'The argument notes is not valid: 1 error (must not repeat)',
      ),
    );
  });

  test('a @Valid() payload the validator has no rules for is refused', () {
    final count = checked(const ClassType<int>(), notBlank);
    expect(
      () => count(GenericMessage(3)),
      failsWith<MessageHandlingException>(
        'Parameter notes is to be checked, and _TypedValidator<String> has '
        'no rules for a int',
      ),
    );
  });
}
