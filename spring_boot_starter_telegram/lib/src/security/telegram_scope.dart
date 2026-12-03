import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_security_core/spring_security_core.dart';

const _source = 'package:spring_boot_starter_telegram#TelegramScope';

/// The scopes of the Telegram starter.
abstract final class TelegramScopes {
  /// The update being handled: a bean of this scope is made once per
  /// update and ended with it. Outside an update it is an error that
  /// says so.
  static const String update = 'telegramUpdate';
}

/// The [TelegramScopes.update] scope: the beans of the update handled in
/// the current zone (`BotContext.current`).
///
/// Spring (Java): what `RequestScope` is to a web request.
final class TelegramUpdateScope implements CustomScope {
  /// The scope.
  const TelegramUpdateScope();

  SimpleMapScope get _current =>
      BotContext.current?.scopedBeans ??
      (throw StateError(
        'No Telegram update is handled here: a bean of the '
        "'${TelegramScopes.update}' scope (TelegramUser) exists only "
        'while an update is handled',
      ));

  @override
  Object get(String name, Object Function() objectFactory) =>
      _current.get(name, objectFactory);

  @override
  Object? remove(String name) => _current.remove(name);

  @override
  void registerDestructionCallback(String name, void Function() callback) =>
      _current.registerDestructionCallback(name, callback);

  @override
  String? get conversationId => TelegramScopes.update;
}

/// Registers the [TelegramScopes.update] scope before any bean is made.
final class TelegramScopeRegistrar implements BeanFactoryPostProcessor {
  /// The registrar.
  const TelegramScopeRegistrar();

  @override
  void postProcessBeanFactory(ConfigurableListableBeanFactory beanFactory) =>
      beanFactory.registerScope(
        TelegramScopes.update,
        const TelegramUpdateScope(),
      );
}

/// The sender of the update being handled: the principal of the update's
/// authentication when it is a [TelegramUser], else the sender.
///
/// Throws a [StateError] outside an update, or for an update without a
/// sender (a channel post).
TelegramUser currentTelegramUser() {
  final context =
      BotContext.current ??
      (throw StateError('No Telegram update is handled here'));
  if (SecurityContextHolder.getContext().authentication?.principal
      case final TelegramUser user) {
    return user;
  }
  final from =
      context.from ??
      (throw StateError(
        'The update ${context.update.updateId} has no sender (a channel '
        'post): there is no TelegramUser',
      ));
  return TelegramUser.of(from);
}

/// The scope's registrar, and the `telegramUser` bean: the sender of the
/// update being handled ([currentTelegramUser]), in the
/// [TelegramScopes.update] scope behind a proxy, so a singleton gets it
/// in its constructor and reads the current one on every use (as through
/// an `ObjectProvider<TelegramUser>` or a `@Lookup` method).
final List<BeanDefinition<Object>> telegramScopeBeans = [
  BeanDefinition<TelegramScopeRegistrar>(
    name: 'telegramScopeRegistrar',
    types: const [TelegramScopeRegistrar, BeanFactoryPostProcessor],
    source: _source,
    create: (_) => const TelegramScopeRegistrar(),
  ),
  BeanDefinition<TelegramUser>(
    name: 'telegramUser',
    scope: TelegramScopes.update,
    source: _source,
    create: (_) => currentTelegramUser(),
    scopedProxy: _CurrentTelegramUser.new,
  ),
];

// What is injected for the `telegramUser` bean: every read asks the
// update's scope for its user.
final class _CurrentTelegramUser implements TelegramUser {
  _CurrentTelegramUser(this._target);

  final TelegramUser Function() _target;

  @override
  int get id => _target().id;

  @override
  String get firstName => _target().firstName;

  @override
  String? get lastName => _target().lastName;

  @override
  String? get username => _target().username;

  @override
  String? get languageCode => _target().languageCode;

  @override
  bool get isPremium => _target().isPremium;

  @override
  bool get isBot => _target().isBot;

  @override
  String get name => _target().name;

  @override
  bool operator ==(Object other) => _target() == other;

  @override
  int get hashCode => _target().hashCode;

  @override
  String toString() => _target().toString();
}
