import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Messaging inside the application: the channel `inbox`, the template
/// that sends to it, and the handler of the controllers subscribed to it.
/// Text goes as it is, anything else as JSON.
@Configuration()
class MessagingConfiguration() {
  @Bean()
  ExecutorSubscribableChannel inbox() =>
      ExecutorSubscribableChannel(name: 'inbox');

  @Bean()
  MessageConverter messageConverter(ObjectMapper objectMapper) =>
      CompositeMessageConverter([
        const StringMessageConverter(),
        JsonMessageConverter(objectMapper),
      ]);

  @Bean()
  GenericMessagingTemplate messagingTemplate(
    ExecutorSubscribableChannel inbox,
    MessageConverter messageConverter,
  ) => GenericMessagingTemplate.forChannel(
    inbox,
    messageConverter: messageConverter,
  );

  @Bean()
  MethodMessageHandler messageHandler(
    ConfigurableListableBeanFactory beanFactory,
    ExecutorSubscribableChannel inbox,
    GenericMessagingTemplate messagingTemplate,
    List<MessageHandlerInterceptor> interceptors,
    Validator validator,
  ) {
    final messageHandler = MethodMessageHandler(
      beanFactory: beanFactory,
      registrations: const [
        MessageEndpointRegistration(
          MessageMapping('functions/unsupported'),
          FunctionEndpoint('the unsupported function', _unsupported),
        ),
      ],
      interceptors: interceptors,
      messagingTemplate: messagingTemplate,
      messageConverter: messagingTemplate.messageConverter,
      validator: validator,
    );
    inbox.subscribe(messageHandler);
    return messageHandler;
  }
}

Never _unsupported(GenericMessage<Object?> message) =>
    throw UnsupportedError('no drafts');
