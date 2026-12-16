// @ValidWhen: a class-level constraint whose condition is a SpEL
// expression. The functions below are what the build compiles from the
// expressions (`compiled:`), written by hand as the build writes them.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

abstract final class OnBooking {}

class Rooms {
  Rooms(this.open);
  final Set<String> open;
  bool isOpen(String room) => open.contains(room);
}

class Meeting {
  Meeting({this.startsAt, this.endsAt, this.room = 'blue'});
  DateTime? startsAt;
  DateTime? endsAt;
  String room;
}

// '#this.endsAt > #this.startsAt'
Object? _endsAfterStart(SpelInput input) {
  final meeting = input.root! as Meeting;
  return ValidWhen.operand(
        meeting.endsAt,
      ).compareTo(ValidWhen.operand(meeting.startsAt)) >
      0;
}

// "#this.room != ''"
Object? _hasRoom(SpelInput input) => (input.root! as Meeting).room != '';

// '@rooms.isOpen(#this.room)'
Object? _roomOpen(SpelInput input) =>
    (input.bean('rooms') as Rooms).isOpen((input.root! as Meeting).room);

const _endsAfter = ValidWhen(
  '#this.endsAt > #this.startsAt',
  field: 'endsAt',
  code: 'beforeStart',
  message: 'must end after it starts',
  compiled: _endsAfterStart,
);

final _introspector = Introspector()
  ..register(
    Introspection<Meeting>(
      properties: [
        IntrospectedProperty<Meeting>(
          'startsAt',
          type: DateTime,
          nullable: true,
          get: (m) => m.startsAt,
          set: (m, v) => m.startsAt = v as DateTime?,
        ),
        IntrospectedProperty<Meeting>(
          'endsAt',
          type: DateTime,
          nullable: true,
          get: (m) => m.endsAt,
          set: (m, v) => m.endsAt = v as DateTime?,
        ),
        IntrospectedProperty<Meeting>(
          'room',
          type: String,
          get: (m) => m.room,
          set: (m, v) => m.room = v! as String,
        ),
      ],
      annotations: const [
        _endsAfter,
        ValidWhen("#this.room != ''", compiled: _hasRoom),
        ValidWhen(
          '@rooms.isOpen(#this.room)',
          field: 'room',
          code: 'roomClosed',
          groups: [OnBooking],
          compiled: _roomOpen,
        ),
      ],
      instantiate: Meeting.new,
    ),
  );

final _nine = DateTime.utc(2026, 3, 2, 9);
final _ten = DateTime.utc(2026, 3, 2, 10);

BeanValidator _validator({BeanFactory? beans}) =>
    BeanValidator(introspector: _introspector, beanFactory: beans);

void main() {
  group('@ValidWhen', () {
    test('an object whose expression is true is valid', () {
      expect(
        _validator().validateObject(Meeting(startsAt: _nine, endsAt: _ten)),
        isEmpty,
      );
    });

    test('a false expression is a violation of the field, with its code and '
        'message', () {
      final meeting = Meeting(startsAt: _ten, endsAt: _nine);
      final violation = _validator().validateObject(meeting).single;
      expect(violation.propertyPath, 'endsAt');
      expect(violation.message, 'must end after it starts');
      expect(violation.constraint.name, 'beforeStart');
      expect(violation.leafBean, same(meeting));
      final errors = BeanPropertyBindingResult(
        meeting,
        'meeting',
        introspector: _introspector,
      );
      _validator().validate(meeting, errors);
      final error = errors.fieldError('endsAt')!;
      expect(error.codes.first, 'beforeStart.meeting.endsAt');
      expect(error.codes.last, 'beforeStart');
      expect(error.rejectedValue, _nine, reason: "the field's value");
      expect(error.defaultMessage, 'must end after it starts');
      expect(errors.hasGlobalErrors, isFalse);
    });

    test("a null operand of a comparison passes: presence is @NotNull's "
        'job', () {
      expect(_validator().validateObject(Meeting(startsAt: _nine)), isEmpty);
      expect(_validator().validateObject(Meeting(endsAt: _nine)), isEmpty);
      expect(_validator().validateObject(Meeting()), isEmpty);
    });

    test('without field: a class-level violation with an empty path and the '
        'default message', () {
      final meeting = Meeting(room: '');
      final violation = _validator().validateObject(meeting).single;
      expect(violation.propertyPath, '');
      expect(violation.constraint.name, 'ValidWhen');
      expect(violation.message, "must satisfy #this.room != ''");
      expect(violation.invalidValue, same(meeting));
      final errors = BeanPropertyBindingResult(
        meeting,
        'meeting',
        introspector: _introspector,
      );
      _validator().validate(meeting, errors);
      expect(errors.globalErrors.single.code, 'ValidWhen');
      expect(errors.hasFieldErrors(), isFalse);
    });

    test('a constraint of a group is checked only when the group is asked '
        'for, and reads the beans of the context', () {
      final beans = DefaultListableBeanFactory()
        ..registerSingleton('rooms', Rooms({'blue'}));
      final validator = _validator(beans: beans);
      final closed = Meeting(startsAt: _nine, endsAt: _ten, room: 'red');
      expect(validator.validateObject(closed), isEmpty);
      final violation = validator
          .validateObject(closed, groups: [OnBooking])
          .single;
      expect(violation.propertyPath, 'room');
      expect(violation.constraint.name, 'roomClosed');
      expect(
        validator.validateObject(
          Meeting(startsAt: _nine, endsAt: _ten),
          groups: [OnBooking],
        ),
        isEmpty,
      );
    });

    test('a bean without a bean factory fails, naming the bean', () {
      expect(
        () => _validator().validateObject(Meeting(), groups: [OnBooking]),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains("'rooms'"), contains('beanFactory')),
          ),
        ),
      );
    });

    test('several on one class are each checked', () {
      final violations = _validator().validateObject(
        Meeting(startsAt: _ten, endsAt: _nine, room: ''),
      );
      expect(violations.map((v) => v.constraint.name).toSet(), {
        'beforeStart',
        'ValidWhen',
      });
    });

    test('without the compiled condition it is a declaration error that '
        'says to run the build', () {
      final introspector = Introspector()
        ..register(
          const Introspection<Meeting>(
            properties: [],
            annotations: [ValidWhen('#this.room != null')],
            instantiate: Meeting.new,
          ),
        );
      expect(
        () => BeanValidator(introspector: introspector).validateObject(
          Meeting(),
        ),
        throwsA(
          isA<ConstraintDeclarationException>().having(
            (e) => e.message,
            'message',
            allOf(contains('#this.room != null'), contains('build_runner')),
          ),
        ),
      );
    });

    test('its attributes name the expression for the messages', () {
      expect(_endsAfter.attributes, {
        'expression': '#this.endsAt > #this.startsAt',
      });
      expect(
        const ValidWhen('#this.a').interpolatedMessage(),
        'must satisfy #this.a',
      );
    });
  });
}
