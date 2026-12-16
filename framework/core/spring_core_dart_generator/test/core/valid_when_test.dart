// @ValidWhen: the build compiles the expression of each class-level
// constraint into the class's description, and reports what is wrong with
// one of them (an expression that is no condition, an unknown field or
// bean, a class the validator cannot read, a place that is no class) in
// one report.
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _calendar = '''
@Component()
class Calendar {
  bool isWorkday(DateTime? day) => day == null || day.weekday < 6;
}
''';

void main() {
  group('@ValidWhen', () {
    test('the class description holds the compiled condition', () async {
      final code = await generateModule('''
$_calendar

@Introspected()
@ValidWhen(
  '#this.endsAt > #this.startsAt',
  field: 'endsAt',
  code: 'beforeStart',
  message: 'must end after it starts',
)
@ValidWhen('@calendar.isWorkday(#this.startsAt)', groups: [Meeting])
class Meeting {
  DateTime? startsAt;
  DateTime? endsAt;
}
''');
      expect(
        code,
        allOf([
          hasCode(
            "ValidWhen(r'#this.endsAt > #this.startsAt', field: r'endsAt', "
            "code: r'beforeStart', message: r'must end after it starts', "
            r'compiled: _$validWhen',
          ),
          hasCode(r'Object? _$validWhen'),
          hasCode('ValidWhen.operand('),
          hasCode("input.bean(r'calendar')as Calendar).isWorkday("),
        ]),
      );
    });

    test('the compiled condition compiles with the runtime', () async {
      final errors = await compileErrors({
        'lib/src/meeting.dart':
            '''
$_calendar

@Introspected()
@ValidWhen('#this.endsAt > #this.startsAt', field: 'endsAt')
@ValidWhen("#this.title != '' && @calendar.isWorkday(#this.startsAt)")
class Meeting {
  DateTime? startsAt;
  DateTime? endsAt;
  String title = '';
}
''',
      }, proxyMode: ProxyMode.none);
      expect(errors, isEmpty);
    });

    test('a @ConfigurationProperties class gets its compiled condition in '
        'the binding description', () async {
      final code = await generateModule('''
@Validated()
@ConfigurationProperties('meetings')
@ValidWhen('#this.longest >= #this.shortest', field: 'longest')
class MeetingLimits {
  int shortest = 15;
  int longest = 60;
}
''');
      expect(
        code,
        allOf([
          hasCode(
            "ValidWhen(r'#this.longest >= #this.shortest', "
            r"field: r'longest', compiled: _$validWhen",
          ),
          hasCode(r'Object? _$validWhen'),
        ]),
      );
      final errors = await compileErrors({
        'lib/src/limits.dart': '''
@Validated()
@ConfigurationProperties('meetings')
@ValidWhen('#this.longest >= #this.shortest', field: 'longest')
class MeetingLimits {
  int shortest = 15;
  int longest = 60;
}
''',
      }, proxyMode: ProxyMode.none);
      expect(errors, isEmpty);
    });

    test('every misuse is a problem of one build report', () async {
      final result = await buildPackage({
        'lib/src/beans.dart': scanRoot,
        'lib/src/service.dart':
            '''
$coreImport
$_calendar

@Introspected()
@ValidWhen('#this.title')
class NoCondition {
  String title = '';
}

@Introspected()
@ValidWhen("#this.title != ''", field: 'titel')
class UnknownField {
  String title = '';
}

@Introspected()
@ValidWhen("#this.titel != ''")
class Misspelled {
  String title = '';
}

@Introspected()
@ValidWhen('@calender.isWorkday(#this.day)')
class UnknownBean {
  DateTime day = DateTime(2026);
}

@ValidWhen("#this.title != ''")
class NotDescribed {
  String title = '';
}

@Introspected()
class OnAField {
  @ValidWhen("#this != ''")
  String title = '';
}
''',
      });
      expect(result.succeeded, isFalse);
      final errors = result.errors.join('\n');
      expect(
        errors,
        allOf([
          startsWith('6 problems in this build:'),
          contains(
            "@ValidWhen on NoCondition: the expression '#this.title' gives "
            'a String, and a condition gives a bool.',
          ),
          contains(
            "@ValidWhen(field: 'titel') on UnknownField: UnknownField has no "
            "field titel; did you mean 'title'?",
          ),
          contains(
            "@ValidWhen on Misspelled: the expression '#this.titel != ''' "
            'is invalid',
          ),
          contains("did you mean 'title'?"),
          contains(
            '@ValidWhen on UnknownBean: the expression '
            "'@calender.isWorkday(#this.day)' is invalid",
          ),
          contains("No bean named 'calender'; did you mean 'calendar'?"),
          contains(
            '@ValidWhen on class NotDescribed: the validator reads the '
            'constraints of a class from its description, and NotDescribed '
            'has none. Add '
            '@Introspected() to NotDescribed.',
          ),
          contains(
            '@ValidWhen on the field OnAField.title: it is a constraint of a '
            'class, whose expression sees the object as #this. Put it on the '
            'class '
            "OnAField, with field: 'title' to report the violation on that "
            'field.',
          ),
        ]),
      );
    });
  });
}
