import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/token_encoding.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// The `Tokenizer` and the `TokenCountEstimator` of OpenAI's `cl100k_base`
/// encoding, when `spring.ai.tokenizer.encoding` is `cl100k_base`; an
/// application's own beans of those types replace them.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.tokenizer.encoding',
  havingValue: 'cl100k_base',
)
class Cl100kTokenizerConfiguration {
  /// The encoding.
  @Bean()
  @ConditionalOnMissingBean()
  Tokenizer tokenizer() => TokenEncoding.cl100kBase;

  /// The estimator counting with the [Tokenizer] bean.
  @Bean()
  @ConditionalOnMissingBean()
  TokenCountEstimator tokenCountEstimator(Tokenizer tokenizer) =>
      TokenizerTokenCountEstimator(tokenizer);
}
