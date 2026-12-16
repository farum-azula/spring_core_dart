import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/tokenizer/bert_base_uncased/bert_base_uncased.spring.dart';

/// The module of the `bert_base_uncased` tokenizer, scanned in this
/// folder: in the build only when `spring.ai.tokenizer.encoding` is
/// `bert_base_uncased`.
@ComponentScan()
final BeanModule bertBaseUncasedTokenizerBeans = $bertBaseUncasedTokenizerBeans;
