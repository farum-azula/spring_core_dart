import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/autoconfigure/autoconfigure.spring.dart';

/// The starter's beans of every build, scanned in this folder: the
/// `ChatClient` beans, the tools' beans, the retries of the model calls,
/// the token usage metric (with an `AiMeterRegistry` bean) and the
/// start-up check of the AI keys of a client application.
@ComponentScan()
final BeanModule aiBeans = $aiBeans;
