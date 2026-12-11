// The scenarios (scenarios.dart) in a @SpringBootTest class.
// spel_attribute_test.dart runs the same scenarios in an application
// started by springBootTest. The generator writes
// spring_gen/spel_attribute_spring_boot.test.spring.dart.
import 'package:spel_attribute_checks/aspects.dart';
import 'package:spel_attribute_checks/audited_commands.dart';
import 'package:spel_attribute_checks/method_expressions.dart';
import 'package:spel_attribute_checks/shop.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show Autowired, BeforeEach, SpringBootTest, Test;

import 'scenarios.dart';
import 'spring_gen/spel_attribute_spring_boot.test.spring.dart';

@SpringBootTest(application: 'lib/main.dart')
class SpelAttributeSpringBootTest {
  @Autowired()
  late Orders orders;
  @Autowired()
  late Payments payments;
  @Autowired()
  late Ledger ledger;
  @Autowired()
  late AuditLog log;
  @Autowired()
  late MethodExpressions expressions;
  @Autowired()
  late IdempotentAspect idempotent;
  @Autowired()
  late AuditedCommands commands;
  @Autowired()
  late ConfigurableListableBeanFactory beanFactory;

  late Scenarios scenarios;

  @BeforeEach()
  void startAfresh() {
    scenarios = Scenarios(
      orders: orders,
      payments: payments,
      ledger: ledger,
      log: log,
      expressions: expressions,
      idempotent: idempotent,
      commands: commands,
      beanFactory: beanFactory,
    )..reset();
  }

  @Test()
  void keepWhereFiltersTheResult() => scenarios.keepWhereFiltersTheResult();

  @Test()
  void keepWhereFiltersTheOnlyCollectionArgument() =>
      scenarios.keepWhereFiltersTheOnlyCollectionArgument();

  @Test()
  void keepWhereFiltersTheArgumentElementsOfNames() =>
      scenarios.keepWhereFiltersTheArgumentElementsOfNames();

  @Test()
  void auditedRecordsTheCallsWhoseConditionHoldsUnlessTheResultSaysSo() =>
      scenarios
          .auditedRecordsTheCallsWhoseConditionHoldsUnlessTheResultSaysSo();

  @Test()
  void aCompiledFunctionThatThrowsLeavesTheExpressionToTheInterpreter() =>
      scenarios
          .aCompiledFunctionThatThrowsLeavesTheExpressionToTheInterpreter();

  @Test()
  void aPostProcessorEvaluatesTheCompiledFormsWithoutAProxy() =>
      scenarios.aPostProcessorEvaluatesTheCompiledFormsWithoutAProxy();

  @Test()
  void theIntrospectedMethodHoldsTheCompiledForms() =>
      scenarios.theIntrospectedMethodHoldsTheCompiledForms();

  @Test()
  void idempotentRefusesASecondCallWithTheSameKey() =>
      scenarios.idempotentRefusesASecondCallWithTheSameKey();
}

void main() => runSpringTests();
