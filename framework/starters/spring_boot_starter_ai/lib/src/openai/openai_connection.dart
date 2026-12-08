import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The service the API of an OpenAI model is on: OpenAI's (or a
/// compatible server's), Microsoft Foundry's (Azure OpenAI) or GitHub
/// Models'.
///
/// Spring AI (Java): `OpenAiSetup.ModelProvider`.
enum OpenAiModelProvider {
  /// OpenAI, or a compatible server: the key sent as `Authorization:
  /// Bearer`, `OPENAI_API_KEY` when none is set and the base URL is
  /// OpenAI's (`https://api.openai.com`).
  openAi(['OPENAI_API_KEY'], ['api.openai.com']),

  /// Microsoft Foundry (Azure OpenAI): the key sent as `api-key`,
  /// `MICROSOFT_FOUNDRY_API_KEY` when none is set and the base URL is
  /// Azure's (`https://<resource>.openai.azure.com` or
  /// `.cognitiveservices.azure.com`), the API version as the query
  /// parameter `api-version`.
  microsoftFoundry(
    ['MICROSOFT_FOUNDRY_API_KEY'],
    ['.openai.azure.com', '.cognitiveservices.azure.com'],
  ),

  /// GitHub Models (`https://models.github.ai/inference`): the key sent as
  /// `Authorization: Bearer`, `GITHUB_TOKEN` when none is set.
  gitHubModels(['GITHUB_TOKEN'], ['models.github.ai']);

  OpenAiModelProvider(this.keyVariables, this.keyHosts);

  /// The environment variables the key is read from when none is set, in
  /// order.
  final List<String> keyVariables;

  /// The provider's own hosts (`.domain` for its subdomains): the key of
  /// [keyVariables] goes to a base URL on one of them only.
  final List<String> keyHosts;

  /// The provider forced by [microsoftFoundry] or [gitHubModels], else
  /// the one of [baseUrl] (a host of `openai.azure.com` or
  /// `cognitiveservices.azure.com`, GitHub Models' address), else
  /// Microsoft Foundry for a [deploymentName] or a [serviceVersion], else
  /// OpenAI.
  ///
  /// Spring AI (Java): `OpenAiSetup.detectModelProvider`.
  static OpenAiModelProvider detect({
    bool microsoftFoundry = false,
    bool gitHubModels = false,
    String? baseUrl,
    String? deploymentName,
    String? serviceVersion,
  }) {
    if (microsoftFoundry) {
      return OpenAiModelProvider.microsoftFoundry;
    }
    if (gitHubModels) {
      return OpenAiModelProvider.gitHubModels;
    }
    if (baseUrl != null) {
      final url = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      if (url.endsWith('openai.azure.com') ||
          url.endsWith('cognitiveservices.azure.com')) {
        return OpenAiModelProvider.microsoftFoundry;
      }
      if (baseUrl.startsWith(OpenAiConnection.gitHubModelsBaseUrl)) {
        return OpenAiModelProvider.gitHubModels;
      }
    }
    if (deploymentName != null || serviceVersion != null) {
      return OpenAiModelProvider.microsoftFoundry;
    }
    return OpenAiModelProvider.openAi;
  }
}

/// Where one of OpenAI's models calls (the API of OpenAI, of a compatible
/// server, of Microsoft Foundry or of GitHub Models) and as whom: its own
/// `base-url`, `api-key`, `organization-id`, `project-id`, `timeout`,
/// `custom-headers`, `microsoft-foundry`, `git-hub-models`,
/// `microsoft-deployment-name` and `microsoft-foundry-service-version`,
/// else those of `spring.ai.openai.*` (the base URL and the key of the
/// application's `OpenAiConnectionDetails` bean instead, when it has
/// one), else OpenAI's API (or the address
/// of the environment variable `AZURE_OPENAI_BASE_URL`, else
/// `OPENAI_BASE_URL`), the key of the [provider]'s variables
/// (`OPENAI_API_KEY`, `MICROSOFT_FOUNDRY_API_KEY`, `GITHUB_TOKEN`) and a
/// timeout of 60 seconds.
///
/// On Microsoft Foundry the key is sent as `api-key` and the calls go to
/// the deployment's path (`/openai/deployments/<deployment>`, the
/// deployment `microsoft-deployment-name`, else the model; `/openai` for
/// the Responses API, whose deployment is the request's model) with the
/// query parameter `api-version`, unless the base URL ends with
/// `/openai/v1` (Foundry's v1 API: the path as OpenAI's, the deployment
/// the request's model, `api-version` only when set). Azure's `TokenCredential`
/// (Microsoft Entra ID) is not supported: a key of the properties or of
/// the variables, or the application's `openAiApiKey` bean.
///
/// Each model's module (chat, embedding, image, transcription, speech,
/// moderation, decision) is an HTTP service group of its own, set from
/// this connection.
///
/// Spring AI (Java): `OpenAiAutoConfigurationUtil.resolveCommonProperties`
/// (a model's base URL, organization and deployment when they have text,
/// its key when set, even blank, its service version when set, Microsoft
/// Foundry or GitHub Models when it or the common properties say so, else
/// the common ones) and `OpenAiSetup` (the environment variables, the
/// provider and its base URL; `max-retries` is `spring.ai.retry.*` here).
final class OpenAiConnection {
  /// The connection to [baseUrl] with these headers.
  const OpenAiConnection({
    this.baseUrl = defaultBaseUrl,
    this.apiKey,
    this.organizationId,
    this.projectId,
    this.timeout = defaultTimeout,
    this.customHeaders = const {},
    this.provider = OpenAiModelProvider.openAi,
    this.deploymentName,
    this.serviceVersion,
    this.model,
    this.deploymentInPath = true,
  });

  /// The connection of a model's own settings, each one not set taken
  /// from `spring.ai.openai.*` of [environment] (the base URL and the key
  /// from [details] instead, when the application has them), then from
  /// the environment variables `AZURE_OPENAI_BASE_URL`, `OPENAI_BASE_URL`
  /// and those of the provider's key. [model] is the model's, the
  /// deployment of Microsoft Foundry when [deploymentName] is not set;
  /// [deploymentInPath] is `false` for an API whose path holds no
  /// deployment (the Responses API's). An [ArgumentError] when Microsoft
  /// Foundry has no base URL, or on a deployment's path neither a
  /// deployment nor a model.
  ///
  /// Spring AI (Java): `OpenAiAutoConfigurationUtil.resolveCommonProperties`
  /// with its `OpenAiConnectionDetails`.
  factory OpenAiConnection.resolve(
    Environment environment, {
    OpenAiConnectionDetails? details,
    String? baseUrl,
    String? apiKey,
    String? organizationId,
    String? projectId,
    Duration? timeout,
    Map<String, String>? customHeaders,
    bool microsoftFoundry = false,
    bool gitHubModels = false,
    String? deploymentName,
    String? serviceVersion,
    String? model,
    bool deploymentInPath = true,
  }) {
    String? common(String name) => environment.getProperty('$prefix.$name');
    final configuredUrl =
        _text(baseUrl) ??
        (details != null
            ? _text(details.baseUrl)
            : _text(common('base-url'))) ??
        _text(environment.getProperty('AZURE_OPENAI_BASE_URL')) ??
        _text(environment.getProperty('OPENAI_BASE_URL'));
    final deployment =
        _text(deploymentName) ?? _text(common('microsoft-deployment-name'));
    final version =
        _text(serviceVersion) ??
        _text(common('microsoft-foundry-service-version'));
    final provider = OpenAiModelProvider.detect(
      microsoftFoundry:
          microsoftFoundry || _flag(environment, '$prefix.microsoft-foundry'),
      gitHubModels:
          gitHubModels || _flag(environment, '$prefix.git-hub-models'),
      baseUrl: configuredUrl,
      deploymentName: deployment,
      serviceVersion: version,
    );
    final resolvedUrl = _baseUrlOf(provider, configuredUrl);
    final connection = OpenAiConnection(
      baseUrl: resolvedUrl,
      apiKey:
          apiKey ??
          (details != null ? details.apiKey : common('api-key')) ??
          ApiKeys.fromEnvironment(
            environment,
            provider.keyVariables,
            baseUrl: resolvedUrl,
            hosts: provider.keyHosts,
          ),
      organizationId: _text(organizationId) ?? _text(common('organization-id')),
      projectId: _text(projectId) ?? _text(common('project-id')),
      timeout:
          timeout ??
          _bind(environment, '$prefix.timeout', const ClassType<Duration>()) ??
          defaultTimeout,
      customHeaders: customHeaders != null && customHeaders.isNotEmpty
          ? customHeaders
          : _bind(
                  environment,
                  '$prefix.custom-headers',
                  const MapType<String, String>(
                    ClassType<String>(),
                    ClassType<String>(),
                  ),
                ) ??
                const {},
      provider: provider,
      deploymentName: deployment,
      serviceVersion: version,
      model: _text(model),
      deploymentInPath: deploymentInPath,
    );
    if (connection.onDeploymentPath &&
        deploymentInPath &&
        connection.deployment == null) {
      throw ArgumentError(
        'Microsoft Foundry needs a deployment on ${connection.baseUrl}: set '
        'microsoft-deployment-name or the model (or a base URL ending with '
        '/openai/v1)',
      );
    }
    return connection;
  }

  /// The connection of the model whose settings are under [modelPrefix]
  /// (`spring.ai.openai.chat`, `spring.ai.openai.responses`), each one
  /// not set taken as [OpenAiConnection.resolve] does; its model is
  /// `<modelPrefix>.model`, else `spring.ai.openai.model`.
  factory OpenAiConnection.ofModel(
    Environment environment,
    String modelPrefix, {
    OpenAiConnectionDetails? details,
    bool deploymentInPath = true,
  }) => OpenAiConnection.resolve(
    environment,
    details: details,
    baseUrl: environment.getProperty('$modelPrefix.base-url'),
    apiKey: environment.getProperty('$modelPrefix.api-key'),
    organizationId: environment.getProperty('$modelPrefix.organization-id'),
    projectId: environment.getProperty('$modelPrefix.project-id'),
    timeout: _bind(
      environment,
      '$modelPrefix.timeout',
      const ClassType<Duration>(),
    ),
    customHeaders: _bind(
      environment,
      '$modelPrefix.custom-headers',
      const MapType<String, String>(
        ClassType<String>(),
        ClassType<String>(),
      ),
    ),
    microsoftFoundry: _flag(environment, '$modelPrefix.microsoft-foundry'),
    gitHubModels: _flag(environment, '$modelPrefix.git-hub-models'),
    deploymentName: environment.getProperty(
      '$modelPrefix.microsoft-deployment-name',
    ),
    serviceVersion: environment.getProperty(
      '$modelPrefix.microsoft-foundry-service-version',
    ),
    model:
        _text(environment.getProperty('$modelPrefix.model')) ??
        environment.getProperty('$prefix.model'),
    deploymentInPath: deploymentInPath,
  );

  /// How long a call waits for the server without a byte, unless set.
  ///
  /// Spring AI (Java): `AbstractOpenAiProperties.DEFAULT_TIMEOUT`.
  static const defaultTimeout = Duration(seconds: 60);

  /// The API version asked of a Microsoft Foundry deployment unless set:
  /// Azure OpenAI's latest stable version of the inference API.
  static const defaultServiceVersion = '2024-10-21';

  /// The API version asked of Microsoft Foundry's Responses API (not on
  /// `/openai/v1`) unless set: the first that has it.
  static const defaultResponsesServiceVersion = '2025-04-01-preview';

  /// GitHub Models' API.
  ///
  /// Spring AI (Java): `OpenAiSetup.GITHUB_MODELS_URL`.
  static const gitHubModelsBaseUrl = 'https://models.github.ai/inference';

  static T? _bind<T>(Environment environment, String name, TypeInfo<T> type) {
    if (environment is! ConfigurableEnvironment) {
      return null;
    }
    final result = Binder.get(environment).bind(name, type);
    return result.isBound ? result.orElseThrow(() => StateError(name)) : null;
  }

  static bool _flag(Environment environment, String name) =>
      environment.getProperty(name)?.trim().toLowerCase() == 'true';

  // The base URL of [provider]: OpenAI's unless one is set; GitHub Models'
  // unless one of it (an organization's) is set; Microsoft Foundry's, which
  // must be set, without a last `/` or `?`.
  //
  // Spring AI (Java): `OpenAiSetup.calculateBaseUrl`.
  static String _baseUrlOf(OpenAiModelProvider provider, String? baseUrl) =>
      switch (provider) {
        OpenAiModelProvider.openAi => baseUrl ?? defaultBaseUrl,
        OpenAiModelProvider.gitHubModels =>
          baseUrl != null && baseUrl.startsWith(gitHubModelsBaseUrl)
              ? baseUrl
              : gitHubModelsBaseUrl,
        OpenAiModelProvider.microsoftFoundry => switch (baseUrl) {
          null => throw ArgumentError(
            'Base URL must be provided for Microsoft Foundry: set '
            'spring.ai.openai.base-url (https://<resource>.openai.azure.com) '
            'or AZURE_OPENAI_BASE_URL',
          ),
          final url when url.endsWith('/') || url.endsWith('?') =>
            url.substring(0, url.length - 1),
          final url => url,
        },
      };

  /// The prefix of the settings every OpenAI model shares.
  static const prefix = 'spring.ai.openai';

  /// OpenAI's API, with its version.
  static const defaultBaseUrl = 'https://api.openai.com/v1';

  /// What whoever has a client application with an OpenAI key can do.
  static const keyConsequence =
      "whoever has the app can call OpenAI's API (or the compatible "
      "server's) on your account: every request is billed to you, and the "
      "project's files, stored responses, vector stores and fine-tuned "
      'models can be read, changed and deleted';

  /// Where the API is, with its version (Microsoft Foundry's endpoint,
  /// without the deployment's path).
  final String baseUrl;

  /// The key, sent as `Authorization: Bearer` (as `api-key` on Microsoft
  /// Foundry); blank sends none.
  final String? apiKey;

  /// The organization, sent as `OpenAI-Organization`.
  final String? organizationId;

  /// The project, sent as `OpenAI-Project`.
  final String? projectId;

  /// How long a call waits for the server without a byte.
  final Duration timeout;

  /// Headers sent with every call.
  final Map<String, String> customHeaders;

  /// The service the API is on.
  final OpenAiModelProvider provider;

  /// The Microsoft Foundry deployment set (`microsoft-deployment-name`),
  /// which the model sends as its model; `null` when not set.
  final String? deploymentName;

  /// The Microsoft Foundry API version set
  /// (`microsoft-foundry-service-version`); `null` when not set.
  final String? serviceVersion;

  /// The model's model, the deployment when [deploymentName] is not set.
  final String? model;

  /// Whether the API's paths are a deployment's on Microsoft Foundry:
  /// every one but the Responses API's.
  final bool deploymentInPath;

  /// The Microsoft Foundry deployment the calls go to: [deploymentName],
  /// else [model].
  String? get deployment => deploymentName ?? model;

  /// Whether the calls go to a Microsoft Foundry deployment's path: on
  /// Microsoft Foundry, unless the base URL ends with `/openai/v1`.
  ///
  /// Spring AI (Java): `OpenAiSetup.resolveAzureUrlPathMode` (`LEGACY`).
  bool get onDeploymentPath =>
      provider == OpenAiModelProvider.microsoftFoundry &&
      !baseUrl.trim().endsWith('/openai/v1');

  /// The base URL of the clients: [baseUrl], with the deployment's path on
  /// [onDeploymentPath] (`/openai` without [deploymentInPath]).
  String get clientBaseUrl => switch ((onDeploymentPath, deploymentInPath)) {
    (false, _) => baseUrl,
    (true, false) => '$baseUrl/openai',
    (true, true) =>
      '$baseUrl/openai/deployments/${Uri.encodeComponent(deployment!)}',
  };

  /// The `api-version` of each call: on Microsoft Foundry
  /// [serviceVersion], else on a deployment's path [defaultServiceVersion]
  /// ([defaultResponsesServiceVersion] without [deploymentInPath]); `null`
  /// for none.
  String? get apiVersion => switch (provider) {
    OpenAiModelProvider.microsoftFoundry =>
      serviceVersion ??
          (!onDeploymentPath
              ? null
              : deploymentInPath
              ? defaultServiceVersion
              : defaultResponsesServiceVersion),
    _ => null,
  };

  /// Sets the clients of [group] to this connection, their errors
  /// turned into Spring AI's exceptions by [errorHandler] (Spring AI's
  /// default handler when `null`).
  /// [apiKey], the application's `openAiApiKey` bean, replaces the key of
  /// the properties, asked for on each request.
  RestClientHttpServiceGroupConfigurer groupConfigurer(
    String group,
    AiResponseErrorHandler? errorHandler, [
    ApiKey? apiKey,
  ]) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName([group]).forEachClient((_, builder) {
      (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
        builder,
      );
      builder.baseUrl(clientBaseUrl);
      if (provider == OpenAiModelProvider.microsoftFoundry) {
        ApiKeys.applyTo(
          builder,
          apiKey,
          _text(this.apiKey),
          header: 'api-key',
          prefix: '',
        );
      } else {
        ApiKeys.applyTo(builder, apiKey, _text(this.apiKey));
      }
      if (apiVersion case final version?) {
        builder
          ..apiVersionInserter(ApiVersionInserter.useQueryParam('api-version'))
          ..defaultApiVersion(version);
      }
      if (organizationId case final organization?) {
        builder.defaultHeader('openai-organization', organization);
      }
      if (projectId case final project?) {
        builder.defaultHeader('openai-project', project);
      }
      for (final MapEntry(:key, :value) in customHeaders.entries) {
        builder.defaultHeader(key, value);
      }
      builder.readTimeout(timeout);
    }),
  );

  /// The key properties a model reads, its own ([property] set to
  /// [ownKey]) and the shared `spring.ai.openai.api-key`, warned about in
  /// a client application.
  static AiApiKeyContributor apiKeys(
    String property,
    String? ownKey,
    Environment environment,
  ) => AiApiKeyContributor.of([
    AiApiKey(property, ownKey, consequence: keyConsequence),
    AiApiKey(
      '$prefix.api-key',
      environment.getProperty('$prefix.api-key'),
      consequence: keyConsequence,
    ),
  ]);

  /// The base URL's host, which the transport denies unless allowed.
  AllowedAddressesContributor addresses() =>
      AllowedAddressesContributor.of([baseUrl]);

  static String? _text(String? value) =>
      value == null || value.trim().isEmpty ? null : value;
}
