import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/token_encoding.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// The `Tokenizer` and the `TokenCountEstimator` of OpenAI's `o200k_base`
/// encoding, when `spring.ai.tokenizer.encoding` is `o200k_base`; an
/// application's own beans of those types replace them.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.tokenizer.encoding',
  havingValue: 'o200k_base',
)
class O200kTokenizerConfiguration {
  /// The encoding.
  @Bean()
  @ConditionalOnMissingBean()
  Tokenizer tokenizer() => TokenEncoding.o200kBase;

  /// The estimator counting with the [Tokenizer] bean.
  @Bean()
  @ConditionalOnMissingBean()
  TokenCountEstimator tokenCountEstimator(Tokenizer tokenizer) =>
      TokenizerTokenCountEstimator(tokenizer);
}
