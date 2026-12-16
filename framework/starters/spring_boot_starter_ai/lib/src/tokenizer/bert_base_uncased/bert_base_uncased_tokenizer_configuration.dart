import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/token_encoding.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// The `Tokenizer` and the `TokenCountEstimator` of BERT's uncased
/// WordPiece encoding (gte-small's, the Supabase Edge Runtime's embedding
/// model), when `spring.ai.tokenizer.encoding` is `bert_base_uncased`; an
/// application's own beans of those types replace them.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.tokenizer.encoding',
  havingValue: 'bert_base_uncased',
)
class BertBaseUncasedTokenizerConfiguration {
  /// The encoding.
  @Bean()
  @ConditionalOnMissingBean()
  Tokenizer tokenizer() => TokenEncoding.bertBaseUncased;

  /// The estimator counting with the [Tokenizer] bean.
  @Bean()
  @ConditionalOnMissingBean()
  TokenCountEstimator tokenCountEstimator(Tokenizer tokenizer) =>
      TokenizerTokenCountEstimator(tokenizer);
}
