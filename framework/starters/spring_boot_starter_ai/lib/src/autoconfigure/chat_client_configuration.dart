import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/chat_client_properties.dart';
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_customizer.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_advisor.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';

/// The `ChatClient` beans: the configurer of the application's
/// customizers, and a new `ChatClientBuilder` on the main `ChatModel` for
/// each injection.
///
/// With several models, the main one is the `@Primary` one; without it a
/// builder cannot be made (an error naming the models), and the clients
/// are built with the configurer for a `@Qualifier` model. Without any
/// chat model an application of embeddings or an MCP server alone
/// starts; one that injects a builder fails to start, saying what to set
/// (Spring AI's prototype fails where it is injected too).
///
/// The tool loop of each builder is the [ToolCallingAdvisor] bean, on
/// the context's `ToolCallingManager`; with
/// `spring.ai.chat.client.tool-calling.enabled: false` a client runs no
/// tools itself.
///
/// Each client's calls and advisors are observed in the context's
/// `ObservationRegistry`, named by the application's
/// `ChatClientObservationConvention` and `AdvisorObservationConvention`
/// beans when it has them.
///
/// Spring AI (Java): `ChatClientAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.client.enabled',
  havingValue: 'true',
  matchIfMissing: true,
)
class ChatClientConfiguration {
  /// The configurer of every `ChatClientBuilderCustomizer` bean.
  @Bean()
  @ConditionalOnMissingBean()
  ChatClientBuilderConfigurer chatClientBuilderConfigurer(
    List<ChatClientBuilderCustomizer>? customizers,
  ) => ChatClientBuilderConfigurer(customizers ?? const []);

  /// The tool loop of the builders, on the context's manager, asking the
  /// application's `ToolExecutionEligibilityChecker` bean (if any) which
  /// answers it runs.
  ///
  /// Spring AI (Java): `ChatClientAutoConfiguration.toolCallingAdvisorBuilder`.
  @Bean()
  @ConditionalOnMissingBean()
  ToolCallingAdvisor toolCallingAdvisor(
    ToolCallingManager manager,
    ChatClientProperties properties,
    ToolExecutionEligibilityChecker? eligibilityChecker,
  ) => ToolCallingAdvisor(
    manager: manager,
    order: properties.toolCalling.advisorOrder,
    eligibilityChecker:
        eligibilityChecker ?? const DefaultToolExecutionEligibilityChecker(),
  );

  /// A builder on the main chat model, new for each injection, its calls
  /// observed in [observationRegistry]; without a chat model, injecting
  /// one fails.
  @Bean()
  @Scope(ScopeType.prototype)
  @ConditionalOnMissingBean()
  ChatClientBuilder chatClientBuilder(
    ChatClientBuilderConfigurer configurer,
    ChatModel? chatModel,
    ObjectMapper objectMapper,
    ChatClientProperties properties,
    ToolCallingAdvisor toolCallingAdvisor,
    ObservationRegistry? observationRegistry,
    ChatClientObservationConvention? chatClientObservationConvention,
    AdvisorObservationConvention? advisorObservationConvention,
  ) => configurer.configure(
    ChatClient.builder(
          chatModel ??
              (throw StateError(
                'No ChatModel bean for the ChatClientBuilder: name a provider '
                'in spring.ai.model.chat (such as anthropic), or define a '
                'ChatModel bean',
              )),
          observationRegistry: observationRegistry,
          chatClientObservationConvention: chatClientObservationConvention,
          advisorObservationConvention: advisorObservationConvention,
        )
        .objectMapper(objectMapper)
        .toolCallingAdvisor(
          properties.toolCalling.enabled ? toolCallingAdvisor : null,
        ),
  );
}
