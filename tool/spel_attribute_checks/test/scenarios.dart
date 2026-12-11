// The scenarios of the application's own annotations, on the beans of
// lib/: spel_attribute_test.dart runs them in an application started by
// springBootTest, spel_attribute_spring_boot_test.dart in a
// @SpringBootTest class. MethodExpressions.answers shows which evaluated
// each expression: the function the build compiled, or the interpreter.
import 'package:spel_attribute_checks/annotations.dart';
import 'package:spel_attribute_checks/aspects.dart';
import 'package:spel_attribute_checks/audited_commands.dart';
import 'package:spel_attribute_checks/method_expressions.dart';
import 'package:spel_attribute_checks/shop.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

/// The beans the scenarios use, and the scenarios.
final class Scenarios {
  Scenarios({
    required this.orders,
    required this.payments,
    required this.ledger,
    required this.log,
    required this.expressions,
    required this.idempotent,
    required this.commands,
    required this.beanFactory,
  });

  final Orders orders;
  final Payments payments;
  final Ledger ledger;
  final AuditLog log;
  final MethodExpressions expressions;
  final IdempotentAspect idempotent;
  final AuditedCommands commands;
  final ConfigurableListableBeanFactory beanFactory;

  void reset() {
    log.entries.clear();
    expressions.answers.clear();
    idempotent.reset();
    ledger.entries.clear();
  }

  static List<String> ids(List<ShopOrder> orders) => [
    for (final order in orders) order.id,
  ];

  void keepWhereFiltersTheResult() {
    expect(ids(orders.all()), ['a-1', 'a-3']);
    expect(expressions.answers, ['compiled', 'compiled', 'compiled']);
  }

  void keepWhereFiltersTheOnlyCollectionArgument() {
    final shipped = orders.ship(const [
      ShopOrder('s-1'),
      ShopOrder('s-2', active: false),
      ShopOrder('s-3'),
    ]);
    expect(shipped, ['s-1', 's-3']);
    expect(expressions.answers, everyElement('compiled'));
  }

  void keepWhereFiltersTheArgumentElementsOfNames() {
    final merged = orders.merge(
      const [ShopOrder('m-1'), ShopOrder('m-2', active: false)],
      const [ShopOrder('x-1', active: false), ShopOrder('x-2')],
    );
    expect(merged, ['m-1', 'x-1', 'x-2']);
    expect(expressions.answers, ['compiled', 'compiled']);
  }

  void auditedRecordsTheCallsWhoseConditionHoldsUnlessTheResultSaysSo() {
    expect(payments.pay('acc', 500).declined, isFalse);
    expect(payments.pay('acc', 5000).declined, isFalse);
    expect(payments.pay('frozen', 5000).declined, isTrue);
    expect(log.entries, ['pay(acc, 5000)']);
    // The condition of each call, and the unless of the two that ran it.
    expect(expressions.answers, List.filled(5, 'compiled'));
  }

  void aCompiledFunctionThatThrowsLeavesTheExpressionToTheInterpreter() {
    final signature = beanFactory
        .getBeanDefinition('payments')
        .aopProxy!
        .signatures
        .singleWhere((signature) => signature.name == 'import');
    expect(
      signature.compiledExpression(
        Audited,
        'condition',
        '#payment.amount > 1000',
      ),
      isNotNull,
    );
    payments
      ..import(const Payment('acc', 5000))
      ..import(const Payment('acc', 10));
    expect(log.entries, ['import(acc 5000)']);
    expect(expressions.answers, ['interpreted', 'interpreted']);
  }

  void idempotentRefusesASecondCallWithTheSameKey() {
    expect(orders.place(const ShopOrder('o-1')), 'placed o-1');
    expect(
      () => orders.place(const ShopOrder('o-1', active: false)),
      throwsA(
        isA<DuplicateCallException>().having((e) => e.key, 'key', 'o-1'),
      ),
    );
    expect(orders.place(const ShopOrder('o-2')), 'placed o-2');
    expect(expressions.answers, List.filled(3, 'compiled'));
  }

  void aPostProcessorEvaluatesTheCompiledFormsWithoutAProxy() {
    expect(AopUtils.isAopProxy(ledger), isFalse);
    final post = beanFactory
        .getBeanDefinition('ledger')
        .annotatedMethods
        .singleWhere((method) => method.name == 'post');
    expect(
      post.compiledExpression(Audited, 'condition', '#amount > 1000'),
      isNotNull,
    );
    expect(
      post.compiledExpression(Audited, 'unless', "#result == 'skipped'"),
      isNotNull,
    );
    expect(commands.names, contains('ledger.post'));
    expect(commands.run('ledger.post', ['acc', 10]), 'posted');
    expect(commands.run('ledger.post', ['acc', 5000]), 'posted');
    expect(commands.run('ledger.post', ['closed', 5000]), 'skipped');
    expect(log.entries, ['ledger.post(acc, 5000)']);
    expect(ledger.entries, ['acc 10', 'acc 5000']);
    expect(expressions.answers, List.filled(5, 'compiled'));
  }

  // As the README of spring_core_dart shows it.
  void theIntrospectedMethodHoldsTheCompiledForms() {
    final post = beanFactory
        .getBeanDefinition('ledger')
        .annotatedMethods
        .singleWhere((method) => method.name == 'post');
    final audited = post.annotation<Audited>()!;
    final compiled = post.compiledExpression(
      Audited,
      'condition',
      audited.condition!,
    );
    final holds = compiled!.evaluate(const SpelInput(['acc', 5000])) == true;
    final result = post.invoke(ledger, ['acc', 5000]);
    expect(holds, isTrue);
    expect(result, 'posted');
    expect(compiled.evaluate(const SpelInput(['acc', 10])), isFalse);
  }
}
