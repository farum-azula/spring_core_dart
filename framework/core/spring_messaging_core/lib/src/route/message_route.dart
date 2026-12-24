import 'dart:async';

import 'package:spring_messaging_core/src/message/generic_message.dart';

/// What a mapping became: the messages it takes.
///
/// Spring (Java): the condition of a mapping, `MessageCondition`
/// (`DestinationPatternsMessageCondition`); its `compareTo` is [order]
/// and [specificity] here, known at start, so the routes are sorted once
/// and the first that takes a message is the best.
abstract interface class MessageRoute() {
  /// Which kinds of routes are asked first: the lower, the earlier.
  int get order;

  /// Within a kind, the more specific route is asked first.
  int get specificity;

  /// Two routes with equal keys take the same messages, which stops the
  /// start. A key begins with the kind of its route and names no
  /// variable (`destination notes/{}`): it equals none of another kind,
  /// and `notes/{id}` is `notes/{note}` to it.
  Object get ambiguityKey;

  /// The route as logs and errors name it:
  /// `@MessageMapping('notes/{id}')`.
  String get description;

  /// The routing keys of the messages it may take, so that it is never
  /// asked about the others (a route of one destination: the
  /// destination); `null`: any message. The keys are those the
  /// `routingKeyOf` of its `MethodMessageHandler` gives the messages.
  Set<Object>? get routingKeys;

  /// The destination variables of [message] when it is this route's,
  /// else `null`; a route that has to ask something outside (who
  /// administers a chat) answers with a `Future`.
  FutureOr<Map<String, String>?> match(GenericMessage<Object?> message);
}
