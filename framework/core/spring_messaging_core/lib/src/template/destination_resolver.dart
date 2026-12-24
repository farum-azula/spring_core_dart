import 'package:spring_messaging_core/src/channel/message_channel.dart';

/// Finds the channel of a destination's name.
///
/// Spring (Java): `org.springframework.messaging.core.DestinationResolver`,
/// which is generic in what a destination is; here it is a channel.
abstract interface class DestinationResolver() {
  /// The channel [name] names; a `DestinationResolutionException` when it
  /// names none.
  MessageChannel resolveDestination(String name);
}
