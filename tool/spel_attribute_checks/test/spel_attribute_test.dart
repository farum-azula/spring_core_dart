// The scenarios (scenarios.dart) in the application started by
// springBootTest. spel_attribute_spring_boot_test.dart runs the same
// scenarios in a @SpringBootTest class.
import 'package:spel_attribute_checks/aspects.dart';
import 'package:spel_attribute_checks/audited_commands.dart';
import 'package:spel_attribute_checks/method_expressions.dart';
import 'package:spel_attribute_checks/shop.dart';
import 'package:spel_attribute_checks/spring_gen/main.spring.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'scenarios.dart';

void main() {
  final app = springBootTest(springApplication);
  late Scenarios scenarios;

  setUp(() {
    scenarios = Scenarios(
      orders: app.getBean<Orders>(),
      payments: app.getBean<Payments>(),
      ledger: app.getBean<Ledger>(),
      log: app.getBean<AuditLog>(),
      expressions: app.getBean<MethodExpressions>(),
      idempotent: app.getBean<IdempotentAspect>(),
      commands: app.getBean<AuditedCommands>(),
      beanFactory: app.context.beanFactory,
    )..reset();
  });

  group('@KeepWhere:', () {
    test('filters the result', () {
      scenarios.keepWhereFiltersTheResult();
    });
    test('filters the only collection argument', () {
      scenarios.keepWhereFiltersTheOnlyCollectionArgument();
    });
    test('filters the argument elementsOf names', () {
      scenarios.keepWhereFiltersTheArgumentElementsOfNames();
    });
  });

  group('@Audited:', () {
    test('records the calls whose condition holds, unless the result says '
        'so', () {
      scenarios
          .auditedRecordsTheCallsWhoseConditionHoldsUnlessTheResultSaysSo();
    });
    test('a compiled function that throws leaves the expression to the '
        'interpreter', () {
      scenarios
          .aCompiledFunctionThatThrowsLeavesTheExpressionToTheInterpreter();
    });
    test('a bean post-processor evaluates the compiled forms without a '
        'proxy', () {
      scenarios.aPostProcessorEvaluatesTheCompiledFormsWithoutAProxy();
    });
    test('the IntrospectedMethod holds the compiled forms of a bean no '
        'pointcut matches', () {
      scenarios.theIntrospectedMethodHoldsTheCompiledForms();
    });
  });

  group('@Idempotent:', () {
    test('refuses a second call with the same key', () {
      scenarios.idempotentRefusesASecondCallWithTheSameKey();
    });
  });
}
