import 'package:spring_core_dart/jakarta.dart' as jakarta;
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

import 'support.dart';

DefaultListableBeanFactory factoryWith(List<BeanDefinition<Object>> list) {
  final factory = DefaultListableBeanFactory();
  list.forEach(factory.registerBeanDefinition);
  return factory;
}

/// A configuration that is a Greeter itself and looks up greeters later.
class LazyConfig implements Greeter {
  LazyConfig(this.greeters);
  final ObjectProvider<Greeter> greeters;
  @override
  String greet() => 'config';
}

class Cart {
  Cart() : id = ++created;
  static int created = 0;
  final int id;
  final items = <String>[];
  int get size => items.length;
}

abstract interface class Basket {
  void add(String item);
  int get size;
}

final class SessionBasket implements Basket {
  SessionBasket() : id = ++created;
  static int created = 0;
  final int id;
  final _items = <String>[];
  @override
  void add(String item) => _items.add(item);
  @override
  int get size => _items.length;
}

/// What the generator writes for `ScopedProxyMode.interfaces`: the
/// interfaces only, reaching the instance through them.
class BasketProxy implements Basket {
  BasketProxy(this._resolve);
  final Object Function() _resolve;
  @override
  void add(String item) => (_resolve() as Basket).add(item);
  @override
  int get size => (_resolve() as Basket).size;
}

/// An AOP proxy of the interfaces: what a final class is wrapped in.
class CountingBasket implements Basket {
  CountingBasket(this._target);
  final Basket _target;
  static int calls = 0;
  @override
  void add(String item) {
    calls++;
    _target.add(item);
  }

  @override
  int get size => _target.size;
}

class CountingProcessor extends BeanPostProcessor {
  @override
  Object postProcessAfterInitialization(Object bean, String beanName) =>
      bean is SessionBasket ? CountingBasket(bean) : bean;
}

class Checkout {
  Checkout(this.basket);
  final Basket basket;
}

/// What the generator writes for `@Scope(proxyMode:)` (its lazy proxy).
class CartProxy implements Cart {
  CartProxy(this._target);
  final Cart Function() _target;
  @override
  int get id => _target().id;
  @override
  List<String> get items => _target().items;
  @override
  int get size => _target().size;
}

class Shop {
  Shop(this.cart);
  final Cart cart;
}

class Clocked {
  Clocked(this.greeter);
  final jakarta.Provider<Greeter> greeter;
}

class ByName {
  Greeter? greeter;
  Greeter? other;
}

void main() {
  setUp(log.clear);

  group('self references', () {
    test('a collection falls back to own @Bean products, never itself', () {
      final factory = factoryWith([
        BeanDefinition<LazyConfig>(
          name: 'cfg',
          types: const [LazyConfig, Greeter],
          create: (r) => LazyConfig(r.provider<Greeter>()),
        ),
        BeanDefinition<German>(
          name: 'own',
          types: const [German, Greeter],
          factoryBeanName: 'cfg',
          factoryMethodName: 'own',
          create: (_) => German(),
        ),
      ]);
      final config = factory.getBean<LazyConfig>();
      expect(config.greeters.orderedList(), [isA<German>()]);
      factory.registerBeanDefinition(english());
      expect(config.greeters.orderedList(), [isA<English>()]);
    });
  });

  group('scoped proxies', () {
    late SimpleMapScope scope;
    late DefaultListableBeanFactory factory;
    late List<SpringLogRecord> records;

    setUp(() {
      records = [];
      final saved = SpringLog.handler;
      SpringLog.handler = records.add;
      addTearDown(() => SpringLog.handler = saved);
      scope = SimpleMapScope();
      factory = factoryWith([
        BeanDefinition<Cart>(
          name: 'cart',
          scope: 'session',
          scopedProxy: CartProxy.new,
          create: (_) => Cart(),
        ),
        BeanDefinition<Shop>(
          name: 'shop',
          dependencies: const [Dependency(Cart)],
          create: (r) => Shop(r.dependency<Cart>()),
        ),
      ])..registerScope('session', scope);
    });

    test('a singleton reaches the current instance through the proxy', () {
      factory.validateBeanGraph();
      final shop = factory.getBean<Shop>();
      expect(shop.cart, isA<CartProxy>());
      expect(factory.getBean<Cart>(), same(shop.cart));
      shop.cart.items.add('book');
      final first = shop.cart.id;
      expect(shop.cart.size, 1);
      scope.destroy(); // a new session
      expect(shop.cart.id, isNot(first));
      expect(shop.cart.size, 0);
      expect(records, isEmpty, reason: 'no warning with a proxy');
    });

    test('the proxy breaks cycles and is dropped with the definition', () {
      final proxy = factory.getBean<Cart>();
      factory
        ..removeBeanDefinition('cart')
        ..registerBeanDefinition(
          BeanDefinition<Cart>(
            name: 'cart',
            scope: 'session',
            scopedProxy: CartProxy.new,
            dependencies: const [Dependency(Shop)],
            create: (r) {
              r.dependency<Shop>();
              return Cart();
            },
          ),
        );
      expect(factory.validateBeanGraph, returnsNormally);
      expect(factory.getBean<Cart>(), isNot(same(proxy)));
    });
  });

  group('scoped proxies of the interfaces', () {
    late SimpleMapScope scope;
    late DefaultListableBeanFactory factory;

    setUp(() {
      scope = SimpleMapScope();
      CountingBasket.calls = 0;
      factory = factoryWith([
        BeanDefinition<SessionBasket>(
          name: 'basket',
          types: const [Basket],
          scope: 'session',
          scopedProxy: BasketProxy.new,
          create: (_) => SessionBasket(),
        ),
        BeanDefinition<Checkout>(
          name: 'checkout',
          dependencies: const [Dependency(Basket)],
          create: (r) => Checkout(r.dependency<Basket>()),
        ),
      ])..registerScope('session', scope);
    });

    test('the proxy is found by the interfaces and reaches the current '
        'instance', () {
      factory.validateBeanGraph();
      final checkout = factory.getBean<Checkout>();
      expect(checkout.basket, isA<BasketProxy>());
      expect(factory.getBean<Basket>(), same(checkout.basket));
      checkout.basket.add('book');
      expect(checkout.basket.size, 1);
      scope.destroy(); // a new session
      expect(checkout.basket.size, 0);
    });

    test('the instance may be an AOP proxy of the interfaces, not the '
        'class', () {
      factory.addBeanPostProcessor(CountingProcessor());
      final basket = factory.getBean<Checkout>().basket..add('pen');
      expect(basket.size, 1);
      expect(CountingBasket.calls, 1);
    });

    test('a lookup or an injection point of the class fails, saying to '
        'inject the interfaces', () {
      const hint =
          "The bean 'basket' is a SessionBasket behind a scoped proxy of "
          'its interfaces (@Scope(proxyMode: ScopedProxyMode.interfaces)): '
          'inject it by Basket.';
      expect(
        () => factory.getBean<SessionBasket>(),
        throwsA(
          isA<NoSuchBeanDefinitionException>().having(
            (e) => e.message,
            'message',
            endsWith(hint),
          ),
        ),
      );
      factory.registerBeanDefinition(
        BeanDefinition<Shop>(
          name: 'byClass',
          dependencies: const [Dependency(SessionBasket)],
          create: (r) =>
              Shop(Cart()..items.add('${r.dependency<SessionBasket>()}')),
        ),
      );
      expect(
        factory.validateBeanGraph,
        throwsA(
          isA<UnsatisfiedDependencyException>().having(
            (e) => '$e',
            'text',
            allOf(contains("required by bean 'byClass'"), contains(hint)),
          ),
        ),
      );
    });
  });

  group('jakarta', () {
    test('Provider<T> injection points get the lazy provider', () {
      final factory = factoryWith([
        english(),
        BeanDefinition<Clocked>(
          name: 'clocked',
          create: (r) => Clocked(r.provider<Greeter>()),
        ),
      ]);
      expect(factory.getBean<Clocked>().greeter.get(), isA<English>());
    });

    BeanDefinition<ByName> byName(
      void Function(ByName bean, DependencyResolver r) inject, {
      List<Dependency> dependencies = const [],
    }) => BeanDefinition<ByName>(
      name: 'byName',
      dependencies: dependencies,
      create: (_) => ByName(),
      inject: inject,
    );

    test('@Resource injects by name, else by type for a default name', () {
      final factory = factoryWith([
        english(),
        french(),
        byName(
          (bean, r) => bean
            ..greeter = r.resource<Greeter>('french', fallbackToType: true)
            ..other = r.optionalResource<Greeter>('missing'),
          dependencies: const [
            Dependency.resource(Greeter, 'french', fallbackToType: true),
            Dependency.resource(Greeter, 'missing', optional: true),
          ],
        ),
      ])..validateBeanGraph();
      final bean = factory.getBean<ByName>();
      expect(bean.greeter, isA<French>());
      expect(bean.other, isNull);
      expect(factory.getDependentBeans('french'), ['byName']);

      final fallback = factoryWith([
        english(),
        byName(
          (bean, r) =>
              bean.greeter = r.resource<Greeter>('main', fallbackToType: true),
        ),
      ]);
      expect(fallback.getBean<ByName>().greeter, isA<English>());
    });

    test('@Resource with an explicit name fails without that bean', () {
      final factory = factoryWith([
        english(),
        byName(
          (bean, r) => bean.greeter = r.resource<Greeter>('main'),
          dependencies: const [Dependency.resource(Greeter, 'main')],
        ),
      ]);
      expect(
        factory.validateBeanGraph,
        throwsA(
          isA<UnsatisfiedDependencyException>()
              .having((e) => e.dependency, 'point', "@Resource Greeter 'main'")
              .having(
                (e) => e.cause,
                'cause',
                isA<NoSuchBeanDefinitionException>(),
              ),
        ),
      );
      expect(
        factory.getBean<ByName>,
        throwsA(isA<UnsatisfiedDependencyException>()),
      );
      final wrongType = factoryWith([
        BeanDefinition<Counter>(name: 'main', create: (_) => Counter()),
        byName((bean, r) => bean.greeter = r.resource<Greeter>('main')),
      ]);
      expect(
        wrongType.getBean<ByName>,
        throwsA(
          isA<UnsatisfiedDependencyException>().having(
            (e) => e.cause,
            'cause',
            isA<BeanNotOfRequiredTypeException>(),
          ),
        ),
      );
    });
  });
}
