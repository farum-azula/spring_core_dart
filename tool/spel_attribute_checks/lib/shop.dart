// The beans whose methods carry the application's annotations.
import 'package:spel_attribute_checks/annotations.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

/// An order of the shop (not `Order`, an annotation of Spring);
/// `@Introspected` lets the interpreter read its properties.
@Introspected()
class ShopOrder {
  const ShopOrder(this.id, {this.active = true});

  final String id;
  final bool active;

  @override
  String toString() => id;
}

/// A payment, read through `Object` by [Payments.import].
@Introspected()
class Payment {
  const Payment(this.account, this.amount);

  final String account;
  final int amount;

  @override
  String toString() => '$account $amount';
}

/// What [Payments.pay] returns.
class Receipt {
  const Receipt(this.account, this.amount, {this.declined = false});

  final String account;
  final int amount;
  final bool declined;
}

@Service()
class Orders {
  @KeepWhere('filterObject.active')
  List<ShopOrder> all() => const [
    ShopOrder('a-1'),
    ShopOrder('a-2', active: false),
    ShopOrder('a-3'),
  ];

  @KeepWhere.arguments('filterObject.active')
  List<String> ship(List<ShopOrder> orders) => [
    for (final order in orders) order.id,
  ];

  @KeepWhere.arguments('filterObject.active', elementsOf: 'orders')
  List<String> merge(List<ShopOrder> orders, List<ShopOrder> extra) => [
    for (final order in [...orders, ...extra]) order.id,
  ];

  @Idempotent(key: '#order.id')
  String place(ShopOrder order) => 'placed ${order.id}';
}

@Service()
class Payments {
  @Audited(condition: '#amount > 1000', unless: '#result.declined')
  Receipt pay(String account, int amount) =>
      Receipt(account, amount, declined: account == 'frozen');

  /// The type of [payment] is `Object` to the build: the compiled form
  /// reads `amount` through the property readers of the `SpelInput`, which
  /// `MethodExpressions` does not give, so it throws and the interpreter
  /// answers.
  @Audited(condition: '#payment.amount > 1000')
  void import(Object payment) {}
}

/// Its `@Audited` methods are called by `AuditedCommands`, without a
/// proxy.
@Service()
class Ledger {
  final List<String> entries = [];

  @Audited(condition: '#amount > 1000', unless: "#result == 'skipped'")
  String post(String account, int amount) {
    if (account == 'closed') {
      return 'skipped';
    }
    entries.add('$account $amount');
    return 'posted';
  }
}
