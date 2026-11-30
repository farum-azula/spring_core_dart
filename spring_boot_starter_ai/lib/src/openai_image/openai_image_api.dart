import 'package:spring_boot_starter_ai/src/openai_image/openai_image_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's image generation (and every compatible server's), an HTTP
/// service client of the group `openai-image`: the generator writes its
/// calls. The path follows the base URL, which holds the version. The
/// starter's `OpenAiImageModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('openAiImageApi')`).
///
/// Spring AI (Java): the OpenAI SDK's `images().generate(...)`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OpenAiImageApi {
  /// `POST /images/generations`: the images of a prompt.
  @PostExchange('/images/generations')
  Future<OpenAiImagesResponse> generations(
    @RequestBody() OpenAiImageRequest request,
  );
}
