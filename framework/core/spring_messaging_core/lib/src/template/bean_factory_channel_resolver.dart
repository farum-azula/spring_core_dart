import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/channel/message_channel.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';
import 'package:spring_messaging_core/src/template/destination_resolver.dart';

/// The channel beans of a container, by their names.
///
/// Spring (Java): `BeanFactoryMessageChannelDestinationResolver`.
final class const BeanFactoryChannelResolver(
  /// Where the channels are beans.
  final BeanFactory beanFactory,
) implements DestinationResolver {
  @override
  MessageChannel resolveDestination(String name) {
    final Object bean;
    try {
      bean = beanFactory.getBeanByName(name);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        DestinationResolutionException(
          'No channel bean named "$name"',
          cause: error,
        ),
        stackTrace,
      );
    }
    if (bean is! MessageChannel) {
      throw DestinationResolutionException(
        'The bean "$name" (${bean.runtimeType}) is not a MessageChannel',
      );
    }
    return bean;
  }
}
