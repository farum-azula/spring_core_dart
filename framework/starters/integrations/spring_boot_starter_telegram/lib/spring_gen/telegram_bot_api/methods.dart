// Written by tool/telegram_bot_api.dart: do not edit.

part of 'telegram_bot_api.dart';

/// Use this method to receive incoming updates using long polling (wiki).
/// Returns an Array of Update objects.
///
/// Notes1. This method will not work if an outgoing webhook is set up.2. In
/// order to avoid getting duplicate updates, recalculate offset after each
/// server response.
final class GetUpdates implements BotApiMethod<List<Update>> {
  /// The call of `getUpdates` with its parameters.
  const GetUpdates({
    this.offset,
    this.limit,
    this.timeout,
    this.allowedUpdates,
  });

  /// Identifier of the first update to be returned. Must be greater by one than
  /// the highest among the identifiers of previously received updates. By
  /// default, updates starting with the earliest unconfirmed update are
  /// returned. An update is considered confirmed as soon as getUpdates is
  /// called with an offset higher than its update_id. The negative offset can
  /// be specified to retrieve updates starting from -offset update from the end
  /// of the updates queue. All previous updates will be forgotten.
  final int? offset;

  /// Limits the number of updates to be retrieved. Values between 1-100 are
  /// accepted. Defaults to 100.
  final int? limit;

  /// Timeout in seconds for long polling. Defaults to 0, i.e. usual short
  /// polling. Should be positive; short polling should be used for testing
  /// purposes only.
  final int? timeout;

  /// A JSON-serialized list of the update types you want your bot to receive.
  /// For example, specify \["message", "edited_channel_post",
  /// "callback_query"\] to only receive updates of these types. See Update for
  /// a complete list of available update types. Specify an empty list to
  /// receive all update types except chat_member, message_reaction, and
  /// message_reaction_count (default). If not specified, the previous setting
  /// will be used.Please note that this parameter doesn't affect updates
  /// created before the call to getUpdates, so unwanted updates may be received
  /// for a short period of time.
  final List<String>? allowedUpdates;

  @override
  String get methodName => 'getUpdates';

  @override
  Map<String, Object?> parameters() => {
    'offset': ?offset,
    'limit': ?limit,
    'timeout': ?timeout,
    'allowed_updates': ?allowedUpdates,
  };

  @override
  List<Update> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      Update.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to specify a URL and receive incoming updates via an
/// outgoing webhook. Whenever there is an update for the bot, we will send an
/// HTTPS POST request to the specified URL, containing a JSON-serialized
/// Update. In case of an unsuccessful request (a request with response HTTP
/// status code different from 2XY), we will repeat the request and give up
/// after a reasonable number of attempts. Returns True on success.
///
/// If you'd like to make sure that the webhook was set by you, you can specify
/// secret data in the parameter secret_token. If specified, the request will
/// contain a header “X-Telegram-Bot-Api-Secret-Token” with the secret token as
/// content.
///
/// Notes1. You will not be able to receive updates using getUpdates for as long
/// as an outgoing webhook is set up.2. To use a self-signed certificate, you
/// need to upload your public key certificate using the certificate parameter.
/// Please upload it as InputFile; sending a String will not work.3. Ports
/// currently supported for webhooks: 443, 80, 88, 8443. If you're having any
/// trouble setting up webhooks, please check out this amazing guide to
/// webhooks.
final class SetWebhook implements BotApiMethod<bool> {
  /// The call of `setWebhook` with its parameters.
  const SetWebhook({
    required this.url,
    this.certificate,
    this.ipAddress,
    this.maxConnections,
    this.allowedUpdates,
    this.dropPendingUpdates,
    this.secretToken,
  });

  /// HTTPS URL to send updates to. Use an empty string to remove webhook
  /// integration.
  final String url;

  /// Upload your public key certificate so that the root certificate in use can
  /// be checked. See our self-signed guide for details.
  final InputFile? certificate;

  /// The fixed IP address which will be used to send webhook requests instead
  /// of the IP address resolved through DNS
  final String? ipAddress;

  /// The maximum allowed number of simultaneous HTTPS connections to the
  /// webhook for update delivery, 1-100. Defaults to 40. Use lower values to
  /// limit the load on your bot's server, and higher values to increase your
  /// bot's throughput.
  final int? maxConnections;

  /// A JSON-serialized list of the update types you want your bot to receive.
  /// For example, specify \["message", "edited_channel_post",
  /// "callback_query"\] to only receive updates of these types. See Update for
  /// a complete list of available update types. Specify an empty list to
  /// receive all update types except chat_member, message_reaction, and
  /// message_reaction_count (default). If not specified, the previous setting
  /// will be used.Please note that this parameter doesn't affect updates
  /// created before the call to setWebhook, so unwanted updates may be received
  /// for a short period of time.
  final List<String>? allowedUpdates;

  /// Pass True to drop all pending updates
  final bool? dropPendingUpdates;

  /// A secret token to be sent in a header “X-Telegram-Bot-Api-Secret-Token” in
  /// every webhook request, 1-256 characters. Only characters A-Z, a-z, 0-9, _
  /// and - are allowed. The header is useful to ensure that the request comes
  /// from a webhook set by you.
  final String? secretToken;

  @override
  String get methodName => 'setWebhook';

  @override
  Map<String, Object?> parameters() => {
    'url': url,
    'certificate': ?certificate,
    'ip_address': ?ipAddress,
    'max_connections': ?maxConnections,
    'allowed_updates': ?allowedUpdates,
    'drop_pending_updates': ?dropPendingUpdates,
    'secret_token': ?secretToken,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to remove webhook integration if you decide to switch back
/// to getUpdates. Returns True on success.
final class DeleteWebhook implements BotApiMethod<bool> {
  /// The call of `deleteWebhook` with its parameters.
  const DeleteWebhook({this.dropPendingUpdates});

  /// Pass True to drop all pending updates
  final bool? dropPendingUpdates;

  @override
  String get methodName => 'deleteWebhook';

  @override
  Map<String, Object?> parameters() => {
    'drop_pending_updates': ?dropPendingUpdates,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current webhook status. Requires no parameters.
/// On success, returns a WebhookInfo object. If the bot is using getUpdates, it
/// will return an object with the url field empty.
final class GetWebhookInfo implements BotApiMethod<WebhookInfo> {
  /// The call of `getWebhookInfo` with its parameters.
  const GetWebhookInfo();

  @override
  String get methodName => 'getWebhookInfo';

  @override
  Map<String, Object?> parameters() => {};

  @override
  WebhookInfo readResult(Object? json) =>
      WebhookInfo.fromJson(json! as Map<String, Object?>);
}

/// A simple method for testing your bot's authentication token. Requires no
/// parameters. Returns information about the bot in the form of a BotFullInfo
/// object.
final class GetMe implements BotApiMethod<BotFullInfo> {
  /// The call of `getMe` with its parameters.
  const GetMe();

  @override
  String get methodName => 'getMe';

  @override
  Map<String, Object?> parameters() => {};

  @override
  BotFullInfo readResult(Object? json) =>
      BotFullInfo.fromJson(json! as Map<String, Object?>);
}

/// Use this method to log out from the cloud Bot API server before launching
/// the bot locally. You must log out the bot before running it locally;
/// otherwise, there is no guarantee that the bot will receive updates. After a
/// successful call, you can immediately log in on a local server, but will not
/// be able to log back in to the cloud Bot API server for 10 minutes. Returns
/// True on success. Requires no parameters.
final class LogOut implements BotApiMethod<bool> {
  /// The call of `logOut` with its parameters.
  const LogOut();

  @override
  String get methodName => 'logOut';

  @override
  Map<String, Object?> parameters() => {};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to close the bot instance before moving it from one local
/// server to another. You need to delete the webhook before calling this method
/// to ensure that the bot isn't launched again after server restart. The method
/// will return error 429 in the first 10 minutes after the bot is launched.
/// Returns True on success. Requires no parameters.
final class Close implements BotApiMethod<bool> {
  /// The call of `close` with its parameters.
  const Close();

  @override
  String get methodName => 'close';

  @override
  Map<String, Object?> parameters() => {};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send text messages. On success, the sent Message is
/// returned.
final class SendMessage implements BotApiMethod<Message> {
  /// The call of `sendMessage` with its parameters.
  const SendMessage({
    required this.text,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.parseMode,
    this.entities,
    this.linkPreviewOptions,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Text of the message to be sent, 1-4096 characters after entities parsing
  final String text;

  /// Mode for parsing entities in the message text. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in message text,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? entities;

  /// Link preview generation options for the message
  final LinkPreviewOptions? linkPreviewOptions;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendMessage';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'text': text,
    'parse_mode': ?parseMode,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'link_preview_options': ?linkPreviewOptions?.toJson(),
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to forward messages of any kind. Service messages and
/// messages with protected content can't be forwarded. On success, the sent
/// Message is returned.
final class ForwardMessage implements BotApiMethod<Message> {
  /// The call of `forwardMessage` with its parameters.
  const ForwardMessage({
    required this.chatId,
    required this.fromChatId,
    required this.messageId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.videoStartTimestamp,
    this.disableNotification,
    this.protectContent,
    this.messageEffectId,
    this.suggestedPostParameters,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be
  /// forwarded; required if the message is forwarded to a direct messages chat
  final int? directMessagesTopicId;

  /// Unique identifier for the chat where the original message was sent (or
  /// username of the target bot, supergroup, or channel in the format
  /// @username)
  final Object fromChatId;

  /// New start timestamp for the forwarded video in the message
  final int? videoStartTimestamp;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the forwarded message from forwarding and saving
  final bool? protectContent;

  /// Unique identifier of the message effect to be added to the message; only
  /// available when forwarding to private chats
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only
  final SuggestedPostParameters? suggestedPostParameters;

  /// Message identifier in the chat specified in from_chat_id
  final int messageId;

  @override
  String get methodName => 'forwardMessage';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'from_chat_id': fromChatId,
    'video_start_timestamp': ?videoStartTimestamp,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'message_id': messageId,
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to forward multiple messages of any kind. If some of the
/// specified messages can't be found or forwarded, they are skipped. Service
/// messages and messages with protected content can't be forwarded. Album
/// grouping is kept for forwarded messages. On success, an Array of MessageId
/// of the sent messages is returned.
final class ForwardMessages implements BotApiMethod<List<MessageId>> {
  /// The call of `forwardMessages` with its parameters.
  const ForwardMessages({
    required this.chatId,
    required this.fromChatId,
    required this.messageIds,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.disableNotification,
    this.protectContent,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the messages will be
  /// forwarded; required if the messages are forwarded to a direct messages
  /// chat
  final int? directMessagesTopicId;

  /// Unique identifier for the chat where the original messages were sent (or
  /// username of the target bot, supergroup, or channel in the format
  /// @username)
  final Object fromChatId;

  /// A JSON-serialized list of 1-100 identifiers of messages in the chat
  /// from_chat_id to forward. The identifiers must be specified in a strictly
  /// increasing order.
  final List<int> messageIds;

  /// Sends the messages silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the forwarded messages from forwarding and saving
  final bool? protectContent;

  @override
  String get methodName => 'forwardMessages';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'from_chat_id': fromChatId,
    'message_ids': messageIds,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
  };

  @override
  List<MessageId> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      MessageId.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to copy messages of any kind. Service messages, paid media
/// messages, giveaway messages, giveaway winners messages, invoice messages,
/// and widget messages can't be copied. A quiz poll can be copied only if the
/// value of the field correct_option_ids is known to the bot. The method is
/// analogous to the method forwardMessage, but the copied message doesn't have
/// a link to the original message. Returns the MessageId of the sent message on
/// success.
final class CopyMessage implements BotApiMethod<MessageId> {
  /// The call of `copyMessage` with its parameters.
  const CopyMessage({
    required this.chatId,
    required this.fromChatId,
    required this.messageId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.videoStartTimestamp,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// Unique identifier for the chat where the original message was sent (or
  /// username of the target bot, supergroup, or channel in the format
  /// @username)
  final Object fromChatId;

  /// Message identifier in the chat specified in from_chat_id
  final int messageId;

  /// New start timestamp for the copied video in the message
  final int? videoStartTimestamp;

  /// New caption for media, 0-1024 characters after entities parsing. If not
  /// specified, the original caption is kept.
  final String? caption;

  /// Mode for parsing entities in the new caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the new caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media. Ignored if
  /// a new caption isn't specified.
  final bool? showCaptionAboveMedia;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; only
  /// available when copying to private chats
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'copyMessage';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'from_chat_id': fromChatId,
    'message_id': messageId,
    'video_start_timestamp': ?videoStartTimestamp,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  MessageId readResult(Object? json) =>
      MessageId.fromJson(json! as Map<String, Object?>);
}

/// Use this method to copy messages of any kind. If some of the specified
/// messages can't be found or copied, they are skipped. Service messages, paid
/// media messages, giveaway messages, giveaway winners messages, invoice
/// messages, and widget messages can't be copied. A quiz poll can be copied
/// only if the value of the field correct_option_ids is known to the bot. The
/// method is analogous to the method forwardMessages, but the copied messages
/// don't have a link to the original message. Album grouping is kept for copied
/// messages. On success, an Array of MessageId of the sent messages is
/// returned.
final class CopyMessages implements BotApiMethod<List<MessageId>> {
  /// The call of `copyMessages` with its parameters.
  const CopyMessages({
    required this.chatId,
    required this.fromChatId,
    required this.messageIds,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.disableNotification,
    this.protectContent,
    this.removeCaption,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the messages will be
  /// sent; required if the messages are sent to a direct messages chat
  final int? directMessagesTopicId;

  /// Unique identifier for the chat where the original messages were sent (or
  /// username of the target bot, supergroup, or channel in the format
  /// @username)
  final Object fromChatId;

  /// A JSON-serialized list of 1-100 identifiers of messages in the chat
  /// from_chat_id to copy. The identifiers must be specified in a strictly
  /// increasing order.
  final List<int> messageIds;

  /// Sends the messages silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent messages from forwarding and saving
  final bool? protectContent;

  /// Pass True to copy the messages without their captions
  final bool? removeCaption;

  @override
  String get methodName => 'copyMessages';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'from_chat_id': fromChatId,
    'message_ids': messageIds,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'remove_caption': ?removeCaption,
  };

  @override
  List<MessageId> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      MessageId.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to send photos. On success, the sent Message is returned.
final class SendPhoto implements BotApiMethod<Message> {
  /// The call of `sendPhoto` with its parameters.
  const SendPhoto({
    required this.photo,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasSpoiler,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Photo to send. Pass a file_id as String to send a photo that exists on the
  /// Telegram servers (recommended), pass an HTTP URL as a String for Telegram
  /// to get a photo from the Internet, or upload a new photo using
  /// multipart/form-data. The photo must be at most 10 MB in size. The photo's
  /// width and height must not exceed 10000 in total. Width and height ratio
  /// must be at most 20. More information on Sending Files »
  final InputFile photo;

  /// Photo caption (may also be used when resending photos by file_id), 0-1024
  /// characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the photo caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Pass True if the photo needs to be covered with a spoiler animation
  final bool? hasSpoiler;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendPhoto';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'photo': photo,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_spoiler': ?hasSpoiler,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send live photos. On success, the sent Message is
/// returned.
final class SendLivePhoto implements BotApiMethod<Message> {
  /// The call of `sendLivePhoto` with its parameters.
  const SendLivePhoto({
    required this.livePhoto,
    required this.photo,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasSpoiler,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Live photo video to send. The video must be no longer than 10 seconds and
  /// must not exceed 10 MB in size. Pass a file_id as String to send a video
  /// that exists on the Telegram servers (recommended) or upload a new video
  /// using multipart/form-data. More information on Sending Files ». Sending
  /// live photos by a URL is currently unsupported.
  final InputFile livePhoto;

  /// The static photo to send. Pass a file_id as String to send a photo that
  /// exists on the Telegram servers (recommended) or upload a new photo using
  /// multipart/form-data. More information on Sending Files ». Sending live
  /// photos by a URL is currently unsupported.
  final InputFile photo;

  /// Live photo caption (may also be used when resending live photos by
  /// file_id), 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the live photo caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Pass True if the live photo needs to be covered with a spoiler animation
  final bool? hasSpoiler;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendLivePhoto';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'live_photo': livePhoto,
    'photo': photo,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_spoiler': ?hasSpoiler,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send audio files, if you want Telegram clients to display
/// them in the music player. Your audio must be in the .MP3 or .M4A format. On
/// success, the sent Message is returned. Bots can currently send audio files
/// of up to 50 MB in size; this limit may be changed in the future.
///
/// For sending voice messages, use the sendVoice method instead.
final class SendAudio implements BotApiMethod<Message> {
  /// The call of `sendAudio` with its parameters.
  const SendAudio({
    required this.audio,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.duration,
    this.performer,
    this.title,
    this.thumbnail,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Audio file to send. Pass a file_id as String to send an audio file that
  /// exists on the Telegram servers (recommended), pass an HTTP URL as a String
  /// for Telegram to get an audio file from the Internet, or upload a new one
  /// using multipart/form-data. More information on Sending Files »
  final InputFile audio;

  /// Audio caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the audio caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Duration of the audio in seconds
  final int? duration;

  /// Performer
  final String? performer;

  /// Track name
  final String? title;

  /// Thumbnail of the file sent; can be ignored if thumbnail generation for the
  /// file is supported server-side. The thumbnail should be in JPEG format and
  /// less than 200 kB in size. A thumbnail's width and height should not exceed
  /// 320. Ignored if the file is not uploaded using multipart/form-data.
  /// Thumbnails can't be reused and can only be uploaded as a new file, so you
  /// can pass “attach://&lt;file_attach_name&gt;” if the thumbnail was uploaded
  /// using multipart/form-data under &lt;file_attach_name&gt;. More information
  /// on Sending Files »
  final InputFile? thumbnail;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendAudio';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'audio': audio,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'duration': ?duration,
    'performer': ?performer,
    'title': ?title,
    'thumbnail': ?thumbnail,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send general files. On success, the sent Message is
/// returned. Bots can currently send files of any type of up to 50 MB in size;
/// this limit may be changed in the future.
final class SendDocument implements BotApiMethod<Message> {
  /// The call of `sendDocument` with its parameters.
  const SendDocument({
    required this.document,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.thumbnail,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.disableContentTypeDetection,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// File to send. Pass a file_id as String to send a file that exists on the
  /// Telegram servers (recommended), pass an HTTP URL as a String for Telegram
  /// to get a file from the Internet, or upload a new one using
  /// multipart/form-data. More information on Sending Files »
  final InputFile document;

  /// Thumbnail of the file sent; can be ignored if thumbnail generation for the
  /// file is supported server-side. The thumbnail should be in JPEG format and
  /// less than 200 kB in size. A thumbnail's width and height should not exceed
  /// 320. Ignored if the file is not uploaded using multipart/form-data.
  /// Thumbnails can't be reused and can only be uploaded as a new file, so you
  /// can pass “attach://&lt;file_attach_name&gt;” if the thumbnail was uploaded
  /// using multipart/form-data under &lt;file_attach_name&gt;. More information
  /// on Sending Files »
  final InputFile? thumbnail;

  /// Document caption (may also be used when resending documents by file_id),
  /// 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the document caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Disables automatic server-side content type detection for files uploaded
  /// using multipart/form-data
  final bool? disableContentTypeDetection;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendDocument';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'document': document,
    'thumbnail': ?thumbnail,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'disable_content_type_detection': ?disableContentTypeDetection,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send video files; Telegram clients support MPEG4 videos
/// (other formats may be sent as Document). On success, the sent Message is
/// returned. Bots can currently send video files of up to 50 MB in size; this
/// limit may be changed in the future.
final class SendVideo implements BotApiMethod<Message> {
  /// The call of `sendVideo` with its parameters.
  const SendVideo({
    required this.video,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.duration,
    this.width,
    this.height,
    this.thumbnail,
    this.cover,
    this.startTimestamp,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasSpoiler,
    this.supportsStreaming,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Video to send. Pass a file_id as String to send a video that exists on the
  /// Telegram servers (recommended), pass an HTTP URL as a String for Telegram
  /// to get a video from the Internet, or upload a new video using
  /// multipart/form-data. More information on Sending Files »
  final InputFile video;

  /// Duration of sent video in seconds
  final int? duration;

  /// Video width
  final int? width;

  /// Video height
  final int? height;

  /// Thumbnail of the file sent; can be ignored if thumbnail generation for the
  /// file is supported server-side. The thumbnail should be in JPEG format and
  /// less than 200 kB in size. A thumbnail's width and height should not exceed
  /// 320. Ignored if the file is not uploaded using multipart/form-data.
  /// Thumbnails can't be reused and can only be uploaded as a new file, so you
  /// can pass “attach://&lt;file_attach_name&gt;” if the thumbnail was uploaded
  /// using multipart/form-data under &lt;file_attach_name&gt;. More information
  /// on Sending Files »
  final InputFile? thumbnail;

  /// Cover for the video in the message. Pass a file_id to send a file that
  /// exists on the Telegram servers (recommended), pass an HTTP URL for
  /// Telegram to get a file from the Internet, or pass
  /// “attach://&lt;file_attach_name&gt;” to upload a new one using
  /// multipart/form-data under &lt;file_attach_name&gt; name. More information
  /// on Sending Files »
  final InputFile? cover;

  /// Start timestamp for the video in the message
  final int? startTimestamp;

  /// Video caption (may also be used when resending videos by file_id), 0-1024
  /// characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the video caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Pass True if the video needs to be covered with a spoiler animation
  final bool? hasSpoiler;

  /// Pass True if the uploaded video is suitable for streaming
  final bool? supportsStreaming;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendVideo';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'video': video,
    'duration': ?duration,
    'width': ?width,
    'height': ?height,
    'thumbnail': ?thumbnail,
    'cover': ?cover,
    'start_timestamp': ?startTimestamp,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_spoiler': ?hasSpoiler,
    'supports_streaming': ?supportsStreaming,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send animation files (GIF or H.264/MPEG-4 AVC video
/// without sound). On success, the sent Message is returned. Bots can currently
/// send animation files of up to 50 MB in size; this limit may be changed in
/// the future.
final class SendAnimation implements BotApiMethod<Message> {
  /// The call of `sendAnimation` with its parameters.
  const SendAnimation({
    required this.animation,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.duration,
    this.width,
    this.height,
    this.thumbnail,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasSpoiler,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Animation to send. Pass a file_id as String to send an animation that
  /// exists on the Telegram servers (recommended), pass an HTTP URL as a String
  /// for Telegram to get an animation from the Internet, or upload a new
  /// animation using multipart/form-data. More information on Sending Files »
  final InputFile animation;

  /// Duration of sent animation in seconds
  final int? duration;

  /// Animation width
  final int? width;

  /// Animation height
  final int? height;

  /// Thumbnail of the file sent; can be ignored if thumbnail generation for the
  /// file is supported server-side. The thumbnail should be in JPEG format and
  /// less than 200 kB in size. A thumbnail's width and height should not exceed
  /// 320. Ignored if the file is not uploaded using multipart/form-data.
  /// Thumbnails can't be reused and can only be uploaded as a new file, so you
  /// can pass “attach://&lt;file_attach_name&gt;” if the thumbnail was uploaded
  /// using multipart/form-data under &lt;file_attach_name&gt;. More information
  /// on Sending Files »
  final InputFile? thumbnail;

  /// Animation caption (may also be used when resending animations by file_id),
  /// 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the animation caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Pass True if the animation needs to be covered with a spoiler animation
  final bool? hasSpoiler;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendAnimation';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'animation': animation,
    'duration': ?duration,
    'width': ?width,
    'height': ?height,
    'thumbnail': ?thumbnail,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_spoiler': ?hasSpoiler,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send audio files, if you want Telegram clients to display
/// the file as a playable voice message. For this to work, your audio must be
/// in an .OGG file encoded with OPUS, or in .MP3 format, or in .M4A format
/// (other formats may be sent as Audio or Document). On success, the sent
/// Message is returned. Bots can currently send voice messages of up to 50 MB
/// in size; this limit may be changed in the future.
final class SendVoice implements BotApiMethod<Message> {
  /// The call of `sendVoice` with its parameters.
  const SendVoice({
    required this.voice,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.duration,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Audio file to send. Pass a file_id as String to send a file that exists on
  /// the Telegram servers (recommended), pass an HTTP URL as a String for
  /// Telegram to get a file from the Internet, or upload a new one using
  /// multipart/form-data. More information on Sending Files »
  final InputFile voice;

  /// Voice message caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the voice message caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Duration of the voice message in seconds
  final int? duration;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendVoice';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'voice': voice,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'duration': ?duration,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send a rounded square MPEG4 video up to 1 minute long. On
/// success, the sent Message is returned.
final class SendVideoNote implements BotApiMethod<Message> {
  /// The call of `sendVideoNote` with its parameters.
  const SendVideoNote({
    required this.videoNote,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.duration,
    this.length,
    this.thumbnail,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Video note to send. Pass a file_id as String to send a video note that
  /// exists on the Telegram servers (recommended) or upload a new video using
  /// multipart/form-data. More information on Sending Files ». Sending video
  /// notes by a URL is currently unsupported.
  final InputFile videoNote;

  /// Duration of sent video in seconds
  final int? duration;

  /// Video width and height, i.e. diameter of the video message
  final int? length;

  /// Thumbnail of the file sent; can be ignored if thumbnail generation for the
  /// file is supported server-side. The thumbnail should be in JPEG format and
  /// less than 200 kB in size. A thumbnail's width and height should not exceed
  /// 320. Ignored if the file is not uploaded using multipart/form-data.
  /// Thumbnails can't be reused and can only be uploaded as a new file, so you
  /// can pass “attach://&lt;file_attach_name&gt;” if the thumbnail was uploaded
  /// using multipart/form-data under &lt;file_attach_name&gt;. More information
  /// on Sending Files »
  final InputFile? thumbnail;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendVideoNote';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'video_note': videoNote,
    'duration': ?duration,
    'length': ?length,
    'thumbnail': ?thumbnail,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send a message with an HTML widget. Currently, in the
/// production environment, widgets can be sent only to private chats, and sent
/// widgets automatically have protected content and therefore can't be
/// forwarded. On success, the sent Message is returned.
final class SendWidget implements BotApiMethod<Message> {
  /// The call of `sendWidget` with its parameters.
  const SendWidget({
    required this.chatId,
    required this.html,
    this.messageThreadId,
    this.width,
    this.height,
    this.publicData,
    this.chatData,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.allowQueries,
    this.isShared,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// HTML code of the widget, 1-32768 bytes. The code must not exceed 4096
  /// bytes when compressed by zlib with the maximum compression level.
  final String html;

  /// Width of the widget in logical pixels; omit if the widget must occupy the
  /// whole width of the message bubble. The width is clamped by the app to the
  /// range from 200 to the maximum width of the message bubble.
  final int? width;

  /// Height of the widget in logical pixels; omit if the height of the widget
  /// isn't fixed. The height is clamped by the app to the range 50-600.
  final int? height;

  /// Public data of the widget, 0-1024 bytes, which will be available wherever
  /// the widget is shown. If the widget is shared, then all messages with it
  /// will have the same public data.
  final String? publicData;

  /// Data of the widget, which is specific to the message, 0-1024 bytes
  final String? chatData;

  /// Widget caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the widget caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the widget
  final bool? showCaptionAboveMedia;

  /// Pass True to allow the widget to send queries to the bot
  final bool? allowQueries;

  /// Pass True to create a shared widget, which can be sent again using the
  /// method sendSharedWidget
  final bool? isShared;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendWidget';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'html': html,
    'width': ?width,
    'height': ?height,
    'public_data': ?publicData,
    'chat_data': ?chatData,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'allow_queries': ?allowQueries,
    'is_shared': ?isShared,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to resend a shared widget created by the bot. Currently, in
/// the production environment, widgets can be sent only to private chats, and
/// sent widgets automatically have protected content and therefore can't be
/// forwarded. On success, the sent Message is returned.
final class SendSharedWidget implements BotApiMethod<Message> {
  /// The call of `sendSharedWidget` with its parameters.
  const SendSharedWidget({
    required this.chatId,
    required this.widgetId,
    this.messageThreadId,
    this.chatData,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Unique identifier of the shared widget
  final String widgetId;

  /// Data of the widget, which is specific to the message, 0-1024 bytes
  final String? chatData;

  /// Widget caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the widget caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the widget
  final bool? showCaptionAboveMedia;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendSharedWidget';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'widget_id': widgetId,
    'chat_data': ?chatData,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send paid media. On success, the sent Message is
/// returned.
final class SendPaidMedia implements BotApiMethod<Message> {
  /// The call of `sendPaidMedia` with its parameters.
  const SendPaidMedia({
    required this.chatId,
    required this.starCount,
    required this.media,
    this.businessConnectionId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.payload,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username. If the chat is a channel,
  /// all Telegram Star proceeds from this media will be credited to the chat's
  /// balance. Otherwise, they will be credited to the bot's balance.
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// The number of Telegram Stars that must be paid to buy access to the media;
  /// 1-25000
  final int starCount;

  /// A JSON-serialized Array describing the media to be sent; up to 10 items
  final List<InputPaidMedia> media;

  /// Bot-defined paid media payload, 0-128 bytes. This will not be displayed to
  /// the user; use it for your internal processes.
  final String? payload;

  /// Media caption, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the media caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendPaidMedia';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'star_count': starCount,
    'media': [for (final e in media) e.toJson()],
    'payload': ?payload,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send a group of photos, live photos, videos, documents or
/// audios as an album. Documents and audio files can only be grouped in an
/// album with messages of the same type. On success, an Array of Message
/// objects that were sent is returned.
final class SendMediaGroup implements BotApiMethod<List<Message>> {
  /// The call of `sendMediaGroup` with its parameters.
  const SendMediaGroup({
    required this.chatId,
    required this.media,
    this.businessConnectionId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.replyParameters,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the messages will be
  /// sent; required if the messages are sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized Array describing messages to be sent, must include 2-10
  /// items
  final List<InputMedia> media;

  /// Sends messages silently. Users will receive a notification with no sound.
  final bool? disableNotification;

  /// Protects the contents of the sent messages from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  @override
  String get methodName => 'sendMediaGroup';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'media': [for (final e in media) e.toJson()],
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'reply_parameters': ?replyParameters?.toJson(),
  };

  @override
  List<Message> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      Message.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to send a point on the map. On success, the sent Message is
/// returned.
final class SendLocation implements BotApiMethod<Message> {
  /// The call of `sendLocation` with its parameters.
  const SendLocation({
    required this.latitude,
    required this.longitude,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.horizontalAccuracy,
    this.livePeriod,
    this.heading,
    this.proximityAlertRadius,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Latitude of the location
  final double latitude;

  /// Longitude of the location
  final double longitude;

  /// The radius of uncertainty for the location, measured in meters; 0-1500
  final double? horizontalAccuracy;

  /// Period in seconds during which the location will be updated (see Live
  /// Locations), must be between 60 and 86400, or 0x7FFFFFFF for live locations
  /// that can be edited indefinitely. Must be 0 for ephemeral messages.
  final int? livePeriod;

  /// For live locations, a direction in which the user is moving, in degrees.
  /// Must be between 1 and 360 if specified.
  final int? heading;

  /// For live locations, a maximum distance for proximity alerts about
  /// approaching another chat member, in meters. Must be between 1 and 100000
  /// if specified.
  final int? proximityAlertRadius;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendLocation';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'latitude': latitude,
    'longitude': longitude,
    'horizontal_accuracy': ?horizontalAccuracy,
    'live_period': ?livePeriod,
    'heading': ?heading,
    'proximity_alert_radius': ?proximityAlertRadius,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send information about a venue. On success, the sent
/// Message is returned.
final class SendVenue implements BotApiMethod<Message> {
  /// The call of `sendVenue` with its parameters.
  const SendVenue({
    required this.latitude,
    required this.longitude,
    required this.title,
    required this.address,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.foursquareId,
    this.foursquareType,
    this.googlePlaceId,
    this.googlePlaceType,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Latitude of the venue
  final double latitude;

  /// Longitude of the venue
  final double longitude;

  /// Name of the venue
  final String title;

  /// Address of the venue
  final String address;

  /// Foursquare identifier of the venue
  final String? foursquareId;

  /// Foursquare type of the venue, if known. (For example,
  /// “arts_entertainment/default”, “arts_entertainment/aquarium” or
  /// “food/icecream”.)
  final String? foursquareType;

  /// Google Places identifier of the venue
  final String? googlePlaceId;

  /// Google Places type of the venue. (See supported types.)
  final String? googlePlaceType;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendVenue';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'latitude': latitude,
    'longitude': longitude,
    'title': title,
    'address': address,
    'foursquare_id': ?foursquareId,
    'foursquare_type': ?foursquareType,
    'google_place_id': ?googlePlaceId,
    'google_place_type': ?googlePlaceType,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send phone contacts. On success, the sent Message is
/// returned.
final class SendContact implements BotApiMethod<Message> {
  /// The call of `sendContact` with its parameters.
  const SendContact({
    required this.phoneNumber,
    required this.firstName,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.lastName,
    this.vcard,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Contact's phone number
  final String phoneNumber;

  /// Contact's first name
  final String firstName;

  /// Contact's last name
  final String? lastName;

  /// Additional data about the contact in the form of a vCard, 0-2048 bytes
  final String? vcard;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendContact';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'phone_number': phoneNumber,
    'first_name': firstName,
    'last_name': ?lastName,
    'vcard': ?vcard,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send a native poll. On success, the sent Message is
/// returned.
final class SendPoll implements BotApiMethod<Message> {
  /// The call of `sendPoll` with its parameters.
  const SendPoll({
    required this.chatId,
    required this.question,
    required this.options,
    this.businessConnectionId,
    this.messageThreadId,
    this.questionParseMode,
    this.questionEntities,
    this.isAnonymous,
    this.type,
    this.allowsMultipleAnswers,
    this.allowsRevoting,
    this.shuffleOptions,
    this.allowAddingOptions,
    this.hideResultsUntilCloses,
    this.membersOnly,
    this.countryCodes,
    this.correctOptionIds,
    this.explanation,
    this.explanationParseMode,
    this.explanationEntities,
    this.explanationMedia,
    this.openPeriod,
    this.closeDate,
    this.isClosed,
    this.description,
    this.descriptionParseMode,
    this.descriptionEntities,
    this.media,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username. Polls can't be sent to
  /// channel direct messages chats.
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Poll question, 1-300 characters
  final String question;

  /// Mode for parsing entities in the question. See formatting options for more
  /// details. Currently, only custom emoji entities are allowed.
  final String? questionParseMode;

  /// A JSON-serialized list of special entities that appear in the poll
  /// question. It can be specified instead of question_parse_mode.
  final List<MessageEntity>? questionEntities;

  /// A JSON-serialized list of 1-12 answer options
  final List<InputPollOption> options;

  /// True, if the poll needs to be anonymous, defaults to True
  final bool? isAnonymous;

  /// Poll type, “quiz” or “regular”, defaults to “regular”
  final String? type;

  /// Pass True if the poll allows multiple answers, defaults to False
  final bool? allowsMultipleAnswers;

  /// Pass True if the poll allows changing the chosen answer options, defaults
  /// to False for quizzes and to True for regular polls
  final bool? allowsRevoting;

  /// Pass True if the poll options must be shown in random order
  final bool? shuffleOptions;

  /// Pass True if answer options can be added to the poll after creation; not
  /// supported for anonymous polls and quizzes
  final bool? allowAddingOptions;

  /// Pass True if poll results must be shown only after the poll closes
  final bool? hideResultsUntilCloses;

  /// Pass True if voting is limited to users who have been members of the chat
  /// where the poll is being sent for more than 24 hours; for channel chats
  /// only
  final bool? membersOnly;

  /// A JSON-serialized list of 0-12 two-letter ISO 3166-1 alpha-2 country codes
  /// indicating the countries from which users can vote in the poll; for
  /// channel chats only. Use “FT” as a country code to allow users with
  /// anonymous numbers to vote. If omitted or empty, then users from any
  /// country can participate in the poll.
  final List<String>? countryCodes;

  /// A JSON-serialized list of monotonically increasing 0-based identifiers of
  /// the correct answer options, required for polls in quiz mode
  final List<int>? correctOptionIds;

  /// Text that is shown when a user chooses an incorrect answer or taps on the
  /// lamp icon in a quiz-style poll, 0-200 characters with at most 2 line feeds
  /// after entities parsing
  final String? explanation;

  /// Mode for parsing entities in the explanation. See formatting options for
  /// more details.
  final String? explanationParseMode;

  /// A JSON-serialized list of special entities that appear in the poll
  /// explanation. It can be specified instead of explanation_parse_mode.
  final List<MessageEntity>? explanationEntities;

  /// Media added to the quiz explanation
  final InputPollMedia? explanationMedia;

  /// Amount of time in seconds the poll will be active after creation,
  /// 5-2628000. Can't be used together with close_date.
  final int? openPeriod;

  /// Point in time (Unix timestamp) when the poll will be automatically closed.
  /// Must be at least 5 and no more than 2628000 seconds in the future. Can't
  /// be used together with open_period.
  final int? closeDate;

  /// Pass True if the poll needs to be immediately closed. This can be useful
  /// for poll preview.
  final bool? isClosed;

  /// Description of the poll to be sent, 0-1024 characters after entities
  /// parsing
  final String? description;

  /// Mode for parsing entities in the poll description. See formatting options
  /// for more details.
  final String? descriptionParseMode;

  /// A JSON-serialized list of special entities that appear in the poll
  /// description, which can be specified instead of description_parse_mode
  final List<MessageEntity>? descriptionEntities;

  /// Media added to the poll description
  final InputPollMedia? media;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendPoll';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'question': question,
    'question_parse_mode': ?questionParseMode,
    if (questionEntities case final questionEntities?)
      'question_entities': [for (final e in questionEntities) e.toJson()],
    'options': [for (final e in options) e.toJson()],
    'is_anonymous': ?isAnonymous,
    'type': ?type,
    'allows_multiple_answers': ?allowsMultipleAnswers,
    'allows_revoting': ?allowsRevoting,
    'shuffle_options': ?shuffleOptions,
    'allow_adding_options': ?allowAddingOptions,
    'hide_results_until_closes': ?hideResultsUntilCloses,
    'members_only': ?membersOnly,
    'country_codes': ?countryCodes,
    'correct_option_ids': ?correctOptionIds,
    'explanation': ?explanation,
    'explanation_parse_mode': ?explanationParseMode,
    if (explanationEntities case final explanationEntities?)
      'explanation_entities': [for (final e in explanationEntities) e.toJson()],
    'explanation_media': ?explanationMedia?.toJson(),
    'open_period': ?openPeriod,
    'close_date': ?closeDate,
    'is_closed': ?isClosed,
    'description': ?description,
    'description_parse_mode': ?descriptionParseMode,
    if (descriptionEntities case final descriptionEntities?)
      'description_entities': [for (final e in descriptionEntities) e.toJson()],
    'media': ?media?.toJson(),
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send a checklist on behalf of a connected business
/// account. On success, the sent Message is returned.
final class SendChecklist implements BotApiMethod<Message> {
  /// The call of `sendChecklist` with its parameters.
  const SendChecklist({
    required this.businessConnectionId,
    required this.chatId,
    required this.checklist,
    this.disableNotification,
    this.protectContent,
    this.messageEffectId,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot in the
  /// format @username
  final Object chatId;

  /// A JSON-serialized object for the checklist to send
  final InputChecklist checklist;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Unique identifier of the message effect to be added to the message
  final String? messageEffectId;

  /// A JSON-serialized object for description of the message to reply to
  final ReplyParameters? replyParameters;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'sendChecklist';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'chat_id': chatId,
    'checklist': checklist.toJson(),
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'message_effect_id': ?messageEffectId,
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to send an animated emoji that will display a random value.
/// On success, the sent Message is returned.
final class SendDice implements BotApiMethod<Message> {
  /// The call of `sendDice` with its parameters.
  const SendDice({
    required this.chatId,
    this.businessConnectionId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.emoji,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// Emoji on which the dice throw animation is based. Currently, must be one
  /// of “”, “”, “”, “”, “”, or “”. Dice can have values 1-6 for “”, “” and “”,
  /// values 1-5 for “” and “”, and values 1-64 for “”. Defaults to “”.
  final String? emoji;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendDice';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'emoji': ?emoji,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to stream a partial message to a user while the message is
/// being generated. Note that the streamed draft is ephemeral and acts as a
/// temporary 30-second preview - once the output is finalized, you must call
/// sendMessage with the complete message to persist it in the user's chat.
/// Returns True on success.
final class SendMessageDraft implements BotApiMethod<bool> {
  /// The call of `sendMessageDraft` with its parameters.
  const SendMessageDraft({
    required this.chatId,
    required this.draftId,
    this.messageThreadId,
    this.text,
    this.parseMode,
    this.entities,
    this.canStop,
    this.keepOnStop,
  });

  /// Unique identifier for the target private chat
  final int chatId;

  /// Unique identifier for the target message thread
  final int? messageThreadId;

  /// Unique identifier of the message draft; must be non-zero. Changes to
  /// drafts with the same identifier are animated. Otherwise, the draft is
  /// replaced without animation.
  final int draftId;

  /// Text of the message to be sent, 0-4096 characters after entities parsing.
  /// Pass an empty text to show a “Thinking…” placeholder.
  final String? text;

  /// Mode for parsing entities in the message text. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in message text,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? entities;

  /// Pass True to show the user a button to stop further drafts. The bot will
  /// receive an Update “stopped_message_generation” if the user presses the
  /// button.
  final bool? canStop;

  /// Pass True to keep the draft in the chat when the button is pressed. The
  /// draft will still disappear after a short time or if the bot sends a
  /// message. To fully preserve the partial draft, the bot should send it as a
  /// new message.
  final bool? keepOnStop;

  @override
  String get methodName => 'sendMessageDraft';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'draft_id': draftId,
    'text': ?text,
    'parse_mode': ?parseMode,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'can_stop': ?canStop,
    'keep_on_stop': ?keepOnStop,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method when you need to tell the user that something is happening
/// on the bot's side. The status is set for 5 seconds or less (when a message
/// arrives from your bot, Telegram clients clear its typing status). Returns
/// True on success.
///
/// Example: The ImageBot needs some time to process a request and upload the
/// image. Instead of sending a text message along the lines of “Retrieving
/// image, please wait…”, the bot may use sendChatAction with action =
/// upload_photo. The user will see a “sending photo” status for the bot.
///
/// We only recommend using this method when a response from the bot will take a
/// noticeable amount of time to arrive.
final class SendChatAction implements BotApiMethod<bool> {
  /// The call of `sendChatAction` with its parameters.
  const SendChatAction({
    required this.chatId,
    required this.action,
    this.businessConnectionId,
    this.messageThreadId,
  });

  /// Unique identifier of the business connection on behalf of which the action
  /// will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot or
  /// supergroup in the format @username. Channel chats and channel direct
  /// messages chats aren't supported.
  final Object chatId;

  /// Unique identifier for the target message thread or topic of a forum; for
  /// supergroups and private chats of bots with forum topic mode enabled only
  final int? messageThreadId;

  /// Type of action to broadcast. Choose one, depending on what the user is
  /// about to receive: typing for text messages, upload_photo for photos,
  /// record_video or upload_video for videos, record_voice or upload_voice for
  /// voice notes, upload_document for general files, choose_sticker for
  /// stickers, find_location for location data, record_video_note or
  /// upload_video_note for video notes.
  final String action;

  @override
  String get methodName => 'sendChatAction';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'action': action,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the chosen reactions on a message. Service
/// messages of some types can't be reacted to. Automatically forwarded messages
/// from a channel to its discussion group have the same available reactions as
/// messages in the channel. Bots can't use paid reactions. Returns True on
/// success.
final class SetMessageReaction implements BotApiMethod<bool> {
  /// The call of `setMessageReaction` with its parameters.
  const SetMessageReaction({
    required this.chatId,
    required this.messageId,
    this.reaction,
    this.isBig,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Identifier of the target message. If the message belongs to a media group,
  /// the reaction is set to the first non-deleted message in the group instead.
  final int messageId;

  /// A JSON-serialized list of reaction types to set on the message. Currently,
  /// as non-premium users, bots can set up to one reaction per message. A
  /// custom emoji reaction can be used if it is either already present on the
  /// message or explicitly allowed by chat administrators. Paid reactions can't
  /// be used by bots.
  final List<ReactionType>? reaction;

  /// Pass True to set the reaction with a big animation
  final bool? isBig;

  @override
  String get methodName => 'setMessageReaction';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_id': messageId,
    if (reaction case final reaction?)
      'reaction': [for (final e in reaction) e.toJson()],
    'is_big': ?isBig,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get a list of profile pictures for a user. Returns a
/// UserProfilePhotos object.
final class GetUserProfilePhotos implements BotApiMethod<UserProfilePhotos> {
  /// The call of `getUserProfilePhotos` with its parameters.
  const GetUserProfilePhotos({required this.userId, this.offset, this.limit});

  /// Unique identifier of the target user
  final int userId;

  /// Sequential number of the first photo to be returned. By default, all
  /// photos are returned.
  final int? offset;

  /// Limits the number of photos to be retrieved. Values between 1-100 are
  /// accepted. Defaults to 100.
  final int? limit;

  @override
  String get methodName => 'getUserProfilePhotos';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'offset': ?offset,
    'limit': ?limit,
  };

  @override
  UserProfilePhotos readResult(Object? json) =>
      UserProfilePhotos.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get a list of profile audios for a user. Returns a
/// UserProfileAudios object.
final class GetUserProfileAudios implements BotApiMethod<UserProfileAudios> {
  /// The call of `getUserProfileAudios` with its parameters.
  const GetUserProfileAudios({required this.userId, this.offset, this.limit});

  /// Unique identifier of the target user
  final int userId;

  /// Sequential number of the first audio to be returned. By default, all
  /// audios are returned.
  final int? offset;

  /// Limits the number of audios to be retrieved. Values between 1-100 are
  /// accepted. Defaults to 100.
  final int? limit;

  @override
  String get methodName => 'getUserProfileAudios';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'offset': ?offset,
    'limit': ?limit,
  };

  @override
  UserProfileAudios readResult(Object? json) =>
      UserProfileAudios.fromJson(json! as Map<String, Object?>);
}

/// Changes the emoji status for a given user that previously allowed the bot to
/// manage their emoji status via the Mini App method requestEmojiStatusAccess.
/// Returns True on success.
final class SetUserEmojiStatus implements BotApiMethod<bool> {
  /// The call of `setUserEmojiStatus` with its parameters.
  const SetUserEmojiStatus({
    required this.userId,
    this.emojiStatusCustomEmojiId,
    this.emojiStatusExpirationDate,
  });

  /// Unique identifier of the target user
  final int userId;

  /// Custom emoji identifier of the emoji status to set. Pass an empty string
  /// to remove the status.
  final String? emojiStatusCustomEmojiId;

  /// Expiration date of the emoji status, if any
  final int? emojiStatusExpirationDate;

  @override
  String get methodName => 'setUserEmojiStatus';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'emoji_status_custom_emoji_id': ?emojiStatusCustomEmojiId,
    'emoji_status_expiration_date': ?emojiStatusExpirationDate,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get basic information about a file and prepare it for
/// downloading. For the moment, bots can download files of up to 20MB in size.
/// On success, a File object is returned. The file can then be downloaded via
/// the link https://api.telegram.org/file/bot&lt;token&gt;/&lt;file_path&gt;,
/// where &lt;file_path&gt; is taken from the response. It is guaranteed that
/// the link will be valid for at least 1 hour. When the link expires, a new one
/// can be requested by calling getFile again.
///
/// Note: This function may not preserve the original file name and MIME type.
/// You should save the file's MIME type and name (if available) when the File
/// object is received.
final class GetFile implements BotApiMethod<File> {
  /// The call of `getFile` with its parameters.
  const GetFile({required this.fileId});

  /// File identifier to get information about
  final String fileId;

  @override
  String get methodName => 'getFile';

  @override
  Map<String, Object?> parameters() => {'file_id': fileId};

  @override
  File readResult(Object? json) => File.fromJson(json! as Map<String, Object?>);
}

/// Use this method to ban a user in a group, a supergroup or a channel. In the
/// case of supergroups and channels, the user will not be able to return to the
/// chat on their own using invite links, etc., unless unbanned first. The bot
/// must be an administrator in the chat for this to work and must have the
/// appropriate administrator rights. Returns True on success.
final class BanChatMember implements BotApiMethod<bool> {
  /// The call of `banChatMember` with its parameters.
  const BanChatMember({
    required this.chatId,
    required this.userId,
    this.untilDate,
    this.revokeMessages,
  });

  /// Unique identifier for the target group or username of the target
  /// supergroup or channel in the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  /// Date when the user will be unbanned; Unix time. If the user is banned for
  /// more than 366 days or less than 30 seconds from the current time, they are
  /// considered to be banned forever. Applied for supergroups and channels
  /// only.
  final int? untilDate;

  /// Pass True to delete all messages from the chat for the user that is being
  /// removed. If False, the user will be able to see messages in the group that
  /// were sent before the user was removed. Always True for supergroups and
  /// channels.
  final bool? revokeMessages;

  @override
  String get methodName => 'banChatMember';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': userId,
    'until_date': ?untilDate,
    'revoke_messages': ?revokeMessages,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to unban a previously banned user in a supergroup or
/// channel. The user will not return to the group or channel automatically, but
/// will be able to join via link, etc. The bot must be an administrator for
/// this to work. By default, this method guarantees that after the call the
/// user is not a member of the chat, but will be able to join it. So if the
/// user is a member of the chat they will also be removed from the chat. If you
/// don't want this, use the parameter only_if_banned. Returns True on success.
final class UnbanChatMember implements BotApiMethod<bool> {
  /// The call of `unbanChatMember` with its parameters.
  const UnbanChatMember({
    required this.chatId,
    required this.userId,
    this.onlyIfBanned,
  });

  /// Unique identifier for the target group or username of the target
  /// supergroup or channel in the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  /// Do nothing if the user is not banned
  final bool? onlyIfBanned;

  @override
  String get methodName => 'unbanChatMember';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': userId,
    'only_if_banned': ?onlyIfBanned,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to restrict a user in a supergroup. The bot must be an
/// administrator in the supergroup for this to work and must have the
/// appropriate administrator rights. Pass True for all permissions to lift
/// restrictions from a user. Returns True on success.
final class RestrictChatMember implements BotApiMethod<bool> {
  /// The call of `restrictChatMember` with its parameters.
  const RestrictChatMember({
    required this.chatId,
    required this.userId,
    required this.permissions,
    this.useIndependentChatPermissions,
    this.untilDate,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  /// A JSON-serialized object for new user permissions
  final ChatPermissions permissions;

  /// Pass True if chat permissions are set independently. Otherwise, the
  /// can_send_other_messages and can_add_web_page_previews permissions will
  /// imply the can_send_messages, can_send_audios, can_send_documents,
  /// can_send_photos, can_send_videos, can_send_video_notes, and
  /// can_send_voice_notes permissions; the can_send_polls permission will imply
  /// the can_send_messages permission.
  final bool? useIndependentChatPermissions;

  /// Date when restrictions will be lifted for the user; Unix time. If the user
  /// is restricted for more than 366 days or less than 30 seconds from the
  /// current time, they are considered to be restricted forever.
  final int? untilDate;

  @override
  String get methodName => 'restrictChatMember';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': userId,
    'permissions': permissions.toJson(),
    'use_independent_chat_permissions': ?useIndependentChatPermissions,
    'until_date': ?untilDate,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to promote or demote a user in a supergroup or a channel.
/// The bot must be an administrator in the chat for this to work and must have
/// the appropriate administrator rights. Pass False for all boolean parameters
/// to demote a user. Returns True on success.
final class PromoteChatMember implements BotApiMethod<bool> {
  /// The call of `promoteChatMember` with its parameters.
  const PromoteChatMember({
    required this.chatId,
    required this.userId,
    this.isAnonymous,
    this.canManageChat,
    this.canDeleteMessages,
    this.canManageVideoChats,
    this.canRestrictMembers,
    this.canPromoteMembers,
    this.canChangeInfo,
    this.canInviteUsers,
    this.canPostStories,
    this.canEditStories,
    this.canDeleteStories,
    this.canPostMessages,
    this.canEditMessages,
    this.canPinMessages,
    this.canManageTopics,
    this.canManageDirectMessages,
    this.canManageTags,
    this.canSendWelcomeMessages,
  });

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  /// Pass True if the administrator's presence in the chat is hidden
  final bool? isAnonymous;

  /// Pass True if the administrator can access the chat event log, get boost
  /// list, see hidden supergroup and channel members, report spam messages,
  /// ignore slow mode, and send messages to the chat without paying Telegram
  /// Stars. Implied by any other administrator privilege.
  final bool? canManageChat;

  /// Pass True if the administrator can delete messages of other users
  final bool? canDeleteMessages;

  /// Pass True if the administrator can manage video chats
  final bool? canManageVideoChats;

  /// Pass True if the administrator can restrict, ban or unban chat members, or
  /// access supergroup statistics. For backward compatibility, defaults to True
  /// for promotions of channel administrators.
  final bool? canRestrictMembers;

  /// Pass True if the administrator can add new administrators with a subset of
  /// their own privileges or demote administrators that they have promoted,
  /// directly or indirectly (promoted by administrators that were appointed by
  /// him)
  final bool? canPromoteMembers;

  /// Pass True if the administrator can change the chat title, photo and other
  /// settings
  final bool? canChangeInfo;

  /// Pass True if the administrator can invite new users to the chat
  final bool? canInviteUsers;

  /// Pass True if the administrator can post stories to the chat
  final bool? canPostStories;

  /// Pass True if the administrator can edit stories posted by other users,
  /// post stories to the chat page, pin chat stories, and access the chat's
  /// story archive
  final bool? canEditStories;

  /// Pass True if the administrator can delete stories posted by other users
  final bool? canDeleteStories;

  /// Pass True if the administrator can post messages in the channel, approve
  /// suggested posts, or access channel statistics; for channels only
  final bool? canPostMessages;

  /// Pass True if the administrator can edit messages of other users and can
  /// pin messages; for channels only
  final bool? canEditMessages;

  /// Pass True if the administrator can pin messages; for supergroups only
  final bool? canPinMessages;

  /// Pass True if the user is allowed to create, rename, close, and reopen
  /// forum topics; for supergroups only
  final bool? canManageTopics;

  /// Pass True if the administrator can manage direct messages within the
  /// channel and decline suggested posts; for channels only
  final bool? canManageDirectMessages;

  /// Pass True if the administrator can edit the tags of regular members; for
  /// groups and supergroups only
  final bool? canManageTags;

  /// Pass True if the administrator can manage chat welcome messages or
  /// directly send them in the case of bots
  final bool? canSendWelcomeMessages;

  @override
  String get methodName => 'promoteChatMember';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': userId,
    'is_anonymous': ?isAnonymous,
    'can_manage_chat': ?canManageChat,
    'can_delete_messages': ?canDeleteMessages,
    'can_manage_video_chats': ?canManageVideoChats,
    'can_restrict_members': ?canRestrictMembers,
    'can_promote_members': ?canPromoteMembers,
    'can_change_info': ?canChangeInfo,
    'can_invite_users': ?canInviteUsers,
    'can_post_stories': ?canPostStories,
    'can_edit_stories': ?canEditStories,
    'can_delete_stories': ?canDeleteStories,
    'can_post_messages': ?canPostMessages,
    'can_edit_messages': ?canEditMessages,
    'can_pin_messages': ?canPinMessages,
    'can_manage_topics': ?canManageTopics,
    'can_manage_direct_messages': ?canManageDirectMessages,
    'can_manage_tags': ?canManageTags,
    'can_send_welcome_messages': ?canSendWelcomeMessages,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set a custom title for an administrator in a supergroup
/// promoted by the bot. Returns True on success.
final class SetChatAdministratorCustomTitle implements BotApiMethod<bool> {
  /// The call of `setChatAdministratorCustomTitle` with its parameters.
  const SetChatAdministratorCustomTitle({
    required this.chatId,
    required this.userId,
    required this.customTitle,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  /// New custom title for the administrator; 0-16 characters, emoji are not
  /// allowed
  final String customTitle;

  @override
  String get methodName => 'setChatAdministratorCustomTitle';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': userId,
    'custom_title': customTitle,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set a tag for a regular member in a group or a
/// supergroup. The bot must be an administrator in the chat for this to work
/// and must have the can_manage_tags administrator right. Returns True on
/// success.
final class SetChatMemberTag implements BotApiMethod<bool> {
  /// The call of `setChatMemberTag` with its parameters.
  const SetChatMemberTag({
    required this.chatId,
    required this.userId,
    this.tag,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  /// New tag for the member; 0-16 characters, emoji are not allowed
  final String? tag;

  @override
  String get methodName => 'setChatMemberTag';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': userId,
    'tag': ?tag,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to ban a channel chat in a supergroup or a channel. Until
/// the chat is unbanned, the owner of the banned chat won't be able to send
/// messages on behalf of any of their channels. The bot must be an
/// administrator in the supergroup or channel for this to work and must have
/// the appropriate administrator rights. Returns True on success.
final class BanChatSenderChat implements BotApiMethod<bool> {
  /// The call of `banChatSenderChat` with its parameters.
  const BanChatSenderChat({required this.chatId, required this.senderChatId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Unique identifier of the target sender chat
  final int senderChatId;

  @override
  String get methodName => 'banChatSenderChat';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'sender_chat_id': senderChatId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to unban a previously banned channel chat in a supergroup or
/// channel. The bot must be an administrator for this to work and must have the
/// appropriate administrator rights. Returns True on success.
final class UnbanChatSenderChat implements BotApiMethod<bool> {
  /// The call of `unbanChatSenderChat` with its parameters.
  const UnbanChatSenderChat({required this.chatId, required this.senderChatId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Unique identifier of the target sender chat
  final int senderChatId;

  @override
  String get methodName => 'unbanChatSenderChat';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'sender_chat_id': senderChatId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set default chat permissions for all members. The bot
/// must be an administrator in the group or a supergroup for this to work and
/// must have the can_restrict_members administrator right. Returns True on
/// success.
final class SetChatPermissions implements BotApiMethod<bool> {
  /// The call of `setChatPermissions` with its parameters.
  const SetChatPermissions({
    required this.chatId,
    required this.permissions,
    this.useIndependentChatPermissions,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// A JSON-serialized object for new default chat permissions
  final ChatPermissions permissions;

  /// Pass True if chat permissions are set independently. Otherwise, the
  /// can_send_other_messages and can_add_web_page_previews permissions will
  /// imply the can_send_messages, can_send_audios, can_send_documents,
  /// can_send_photos, can_send_videos, can_send_video_notes, and
  /// can_send_voice_notes permissions; the can_send_polls permission will imply
  /// the can_send_messages permission.
  final bool? useIndependentChatPermissions;

  @override
  String get methodName => 'setChatPermissions';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'permissions': permissions.toJson(),
    'use_independent_chat_permissions': ?useIndependentChatPermissions,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to generate a new primary invite link for a chat; any
/// previously generated primary link is revoked. The bot must be an
/// administrator in the chat for this to work and must have the appropriate
/// administrator rights. Returns the new invite link as String on success.
///
/// Note: Each administrator in a chat generates their own invite links. Bots
/// can't use invite links generated by other administrators. If you want your
/// bot to work with invite links, it will need to generate its own link using
/// exportChatInviteLink or by calling the getChat method. If your bot needs to
/// generate a new primary invite link replacing its previous one, use
/// exportChatInviteLink again.
final class ExportChatInviteLink implements BotApiMethod<String> {
  /// The call of `exportChatInviteLink` with its parameters.
  const ExportChatInviteLink({required this.chatId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  @override
  String get methodName => 'exportChatInviteLink';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  String readResult(Object? json) => json! as String;
}

/// Use this method to create an additional invite link for a chat. The bot must
/// be an administrator in the chat for this to work and must have the
/// appropriate administrator rights. The link can be revoked using the method
/// revokeChatInviteLink. Returns the new invite link as a ChatInviteLink
/// object.
final class CreateChatInviteLink implements BotApiMethod<ChatInviteLink> {
  /// The call of `createChatInviteLink` with its parameters.
  const CreateChatInviteLink({
    required this.chatId,
    this.name,
    this.expireDate,
    this.memberLimit,
    this.createsJoinRequest,
  });

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Invite link name; 0-32 characters
  final String? name;

  /// Point in time (Unix timestamp) when the link will expire
  final int? expireDate;

  /// The maximum number of users that can be members of the chat simultaneously
  /// after joining the chat via this invite link; 1-99999
  final int? memberLimit;

  /// True, if users joining the chat via the link need to be approved by chat
  /// administrators. If True, member_limit can't be specified.
  final bool? createsJoinRequest;

  @override
  String get methodName => 'createChatInviteLink';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'name': ?name,
    'expire_date': ?expireDate,
    'member_limit': ?memberLimit,
    'creates_join_request': ?createsJoinRequest,
  };

  @override
  ChatInviteLink readResult(Object? json) =>
      ChatInviteLink.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit a non-primary invite link created by the bot. The
/// bot must be an administrator in the chat for this to work and must have the
/// appropriate administrator rights. Returns the edited invite link as a
/// ChatInviteLink object.
final class EditChatInviteLink implements BotApiMethod<ChatInviteLink> {
  /// The call of `editChatInviteLink` with its parameters.
  const EditChatInviteLink({
    required this.chatId,
    required this.inviteLink,
    this.name,
    this.expireDate,
    this.memberLimit,
    this.createsJoinRequest,
  });

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// The invite link to edit
  final String inviteLink;

  /// Invite link name; 0-32 characters
  final String? name;

  /// Point in time (Unix timestamp) when the link will expire
  final int? expireDate;

  /// The maximum number of users that can be members of the chat simultaneously
  /// after joining the chat via this invite link; 1-99999
  final int? memberLimit;

  /// True, if users joining the chat via the link need to be approved by chat
  /// administrators. If True, member_limit can't be specified.
  final bool? createsJoinRequest;

  @override
  String get methodName => 'editChatInviteLink';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'invite_link': inviteLink,
    'name': ?name,
    'expire_date': ?expireDate,
    'member_limit': ?memberLimit,
    'creates_join_request': ?createsJoinRequest,
  };

  @override
  ChatInviteLink readResult(Object? json) =>
      ChatInviteLink.fromJson(json! as Map<String, Object?>);
}

/// Use this method to create a subscription invite link for a channel chat. The
/// bot must have the can_invite_users administrator right. The link can be
/// edited using the method editChatSubscriptionInviteLink or revoked using the
/// method revokeChatInviteLink. Returns the new invite link as a ChatInviteLink
/// object.
final class CreateChatSubscriptionInviteLink
    implements BotApiMethod<ChatInviteLink> {
  /// The call of `createChatSubscriptionInviteLink` with its parameters.
  const CreateChatSubscriptionInviteLink({
    required this.chatId,
    required this.subscriptionPeriod,
    required this.subscriptionPrice,
    this.name,
  });

  /// Unique identifier for the target channel chat or username of the target
  /// channel in the format @username
  final Object chatId;

  /// Invite link name; 0-32 characters
  final String? name;

  /// The number of seconds the subscription will be active for before the next
  /// payment. Currently, it must always be 2592000 (30 days).
  final int subscriptionPeriod;

  /// The amount of Telegram Stars a user must pay initially and after each
  /// subsequent subscription period to be a member of the chat; 1-10000
  final int subscriptionPrice;

  @override
  String get methodName => 'createChatSubscriptionInviteLink';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'name': ?name,
    'subscription_period': subscriptionPeriod,
    'subscription_price': subscriptionPrice,
  };

  @override
  ChatInviteLink readResult(Object? json) =>
      ChatInviteLink.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit a subscription invite link created by the bot. The
/// bot must have the can_invite_users administrator right. Returns the edited
/// invite link as a ChatInviteLink object.
final class EditChatSubscriptionInviteLink
    implements BotApiMethod<ChatInviteLink> {
  /// The call of `editChatSubscriptionInviteLink` with its parameters.
  const EditChatSubscriptionInviteLink({
    required this.chatId,
    required this.inviteLink,
    this.name,
  });

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// The invite link to edit
  final String inviteLink;

  /// Invite link name; 0-32 characters
  final String? name;

  @override
  String get methodName => 'editChatSubscriptionInviteLink';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'invite_link': inviteLink,
    'name': ?name,
  };

  @override
  ChatInviteLink readResult(Object? json) =>
      ChatInviteLink.fromJson(json! as Map<String, Object?>);
}

/// Use this method to revoke an invite link created by the bot. If the primary
/// link is revoked, a new link is automatically generated. The bot must be an
/// administrator in the chat for this to work and must have the appropriate
/// administrator rights. Returns the revoked invite link as a ChatInviteLink
/// object.
final class RevokeChatInviteLink implements BotApiMethod<ChatInviteLink> {
  /// The call of `revokeChatInviteLink` with its parameters.
  const RevokeChatInviteLink({required this.chatId, required this.inviteLink});

  /// Unique identifier of the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// The invite link to revoke
  final String inviteLink;

  @override
  String get methodName => 'revokeChatInviteLink';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'invite_link': inviteLink,
  };

  @override
  ChatInviteLink readResult(Object? json) =>
      ChatInviteLink.fromJson(json! as Map<String, Object?>);
}

/// Use this method to approve a chat join request. The bot must be an
/// administrator in the chat for this to work and must have the
/// can_invite_users administrator right. Returns True on success.
final class ApproveChatJoinRequest implements BotApiMethod<bool> {
  /// The call of `approveChatJoinRequest` with its parameters.
  const ApproveChatJoinRequest({required this.chatId, required this.userId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  @override
  String get methodName => 'approveChatJoinRequest';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'user_id': userId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to decline a chat join request. The bot must be an
/// administrator in the chat for this to work and must have the
/// can_invite_users administrator right. Returns True on success.
final class DeclineChatJoinRequest implements BotApiMethod<bool> {
  /// The call of `declineChatJoinRequest` with its parameters.
  const DeclineChatJoinRequest({required this.chatId, required this.userId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  @override
  String get methodName => 'declineChatJoinRequest';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'user_id': userId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to process a received chat join request query. Returns True
/// on success.
final class AnswerChatJoinRequestQuery implements BotApiMethod<bool> {
  /// The call of `answerChatJoinRequestQuery` with its parameters.
  const AnswerChatJoinRequestQuery({
    required this.chatJoinRequestQueryId,
    required this.result,
  });

  /// Unique identifier of the join request query
  final String chatJoinRequestQueryId;

  /// Result of the query. Must be either “approve” to allow the user to join
  /// the chat, “decline” to disallow the user to join the chat, or “queue” to
  /// leave the decision to other administrators.
  final String result;

  @override
  String get methodName => 'answerChatJoinRequestQuery';

  @override
  Map<String, Object?> parameters() => {
    'chat_join_request_query_id': chatJoinRequestQueryId,
    'result': result,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to process a received chat join request query by showing a
/// Mini App to the user before deciding the outcome. Call
/// answerChatJoinRequestQuery to resolve the join request query based on the
/// user interaction with the Mini App. Returns True on success.
final class SendChatJoinRequestWebApp implements BotApiMethod<bool> {
  /// The call of `sendChatJoinRequestWebApp` with its parameters.
  const SendChatJoinRequestWebApp({
    required this.chatJoinRequestQueryId,
    required this.webAppUrl,
  });

  /// Unique identifier of the join request query
  final String chatJoinRequestQueryId;

  /// An HTTPS URL of a Web App to be opened with additional data as specified
  /// in Initializing Web Apps
  final String webAppUrl;

  @override
  String get methodName => 'sendChatJoinRequestWebApp';

  @override
  Map<String, Object?> parameters() => {
    'chat_join_request_query_id': chatJoinRequestQueryId,
    'web_app_url': webAppUrl,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set a new profile photo for the chat. Photos can't be
/// changed for private chats. The bot must be an administrator in the chat for
/// this to work and must have the appropriate administrator rights. Returns
/// True on success.
final class SetChatPhoto implements BotApiMethod<bool> {
  /// The call of `setChatPhoto` with its parameters.
  const SetChatPhoto({required this.chatId, required this.photo});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// New chat photo, uploaded using multipart/form-data
  final InputFile photo;

  @override
  String get methodName => 'setChatPhoto';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'photo': photo};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete a chat photo. Photos can't be changed for private
/// chats. The bot must be an administrator in the chat for this to work and
/// must have the appropriate administrator rights. Returns True on success.
final class DeleteChatPhoto implements BotApiMethod<bool> {
  /// The call of `deleteChatPhoto` with its parameters.
  const DeleteChatPhoto({required this.chatId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  @override
  String get methodName => 'deleteChatPhoto';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the title of a chat. Titles can't be changed for
/// private chats. The bot must be an administrator in the chat for this to work
/// and must have the appropriate administrator rights. Returns True on success.
final class SetChatTitle implements BotApiMethod<bool> {
  /// The call of `setChatTitle` with its parameters.
  const SetChatTitle({required this.chatId, required this.title});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// New chat title, 1-128 characters
  final String title;

  @override
  String get methodName => 'setChatTitle';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'title': title};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the description of a group, a supergroup or a
/// channel. The bot must be an administrator in the chat for this to work and
/// must have the appropriate administrator rights. Returns True on success.
final class SetChatDescription implements BotApiMethod<bool> {
  /// The call of `setChatDescription` with its parameters.
  const SetChatDescription({required this.chatId, this.description});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// New chat description, 0-255 characters
  final String? description;

  @override
  String get methodName => 'setChatDescription';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'description': ?description,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to add a message to the list of pinned messages in a chat.
/// In private chats and channel direct messages chats, all non-service messages
/// can be pinned. Conversely, the bot must be an administrator with the
/// 'can_pin_messages' right or the 'can_edit_messages' right to pin messages in
/// groups and channels respectively. Returns True on success.
final class PinChatMessage implements BotApiMethod<bool> {
  /// The call of `pinChatMessage` with its parameters.
  const PinChatMessage({
    required this.chatId,
    required this.messageId,
    this.businessConnectionId,
    this.disableNotification,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be pinned
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Identifier of a message to pin
  final int messageId;

  /// Pass True if it is not necessary to send a notification to all chat
  /// members about the new pinned message. Notifications are always disabled in
  /// channels and private chats.
  final bool? disableNotification;

  @override
  String get methodName => 'pinChatMessage';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_id': messageId,
    'disable_notification': ?disableNotification,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to remove a message from the list of pinned messages in a
/// chat. In private chats and channel direct messages chats, all messages can
/// be unpinned. Conversely, the bot must be an administrator with the
/// 'can_pin_messages' right or the 'can_edit_messages' right to unpin messages
/// in groups and channels respectively. Returns True on success.
final class UnpinChatMessage implements BotApiMethod<bool> {
  /// The call of `unpinChatMessage` with its parameters.
  const UnpinChatMessage({
    required this.chatId,
    this.businessConnectionId,
    this.messageId,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be unpinned
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Identifier of the message to unpin. Required if business_connection_id is
  /// specified. If not specified, the most recent pinned message (by sending
  /// date) will be unpinned.
  final int? messageId;

  @override
  String get methodName => 'unpinChatMessage';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_id': ?messageId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to clear the list of pinned messages in a chat. In private
/// chats and channel direct messages chats, no additional rights are required
/// to unpin all pinned messages. Conversely, the bot must be an administrator
/// with the 'can_pin_messages' right or the 'can_edit_messages' right to unpin
/// all pinned messages in groups and channels respectively. Returns True on
/// success.
final class UnpinAllChatMessages implements BotApiMethod<bool> {
  /// The call of `unpinAllChatMessages` with its parameters.
  const UnpinAllChatMessages({required this.chatId});

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  @override
  String get methodName => 'unpinAllChatMessages';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method for your bot to leave a group, supergroup or channel.
/// Returns True on success.
final class LeaveChat implements BotApiMethod<bool> {
  /// The call of `leaveChat` with its parameters.
  const LeaveChat({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// or channel in the format @username. Channel direct messages chats aren't
  /// supported; leave the corresponding channel instead.
  final Object chatId;

  @override
  String get methodName => 'leaveChat';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get up-to-date information about the chat. Returns a
/// ChatFullInfo object on success.
final class GetChat implements BotApiMethod<ChatFullInfo> {
  /// The call of `getChat` with its parameters.
  const GetChat({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// or channel in the format @username
  final Object chatId;

  @override
  String get methodName => 'getChat';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  ChatFullInfo readResult(Object? json) =>
      ChatFullInfo.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get a list of administrators in a chat. Returns an Array
/// of ChatMember objects.
final class GetChatAdministrators implements BotApiMethod<List<ChatMember>> {
  /// The call of `getChatAdministrators` with its parameters.
  const GetChatAdministrators({required this.chatId, this.returnBots});

  /// Unique identifier for the target chat or username of the target supergroup
  /// or channel in the format @username
  final Object chatId;

  /// Pass True to additionally receive all bots that are administrators of the
  /// chat. By default, bots other than the current bot are omitted.
  final bool? returnBots;

  @override
  String get methodName => 'getChatAdministrators';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'return_bots': ?returnBots,
  };

  @override
  List<ChatMember> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      ChatMember.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to get the number of members in a chat. Returns Integer on
/// success.
final class GetChatMemberCount implements BotApiMethod<int> {
  /// The call of `getChatMemberCount` with its parameters.
  const GetChatMemberCount({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// or channel in the format @username
  final Object chatId;

  @override
  String get methodName => 'getChatMemberCount';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  int readResult(Object? json) => (json! as num).toInt();
}

/// Use this method to get information about a member of a chat. The method is
/// only guaranteed to work for other users if the bot is an administrator in
/// the chat. Returns a ChatMember object on success.
final class GetChatMember implements BotApiMethod<ChatMember> {
  /// The call of `getChatMember` with its parameters.
  const GetChatMember({required this.chatId, required this.userId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// or channel in the format @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  @override
  String get methodName => 'getChatMember';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'user_id': userId};

  @override
  ChatMember readResult(Object? json) =>
      ChatMember.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get the list of backdrops, which can be used as the
/// background of a theme of the screen for sharing a link to a user or a chat.
/// Requires no parameters. Returns a ChatShareThemeBackdrops object.
final class GetChatShareThemeBackdrops
    implements BotApiMethod<ChatShareThemeBackdrops> {
  /// The call of `getChatShareThemeBackdrops` with its parameters.
  const GetChatShareThemeBackdrops();

  @override
  String get methodName => 'getChatShareThemeBackdrops';

  @override
  Map<String, Object?> parameters() => {};

  @override
  ChatShareThemeBackdrops readResult(Object? json) =>
      ChatShareThemeBackdrops.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get the last messages from the personal chat (i.e., the
/// chat currently added to their profile) of a given user. On success, an Array
/// of Message objects is returned.
final class GetUserPersonalChatMessages implements BotApiMethod<List<Message>> {
  /// The call of `getUserPersonalChatMessages` with its parameters.
  const GetUserPersonalChatMessages({
    required this.userId,
    required this.limit,
  });

  /// Unique identifier for the target user
  final int userId;

  /// The maximum number of messages to return; 1-20
  final int limit;

  @override
  String get methodName => 'getUserPersonalChatMessages';

  @override
  Map<String, Object?> parameters() => {'user_id': userId, 'limit': limit};

  @override
  List<Message> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      Message.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to set a new group sticker set for a supergroup. The bot
/// must be an administrator in the chat for this to work and must have the
/// appropriate administrator rights. Use the field can_set_sticker_set
/// optionally returned in getChat requests to check if the bot can use this
/// method. Returns True on success.
final class SetChatStickerSet implements BotApiMethod<bool> {
  /// The call of `setChatStickerSet` with its parameters.
  const SetChatStickerSet({required this.chatId, required this.stickerSetName});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Name of the sticker set to be set as the group sticker set
  final String stickerSetName;

  @override
  String get methodName => 'setChatStickerSet';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'sticker_set_name': stickerSetName,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete a group sticker set from a supergroup. The bot
/// must be an administrator in the chat for this to work and must have the
/// appropriate administrator rights. Use the field can_set_sticker_set
/// optionally returned in getChat requests to check if the bot can use this
/// method. Returns True on success.
final class DeleteChatStickerSet implements BotApiMethod<bool> {
  /// The call of `deleteChatStickerSet` with its parameters.
  const DeleteChatStickerSet({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  @override
  String get methodName => 'deleteChatStickerSet';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get custom emoji stickers, which can be used as a forum
/// topic icon by any user. Requires no parameters. Returns an Array of Sticker
/// objects.
final class GetForumTopicIconStickers implements BotApiMethod<List<Sticker>> {
  /// The call of `getForumTopicIconStickers` with its parameters.
  const GetForumTopicIconStickers();

  @override
  String get methodName => 'getForumTopicIconStickers';

  @override
  Map<String, Object?> parameters() => {};

  @override
  List<Sticker> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      Sticker.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to create a topic in a forum supergroup chat or a private
/// chat with a user. In the case of a supergroup chat the bot must be an
/// administrator in the chat for this to work and must have the
/// can_manage_topics administrator right. In the case of a private chat, a link
/// to the topic can be created in the format
/// https://t.me/&lt;bot_username&gt;/&lt;message_thread_id&gt;; the link opens
/// the topic only for the user. Returns information about the created topic as
/// a ForumTopic object.
final class CreateForumTopic implements BotApiMethod<ForumTopic> {
  /// The call of `createForumTopic` with its parameters.
  const CreateForumTopic({
    required this.chatId,
    required this.name,
    this.iconColor,
    this.iconCustomEmojiId,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Topic name, 1-128 characters
  final String name;

  /// Color of the topic icon in RGB format. Currently, must be one of 7322096
  /// (0x6FB9F0), 16766590 (0xFFD67E), 13338331 (0xCB86DB), 9367192 (0x8EEE98),
  /// 16749490 (0xFF93B2), or 16478047 (0xFB6F5F).
  final int? iconColor;

  /// Unique identifier of the custom emoji shown as the topic icon. Use
  /// getForumTopicIconStickers to get all allowed custom emoji identifiers.
  final String? iconCustomEmojiId;

  @override
  String get methodName => 'createForumTopic';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'name': name,
    'icon_color': ?iconColor,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
  };

  @override
  ForumTopic readResult(Object? json) =>
      ForumTopic.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit the name and icon of a topic in a forum supergroup
/// chat or a private chat with a user. In the case of a supergroup chat the bot
/// must be an administrator in the chat for this to work and must have the
/// can_manage_topics administrator right, unless it is the creator of the
/// topic. Returns True on success.
final class EditForumTopic implements BotApiMethod<bool> {
  /// The call of `editForumTopic` with its parameters.
  const EditForumTopic({
    required this.chatId,
    required this.messageThreadId,
    this.name,
    this.iconCustomEmojiId,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread of the forum topic
  final int messageThreadId;

  /// New topic name, 0-128 characters. If not specified or empty, the current
  /// name of the topic will be kept.
  final String? name;

  /// New unique identifier of the custom emoji shown as the topic icon. Use
  /// getForumTopicIconStickers to get all allowed custom emoji identifiers.
  /// Pass an empty string to remove the icon. If not specified, the current
  /// icon will be kept.
  final String? iconCustomEmojiId;

  @override
  String get methodName => 'editForumTopic';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': messageThreadId,
    'name': ?name,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to close an open topic in a forum supergroup chat. The bot
/// must be an administrator in the chat for this to work and must have the
/// can_manage_topics administrator right, unless it is the creator of the
/// topic. Returns True on success.
final class CloseForumTopic implements BotApiMethod<bool> {
  /// The call of `closeForumTopic` with its parameters.
  const CloseForumTopic({required this.chatId, required this.messageThreadId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread of the forum topic
  final int messageThreadId;

  @override
  String get methodName => 'closeForumTopic';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': messageThreadId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to reopen a closed topic in a forum supergroup chat. The bot
/// must be an administrator in the chat for this to work and must have the
/// can_manage_topics administrator right, unless it is the creator of the
/// topic. Returns True on success.
final class ReopenForumTopic implements BotApiMethod<bool> {
  /// The call of `reopenForumTopic` with its parameters.
  const ReopenForumTopic({required this.chatId, required this.messageThreadId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread of the forum topic
  final int messageThreadId;

  @override
  String get methodName => 'reopenForumTopic';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': messageThreadId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete a forum topic along with all its messages in a
/// forum supergroup chat or a private chat with a user. In the case of a
/// supergroup chat the bot must be an administrator in the chat for this to
/// work and must have the can_delete_messages administrator right. Returns True
/// on success.
final class DeleteForumTopic implements BotApiMethod<bool> {
  /// The call of `deleteForumTopic` with its parameters.
  const DeleteForumTopic({required this.chatId, required this.messageThreadId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread of the forum topic
  final int messageThreadId;

  @override
  String get methodName => 'deleteForumTopic';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': messageThreadId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to clear the list of pinned messages in a forum topic in a
/// forum supergroup chat or a private chat with a user. In the case of a
/// supergroup chat the bot must be an administrator in the chat for this to
/// work and must have the can_pin_messages administrator right in the
/// supergroup. Returns True on success.
final class UnpinAllForumTopicMessages implements BotApiMethod<bool> {
  /// The call of `unpinAllForumTopicMessages` with its parameters.
  const UnpinAllForumTopicMessages({
    required this.chatId,
    required this.messageThreadId,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread of the forum topic
  final int messageThreadId;

  @override
  String get methodName => 'unpinAllForumTopicMessages';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': messageThreadId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to edit the name of the 'General' topic in a forum
/// supergroup chat. The bot must be an administrator in the chat for this to
/// work and must have the can_manage_topics administrator right. Returns True
/// on success.
final class EditGeneralForumTopic implements BotApiMethod<bool> {
  /// The call of `editGeneralForumTopic` with its parameters.
  const EditGeneralForumTopic({required this.chatId, required this.name});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// New topic name, 1-128 characters
  final String name;

  @override
  String get methodName => 'editGeneralForumTopic';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'name': name};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to close an open 'General' topic in a forum supergroup chat.
/// The bot must be an administrator in the chat for this to work and must have
/// the can_manage_topics administrator right. Returns True on success.
final class CloseGeneralForumTopic implements BotApiMethod<bool> {
  /// The call of `closeGeneralForumTopic` with its parameters.
  const CloseGeneralForumTopic({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  @override
  String get methodName => 'closeGeneralForumTopic';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to reopen a closed 'General' topic in a forum supergroup
/// chat. The bot must be an administrator in the chat for this to work and must
/// have the can_manage_topics administrator right. The topic will be
/// automatically unhidden if it was hidden. Returns True on success.
final class ReopenGeneralForumTopic implements BotApiMethod<bool> {
  /// The call of `reopenGeneralForumTopic` with its parameters.
  const ReopenGeneralForumTopic({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  @override
  String get methodName => 'reopenGeneralForumTopic';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to hide the 'General' topic in a forum supergroup chat. The
/// bot must be an administrator in the chat for this to work and must have the
/// can_manage_topics administrator right. The topic will be automatically
/// closed if it was open. Returns True on success.
final class HideGeneralForumTopic implements BotApiMethod<bool> {
  /// The call of `hideGeneralForumTopic` with its parameters.
  const HideGeneralForumTopic({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  @override
  String get methodName => 'hideGeneralForumTopic';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to unhide the 'General' topic in a forum supergroup chat.
/// The bot must be an administrator in the chat for this to work and must have
/// the can_manage_topics administrator right. Returns True on success.
final class UnhideGeneralForumTopic implements BotApiMethod<bool> {
  /// The call of `unhideGeneralForumTopic` with its parameters.
  const UnhideGeneralForumTopic({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  @override
  String get methodName => 'unhideGeneralForumTopic';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to clear the list of pinned messages in a General forum
/// topic. The bot must be an administrator in the chat for this to work and
/// must have the can_pin_messages administrator right in the supergroup.
/// Returns True on success.
final class UnpinAllGeneralForumTopicMessages implements BotApiMethod<bool> {
  /// The call of `unpinAllGeneralForumTopicMessages` with its parameters.
  const UnpinAllGeneralForumTopicMessages({required this.chatId});

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  @override
  String get methodName => 'unpinAllGeneralForumTopicMessages';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send answers to callback queries sent from inline
/// keyboards or rich messages. The answer will be displayed to the user as a
/// notification at the top of the chat screen or as an alert. On success, True
/// is returned.
///
/// Alternatively, the user can be redirected to the specified Game URL. For
/// this option to work, you must first create a game for your bot via
/// @BotFather and accept the terms. Otherwise, you may use links like
/// t.me/your_bot?start=XXXX that open your bot with a parameter.
final class AnswerCallbackQuery implements BotApiMethod<bool> {
  /// The call of `answerCallbackQuery` with its parameters.
  const AnswerCallbackQuery({
    required this.callbackQueryId,
    this.text,
    this.showAlert,
    this.url,
    this.cacheTime,
  });

  /// Unique identifier for the query to be answered
  final String callbackQueryId;

  /// Text of the notification. If not specified, nothing will be shown to the
  /// user, 0-200 characters.
  final String? text;

  /// If True, an alert will be shown by the client instead of a notification at
  /// the top of the chat screen. Defaults to False.
  final bool? showAlert;

  /// URL that will be opened by the user's client. If you have created a Game
  /// and accepted the conditions via @BotFather, specify the URL that opens
  /// your game - note that this will only work if the query comes from a
  /// callback_game button.Otherwise, you may use links like
  /// t.me/your_bot?start=XXXX that open your bot with a parameter.
  final String? url;

  /// The maximum amount of time in seconds that the result of the callback
  /// query may be cached client-side. Defaults to 0.
  final int? cacheTime;

  @override
  String get methodName => 'answerCallbackQuery';

  @override
  Map<String, Object?> parameters() => {
    'callback_query_id': callbackQueryId,
    'text': ?text,
    'show_alert': ?showAlert,
    'url': ?url,
    'cache_time': ?cacheTime,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send an answer to a query from a widget. The query must
/// be answered within 15 seconds. The answer is received only by the widget
/// that sent the query and doesn't change data of the widget; use
/// editMessageWidgetData or editSharedWidgetData to change it. On success, True
/// is returned.
final class AnswerWidgetQuery implements BotApiMethod<bool> {
  /// The call of `answerWidgetQuery` with its parameters.
  const AnswerWidgetQuery({required this.widgetQueryId, this.data});

  /// Unique identifier for the query to be answered
  final String widgetQueryId;

  /// Data to be returned to the widget, 0-1024 bytes
  final String? data;

  @override
  String get methodName => 'answerWidgetQuery';

  @override
  Map<String, Object?> parameters() => {
    'widget_query_id': widgetQueryId,
    'data': ?data,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to reply to a received guest message. On success, a
/// SentGuestMessage object is returned.
final class AnswerGuestQuery implements BotApiMethod<SentGuestMessage> {
  /// The call of `answerGuestQuery` with its parameters.
  const AnswerGuestQuery({required this.guestQueryId, required this.result});

  /// Unique identifier for the query to be answered
  final String guestQueryId;

  /// A JSON-serialized object describing the message to be sent
  final InlineQueryResult result;

  @override
  String get methodName => 'answerGuestQuery';

  @override
  Map<String, Object?> parameters() => {
    'guest_query_id': guestQueryId,
    'result': result.toJson(),
  };

  @override
  SentGuestMessage readResult(Object? json) =>
      SentGuestMessage.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get the list of boosts added to a chat by a user.
/// Requires administrator rights in the chat. Returns a UserChatBoosts object.
final class GetUserChatBoosts implements BotApiMethod<UserChatBoosts> {
  /// The call of `getUserChatBoosts` with its parameters.
  const GetUserChatBoosts({required this.chatId, required this.userId});

  /// Unique identifier for the chat or username of the channel in the format
  /// @username
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  @override
  String get methodName => 'getUserChatBoosts';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId, 'user_id': userId};

  @override
  UserChatBoosts readResult(Object? json) =>
      UserChatBoosts.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get information about the connection of the bot with a
/// business account. Returns a BusinessConnection object on success.
final class GetBusinessConnection implements BotApiMethod<BusinessConnection> {
  /// The call of `getBusinessConnection` with its parameters.
  const GetBusinessConnection({required this.businessConnectionId});

  /// Unique identifier of the business connection
  final String businessConnectionId;

  @override
  String get methodName => 'getBusinessConnection';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
  };

  @override
  BusinessConnection readResult(Object? json) =>
      BusinessConnection.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get the token of a managed bot. Returns the token as
/// String on success.
final class GetManagedBotToken implements BotApiMethod<String> {
  /// The call of `getManagedBotToken` with its parameters.
  const GetManagedBotToken({required this.userId});

  /// User identifier of the managed bot whose token will be returned
  final int userId;

  @override
  String get methodName => 'getManagedBotToken';

  @override
  Map<String, Object?> parameters() => {'user_id': userId};

  @override
  String readResult(Object? json) => json! as String;
}

/// Use this method to revoke the current token of a managed bot and generate a
/// new one. Returns the new token as String on success.
final class ReplaceManagedBotToken implements BotApiMethod<String> {
  /// The call of `replaceManagedBotToken` with its parameters.
  const ReplaceManagedBotToken({required this.userId});

  /// User identifier of the managed bot whose token will be replaced
  final int userId;

  @override
  String get methodName => 'replaceManagedBotToken';

  @override
  Map<String, Object?> parameters() => {'user_id': userId};

  @override
  String readResult(Object? json) => json! as String;
}

/// Use this method to get the access settings of a managed bot. Returns a
/// BotAccessSettings object on success.
final class GetManagedBotAccessSettings
    implements BotApiMethod<BotAccessSettings> {
  /// The call of `getManagedBotAccessSettings` with its parameters.
  const GetManagedBotAccessSettings({required this.userId});

  /// User identifier of the managed bot whose access settings will be returned
  final int userId;

  @override
  String get methodName => 'getManagedBotAccessSettings';

  @override
  Map<String, Object?> parameters() => {'user_id': userId};

  @override
  BotAccessSettings readResult(Object? json) =>
      BotAccessSettings.fromJson(json! as Map<String, Object?>);
}

/// Use this method to change the access settings of a managed bot. Returns True
/// on success.
final class SetManagedBotAccessSettings implements BotApiMethod<bool> {
  /// The call of `setManagedBotAccessSettings` with its parameters.
  const SetManagedBotAccessSettings({
    required this.userId,
    required this.isAccessRestricted,
    this.addedUserIds,
  });

  /// User identifier of the managed bot whose access settings will be changed
  final int userId;

  /// Pass True if only selected users can access the bot. The bot's owner can
  /// always access it.
  final bool isAccessRestricted;

  /// A JSON-serialized list of up to 10 identifiers of users who will have
  /// access to the bot in addition to its owner. Ignored if
  /// is_access_restricted is False.
  final List<int>? addedUserIds;

  @override
  String get methodName => 'setManagedBotAccessSettings';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'is_access_restricted': isAccessRestricted,
    'added_user_ids': ?addedUserIds,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the settings of the bot. Settings that aren't
/// specified remain unchanged. Returns True on success.
final class SetMySettings implements BotApiMethod<bool> {
  /// The call of `setMySettings` with its parameters.
  const SetMySettings({
    this.supportsInlineQueries,
    this.inlineQueryPlaceholder,
    this.needsInlineQueryLocation,
    this.inlineFeedbackShareDenominator,
    this.canJoinGroups,
    this.canReadAllGroupMessages,
    this.canConnectToBusiness,
    this.canManageBots,
    this.supportsGuestQueries,
    this.supportsJoinRequestQueries,
    this.hasTopicsEnabled,
    this.allowsUsersToCreateTopics,
    this.hasTopicSidebar,
    this.canCommunicateWithBots,
    this.callbackQueryMode,
  });

  /// Pass True to enable inline mode for the bot or False to disable it
  final bool? supportsInlineQueries;

  /// New placeholder for inline queries, which is shown in the input field
  /// after the bot's username. Pass an empty string to use the default
  /// placeholder.
  final String? inlineQueryPlaceholder;

  /// Pass True to request the location of the user with every inline query to
  /// the bot or False to stop requesting it
  final bool? needsInlineQueryLocation;

  /// Denominator of the share of chosen inline results received by the bot; the
  /// bot receives 1 out of inline_feedback_share_denominator chosen results.
  /// Must be one of 1, 10, 100, or 1000. Pass 0 to stop receiving chosen inline
  /// results.
  final int? inlineFeedbackShareDenominator;

  /// Pass True to allow adding the bot to groups or False to disallow it
  final bool? canJoinGroups;

  /// Pass True to disable privacy mode for the bot or False to enable it
  final bool? canReadAllGroupMessages;

  /// Pass True to allow connecting the bot to user accounts to manage them or
  /// False to disallow it
  final bool? canConnectToBusiness;

  /// Pass True to allow creating other bots that will be controlled by the bot
  /// or False to disallow it
  final bool? canManageBots;

  /// Pass True to allow guest queries to the bot from chats it isn't a member
  /// of or False to disallow them
  final bool? supportsGuestQueries;

  /// Pass True to allow assigning the bot to process join request queries or
  /// False to disallow it
  final bool? supportsJoinRequestQueries;

  /// Pass True to enable forum topic mode in private chats with the bot or
  /// False to disable it
  final bool? hasTopicsEnabled;

  /// Pass True to allow users to create and delete topics in private chats with
  /// the bot or False to disallow it
  final bool? allowsUsersToCreateTopics;

  /// Pass True to show topics in private chats with the bot in a sidebar or
  /// False to stop showing them in a sidebar
  final bool? hasTopicSidebar;

  /// Pass True to allow the bot to communicate with other bots in groups,
  /// private chats, and through business accounts or False to disallow it
  final bool? canCommunicateWithBots;

  /// Mode in which the bot receives callback queries from buttons in messages
  /// sent by the bot. Must be one of “default” (the field message is always
  /// used and contains an InaccessibleMessage if the message is inaccessible to
  /// the bot), “auto” (the field inline_message_id is used instead of the field
  /// message if the message is inaccessible to the bot; the field message can
  /// still contain an inaccessible message if the message has just been
  /// deleted), or “inline” (the field inline_message_id is always used instead
  /// of the field message).
  final String? callbackQueryMode;

  @override
  String get methodName => 'setMySettings';

  @override
  Map<String, Object?> parameters() => {
    'supports_inline_queries': ?supportsInlineQueries,
    'inline_query_placeholder': ?inlineQueryPlaceholder,
    'needs_inline_query_location': ?needsInlineQueryLocation,
    'inline_feedback_share_denominator': ?inlineFeedbackShareDenominator,
    'can_join_groups': ?canJoinGroups,
    'can_read_all_group_messages': ?canReadAllGroupMessages,
    'can_connect_to_business': ?canConnectToBusiness,
    'can_manage_bots': ?canManageBots,
    'supports_guest_queries': ?supportsGuestQueries,
    'supports_join_request_queries': ?supportsJoinRequestQueries,
    'has_topics_enabled': ?hasTopicsEnabled,
    'allows_users_to_create_topics': ?allowsUsersToCreateTopics,
    'has_topic_sidebar': ?hasTopicSidebar,
    'can_communicate_with_bots': ?canCommunicateWithBots,
    'callback_query_mode': ?callbackQueryMode,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the list of the bot's commands. See this manual
/// for more details about bot commands. Returns True on success.
final class SetMyCommands implements BotApiMethod<bool> {
  /// The call of `setMyCommands` with its parameters.
  const SetMyCommands({required this.commands, this.scope, this.languageCode});

  /// A JSON-serialized list of bot commands to be set as the list of the bot's
  /// commands. At most 100 commands can be specified.
  final List<BotCommand> commands;

  /// A JSON-serialized object, describing scope of users for which the commands
  /// are relevant. Defaults to BotCommandScopeDefault.
  final BotCommandScope? scope;

  /// A two-letter ISO 639-1 language code. If empty, commands will be applied
  /// to all users from the given scope, for whose language there are no
  /// dedicated commands.
  final String? languageCode;

  @override
  String get methodName => 'setMyCommands';

  @override
  Map<String, Object?> parameters() => {
    'commands': [for (final e in commands) e.toJson()],
    'scope': ?scope?.toJson(),
    'language_code': ?languageCode,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete the list of the bot's commands for the given scope
/// and user language. After deletion, higher level commands will be shown to
/// affected users. Returns True on success.
final class DeleteMyCommands implements BotApiMethod<bool> {
  /// The call of `deleteMyCommands` with its parameters.
  const DeleteMyCommands({this.scope, this.languageCode});

  /// A JSON-serialized object, describing scope of users for which the commands
  /// are relevant. Defaults to BotCommandScopeDefault.
  final BotCommandScope? scope;

  /// A two-letter ISO 639-1 language code. If empty, commands will be applied
  /// to all users from the given scope, for whose language there are no
  /// dedicated commands.
  final String? languageCode;

  @override
  String get methodName => 'deleteMyCommands';

  @override
  Map<String, Object?> parameters() => {
    'scope': ?scope?.toJson(),
    'language_code': ?languageCode,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current list of the bot's commands for the given
/// scope and user language. Returns an Array of BotCommand objects. If commands
/// aren't set, an empty list is returned.
final class GetMyCommands implements BotApiMethod<List<BotCommand>> {
  /// The call of `getMyCommands` with its parameters.
  const GetMyCommands({this.scope, this.languageCode});

  /// A JSON-serialized object, describing scope of users. Defaults to
  /// BotCommandScopeDefault.
  final BotCommandScope? scope;

  /// A two-letter ISO 639-1 language code or an empty string
  final String? languageCode;

  @override
  String get methodName => 'getMyCommands';

  @override
  Map<String, Object?> parameters() => {
    'scope': ?scope?.toJson(),
    'language_code': ?languageCode,
  };

  @override
  List<BotCommand> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      BotCommand.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to change the bot's name. Returns True on success.
final class SetMyName implements BotApiMethod<bool> {
  /// The call of `setMyName` with its parameters.
  const SetMyName({this.name, this.languageCode});

  /// New bot name; 0-64 characters. Pass an empty string to remove the
  /// dedicated name for the given language.
  final String? name;

  /// A two-letter ISO 639-1 language code. If empty, the name will be shown to
  /// all users for whose language there is no dedicated name.
  final String? languageCode;

  @override
  String get methodName => 'setMyName';

  @override
  Map<String, Object?> parameters() => {
    'name': ?name,
    'language_code': ?languageCode,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current bot name for the given user language.
/// Returns BotName on success.
final class GetMyName implements BotApiMethod<BotName> {
  /// The call of `getMyName` with its parameters.
  const GetMyName({this.languageCode});

  /// A two-letter ISO 639-1 language code or an empty string
  final String? languageCode;

  @override
  String get methodName => 'getMyName';

  @override
  Map<String, Object?> parameters() => {'language_code': ?languageCode};

  @override
  BotName readResult(Object? json) =>
      BotName.fromJson(json! as Map<String, Object?>);
}

/// Use this method to change the bot's description, which is shown in the chat
/// with the bot if the chat is empty. Returns True on success.
final class SetMyDescription implements BotApiMethod<bool> {
  /// The call of `setMyDescription` with its parameters.
  const SetMyDescription({this.description, this.languageCode});

  /// New bot description; 0-512 characters. Pass an empty string to remove the
  /// dedicated description for the given language.
  final String? description;

  /// A two-letter ISO 639-1 language code. If empty, the description will be
  /// applied to all users for whose language there is no dedicated description.
  final String? languageCode;

  @override
  String get methodName => 'setMyDescription';

  @override
  Map<String, Object?> parameters() => {
    'description': ?description,
    'language_code': ?languageCode,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current bot description for the given user
/// language. Returns BotDescription on success.
final class GetMyDescription implements BotApiMethod<BotDescription> {
  /// The call of `getMyDescription` with its parameters.
  const GetMyDescription({this.languageCode});

  /// A two-letter ISO 639-1 language code or an empty string
  final String? languageCode;

  @override
  String get methodName => 'getMyDescription';

  @override
  Map<String, Object?> parameters() => {'language_code': ?languageCode};

  @override
  BotDescription readResult(Object? json) =>
      BotDescription.fromJson(json! as Map<String, Object?>);
}

/// Use this method to change the bot's short description, which is shown on the
/// bot's profile page and is sent together with the link when users share the
/// bot. Returns True on success.
final class SetMyShortDescription implements BotApiMethod<bool> {
  /// The call of `setMyShortDescription` with its parameters.
  const SetMyShortDescription({this.shortDescription, this.languageCode});

  /// New short description for the bot; 0-120 characters. Pass an empty string
  /// to remove the dedicated short description for the given language.
  final String? shortDescription;

  /// A two-letter ISO 639-1 language code. If empty, the short description will
  /// be applied to all users for whose language there is no dedicated short
  /// description.
  final String? languageCode;

  @override
  String get methodName => 'setMyShortDescription';

  @override
  Map<String, Object?> parameters() => {
    'short_description': ?shortDescription,
    'language_code': ?languageCode,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current bot short description for the given user
/// language. Returns BotShortDescription on success.
final class GetMyShortDescription implements BotApiMethod<BotShortDescription> {
  /// The call of `getMyShortDescription` with its parameters.
  const GetMyShortDescription({this.languageCode});

  /// A two-letter ISO 639-1 language code or an empty string
  final String? languageCode;

  @override
  String get methodName => 'getMyShortDescription';

  @override
  Map<String, Object?> parameters() => {'language_code': ?languageCode};

  @override
  BotShortDescription readResult(Object? json) =>
      BotShortDescription.fromJson(json! as Map<String, Object?>);
}

/// Changes the profile photo of the bot. Returns True on success.
final class SetMyProfilePhoto implements BotApiMethod<bool> {
  /// The call of `setMyProfilePhoto` with its parameters.
  const SetMyProfilePhoto({required this.photo});

  /// The new profile photo to set
  final InputProfilePhoto photo;

  @override
  String get methodName => 'setMyProfilePhoto';

  @override
  Map<String, Object?> parameters() => {'photo': photo.toJson()};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Removes the profile photo of the bot. Requires no parameters. Returns True
/// on success.
final class RemoveMyProfilePhoto implements BotApiMethod<bool> {
  /// The call of `removeMyProfilePhoto` with its parameters.
  const RemoveMyProfilePhoto();

  @override
  String get methodName => 'removeMyProfilePhoto';

  @override
  Map<String, Object?> parameters() => {};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the bot's menu button in a private chat, or the
/// default menu button. Returns True on success.
final class SetChatMenuButton implements BotApiMethod<bool> {
  /// The call of `setChatMenuButton` with its parameters.
  const SetChatMenuButton({this.chatId, this.menuButton});

  /// Unique identifier for the target private chat. If not specified, the bot's
  /// default menu button will be changed.
  final int? chatId;

  /// A JSON-serialized object for the bot's new menu button. Defaults to
  /// MenuButtonDefault.
  final MenuButton? menuButton;

  @override
  String get methodName => 'setChatMenuButton';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': ?chatId,
    'menu_button': ?menuButton?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current value of the bot's menu button in a
/// private chat, or the default menu button. Returns MenuButton on success.
final class GetChatMenuButton implements BotApiMethod<MenuButton> {
  /// The call of `getChatMenuButton` with its parameters.
  const GetChatMenuButton({this.chatId});

  /// Unique identifier for the target private chat. If not specified, the bot's
  /// default menu button will be returned.
  final int? chatId;

  @override
  String get methodName => 'getChatMenuButton';

  @override
  Map<String, Object?> parameters() => {'chat_id': ?chatId};

  @override
  MenuButton readResult(Object? json) =>
      MenuButton.fromJson(json! as Map<String, Object?>);
}

/// Use this method to change the default administrator rights requested by the
/// bot when it's added as an administrator to groups or channels. These rights
/// will be suggested to users, but they are free to modify the list before
/// adding the bot. Returns True on success.
final class SetMyDefaultAdministratorRights implements BotApiMethod<bool> {
  /// The call of `setMyDefaultAdministratorRights` with its parameters.
  const SetMyDefaultAdministratorRights({this.rights, this.forChannels});

  /// A JSON-serialized object describing new default administrator rights. If
  /// not specified, the default administrator rights will be cleared.
  final ChatAdministratorRights? rights;

  /// Pass True to change the default administrator rights of the bot in
  /// channels. Otherwise, the default administrator rights of the bot for
  /// groups and supergroups will be changed.
  final bool? forChannels;

  @override
  String get methodName => 'setMyDefaultAdministratorRights';

  @override
  Map<String, Object?> parameters() => {
    'rights': ?rights?.toJson(),
    'for_channels': ?forChannels,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to get the current default administrator rights of the bot.
/// Returns ChatAdministratorRights on success.
final class GetMyDefaultAdministratorRights
    implements BotApiMethod<ChatAdministratorRights> {
  /// The call of `getMyDefaultAdministratorRights` with its parameters.
  const GetMyDefaultAdministratorRights({this.forChannels});

  /// Pass True to get the default administrator rights of the bot in channels.
  /// Otherwise, the default administrator rights of the bot for groups and
  /// supergroups will be returned.
  final bool? forChannels;

  @override
  String get methodName => 'getMyDefaultAdministratorRights';

  @override
  Map<String, Object?> parameters() => {'for_channels': ?forChannels};

  @override
  ChatAdministratorRights readResult(Object? json) =>
      ChatAdministratorRights.fromJson(json! as Map<String, Object?>);
}

/// Returns the list of gifts that can be sent by the bot to users and channel
/// chats. Requires no parameters. Returns a Gifts object.
final class GetAvailableGifts implements BotApiMethod<Gifts> {
  /// The call of `getAvailableGifts` with its parameters.
  const GetAvailableGifts();

  @override
  String get methodName => 'getAvailableGifts';

  @override
  Map<String, Object?> parameters() => {};

  @override
  Gifts readResult(Object? json) =>
      Gifts.fromJson(json! as Map<String, Object?>);
}

/// Sends a gift to the given user or channel chat. The gift can't be converted
/// to Telegram Stars by the receiver. Returns True on success.
final class SendGift implements BotApiMethod<bool> {
  /// The call of `sendGift` with its parameters.
  const SendGift({
    required this.giftId,
    this.userId,
    this.chatId,
    this.payForUpgrade,
    this.text,
    this.textParseMode,
    this.textEntities,
  });

  /// Required if chat_id is not specified. Unique identifier of the target user
  /// who will receive the gift.
  final int? userId;

  /// Required if user_id is not specified. Unique identifier for the chat that
  /// will receive the gift or username of the channel in the format @username.
  final Object? chatId;

  /// Identifier of the gift; limited gifts can't be sent to channel chats
  final String giftId;

  /// Pass True to pay for the gift upgrade from the bot's balance, thereby
  /// making the upgrade free for the receiver
  final bool? payForUpgrade;

  /// Text that will be shown along with the gift; 0-128 characters
  final String? text;

  /// Mode for parsing entities in the text. See formatting options for more
  /// details. Entities other than “bold”, “italic”, “underline”,
  /// “strikethrough”, “spoiler”, “custom_emoji”, and “date_time” are ignored.
  final String? textParseMode;

  /// A JSON-serialized list of special entities that appear in the gift text.
  /// It can be specified instead of text_parse_mode. Entities other than
  /// “bold”, “italic”, “underline”, “strikethrough”, “spoiler”, “custom_emoji”,
  /// and “date_time” are ignored.
  final List<MessageEntity>? textEntities;

  @override
  String get methodName => 'sendGift';

  @override
  Map<String, Object?> parameters() => {
    'user_id': ?userId,
    'chat_id': ?chatId,
    'gift_id': giftId,
    'pay_for_upgrade': ?payForUpgrade,
    'text': ?text,
    'text_parse_mode': ?textParseMode,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Gifts a Telegram Premium subscription to the given user. Returns True on
/// success.
final class GiftPremiumSubscription implements BotApiMethod<bool> {
  /// The call of `giftPremiumSubscription` with its parameters.
  const GiftPremiumSubscription({
    required this.userId,
    required this.monthCount,
    required this.starCount,
    this.text,
    this.textParseMode,
    this.textEntities,
  });

  /// Unique identifier of the target user who will receive a Telegram Premium
  /// subscription
  final int userId;

  /// Number of months the Telegram Premium subscription will be active for the
  /// user; must be one of 3, 6, or 12
  final int monthCount;

  /// Number of Telegram Stars to pay for the Telegram Premium subscription;
  /// must be 1000 for 3 months, 1500 for 6 months, and 2500 for 12 months
  final int starCount;

  /// Text that will be shown along with the service message about the
  /// subscription; 0-128 characters
  final String? text;

  /// Mode for parsing entities in the text. See formatting options for more
  /// details. Entities other than “bold”, “italic”, “underline”,
  /// “strikethrough”, “spoiler”, “custom_emoji”, and “date_time” are ignored.
  final String? textParseMode;

  /// A JSON-serialized list of special entities that appear in the gift text.
  /// It can be specified instead of text_parse_mode. Entities other than
  /// “bold”, “italic”, “underline”, “strikethrough”, “spoiler”, “custom_emoji”,
  /// and “date_time” are ignored.
  final List<MessageEntity>? textEntities;

  @override
  String get methodName => 'giftPremiumSubscription';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'month_count': monthCount,
    'star_count': starCount,
    'text': ?text,
    'text_parse_mode': ?textParseMode,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Verifies a user on behalf of the organization which is represented by the
/// bot. Returns True on success.
final class VerifyUser implements BotApiMethod<bool> {
  /// The call of `verifyUser` with its parameters.
  const VerifyUser({
    required this.userId,
    this.customDescription,
    this.customDescriptionParseMode,
    this.customDescriptionEntities,
  });

  /// Unique identifier of the target user
  final int userId;

  /// Custom description for the verification; 0-70 characters. Must be empty if
  /// the organization isn't allowed to provide a custom verification
  /// description.
  final String? customDescription;

  /// Mode for parsing entities in the custom description. See formatting
  /// options for more details. Only “text_link” entities are supported.
  final String? customDescriptionParseMode;

  /// A JSON-serialized list of special entities that appear in the custom
  /// description, which can be specified instead of
  /// custom_description_parse_mode. Only “text_link” entities are supported.
  final List<MessageEntity>? customDescriptionEntities;

  @override
  String get methodName => 'verifyUser';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'custom_description': ?customDescription,
    'custom_description_parse_mode': ?customDescriptionParseMode,
    if (customDescriptionEntities case final customDescriptionEntities?)
      'custom_description_entities': [
        for (final e in customDescriptionEntities) e.toJson(),
      ],
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Verifies a chat on behalf of the organization which is represented by the
/// bot. Returns True on success.
final class VerifyChat implements BotApiMethod<bool> {
  /// The call of `verifyChat` with its parameters.
  const VerifyChat({
    required this.chatId,
    this.customDescription,
    this.customDescriptionParseMode,
    this.customDescriptionEntities,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username. Channel direct messages
  /// chats can't be verified.
  final Object chatId;

  /// Custom description for the verification; 0-70 characters. Must be empty if
  /// the organization isn't allowed to provide a custom verification
  /// description.
  final String? customDescription;

  /// Mode for parsing entities in the custom description. See formatting
  /// options for more details. Only “text_link” entities are supported.
  final String? customDescriptionParseMode;

  /// A JSON-serialized list of special entities that appear in the custom
  /// description, which can be specified instead of
  /// custom_description_parse_mode. Only “text_link” entities are supported.
  final List<MessageEntity>? customDescriptionEntities;

  @override
  String get methodName => 'verifyChat';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'custom_description': ?customDescription,
    'custom_description_parse_mode': ?customDescriptionParseMode,
    if (customDescriptionEntities case final customDescriptionEntities?)
      'custom_description_entities': [
        for (final e in customDescriptionEntities) e.toJson(),
      ],
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Removes verification from a user who is currently verified on behalf of the
/// organization represented by the bot. Returns True on success.
final class RemoveUserVerification implements BotApiMethod<bool> {
  /// The call of `removeUserVerification` with its parameters.
  const RemoveUserVerification({required this.userId});

  /// Unique identifier of the target user
  final int userId;

  @override
  String get methodName => 'removeUserVerification';

  @override
  Map<String, Object?> parameters() => {'user_id': userId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Removes verification from a chat that is currently verified on behalf of the
/// organization represented by the bot. Returns True on success.
final class RemoveChatVerification implements BotApiMethod<bool> {
  /// The call of `removeChatVerification` with its parameters.
  const RemoveChatVerification({required this.chatId});

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  @override
  String get methodName => 'removeChatVerification';

  @override
  Map<String, Object?> parameters() => {'chat_id': chatId};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Marks an incoming message as read on behalf of a business account. Requires
/// the can_read_messages business bot right. Returns True on success.
final class ReadBusinessMessage implements BotApiMethod<bool> {
  /// The call of `readBusinessMessage` with its parameters.
  const ReadBusinessMessage({
    required this.businessConnectionId,
    required this.chatId,
    required this.messageId,
  });

  /// Unique identifier of the business connection on behalf of which to read
  /// the message
  final String businessConnectionId;

  /// Unique identifier of the chat in which the message was received. The chat
  /// must have been active in the last 24 hours.
  final int chatId;

  /// Unique identifier of the message to mark as read
  final int messageId;

  @override
  String get methodName => 'readBusinessMessage';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'chat_id': chatId,
    'message_id': messageId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Deletes messages on behalf of a business account. Requires the
/// can_delete_sent_messages business bot right to delete messages sent by the
/// bot itself, or the can_delete_all_messages business bot right to delete any
/// message. Returns True on success.
final class DeleteBusinessMessages implements BotApiMethod<bool> {
  /// The call of `deleteBusinessMessages` with its parameters.
  const DeleteBusinessMessages({
    required this.businessConnectionId,
    required this.messageIds,
  });

  /// Unique identifier of the business connection on behalf of which to delete
  /// the messages
  final String businessConnectionId;

  /// A JSON-serialized list of 1-100 identifiers of messages to delete. All
  /// messages must be from the same chat. See deleteMessage for limitations on
  /// which messages can be deleted.
  final List<int> messageIds;

  @override
  String get methodName => 'deleteBusinessMessages';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'message_ids': messageIds,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Changes the first and last name of a managed business account. Requires the
/// can_edit_name business bot right. Returns True on success.
final class SetBusinessAccountName implements BotApiMethod<bool> {
  /// The call of `setBusinessAccountName` with its parameters.
  const SetBusinessAccountName({
    required this.businessConnectionId,
    required this.firstName,
    this.lastName,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// The new value of the first name for the business account; 1-64 characters
  final String firstName;

  /// The new value of the last name for the business account; 0-64 characters
  final String? lastName;

  @override
  String get methodName => 'setBusinessAccountName';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'first_name': firstName,
    'last_name': ?lastName,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Changes the username of a managed business account. Requires the
/// can_edit_username business bot right. Returns True on success.
final class SetBusinessAccountUsername implements BotApiMethod<bool> {
  /// The call of `setBusinessAccountUsername` with its parameters.
  const SetBusinessAccountUsername({
    required this.businessConnectionId,
    this.username,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// The new value of the username for the business account; 0-32 characters
  final String? username;

  @override
  String get methodName => 'setBusinessAccountUsername';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'username': ?username,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Changes the bio of a managed business account. Requires the can_edit_bio
/// business bot right. Returns True on success.
final class SetBusinessAccountBio implements BotApiMethod<bool> {
  /// The call of `setBusinessAccountBio` with its parameters.
  const SetBusinessAccountBio({required this.businessConnectionId, this.bio});

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// The new value of the bio for the business account; 0-140 characters
  final String? bio;

  @override
  String get methodName => 'setBusinessAccountBio';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'bio': ?bio,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Changes the profile photo of a managed business account. Requires the
/// can_edit_profile_photo business bot right. Returns True on success.
final class SetBusinessAccountProfilePhoto implements BotApiMethod<bool> {
  /// The call of `setBusinessAccountProfilePhoto` with its parameters.
  const SetBusinessAccountProfilePhoto({
    required this.businessConnectionId,
    required this.photo,
    this.isPublic,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// The new profile photo to set
  final InputProfilePhoto photo;

  /// Pass True to set the public photo, which will be visible even if the main
  /// photo is hidden by the business account's privacy settings. An account can
  /// have only one public photo.
  final bool? isPublic;

  @override
  String get methodName => 'setBusinessAccountProfilePhoto';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'photo': photo.toJson(),
    'is_public': ?isPublic,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Removes the current profile photo of a managed business account. Requires
/// the can_edit_profile_photo business bot right. Returns True on success.
final class RemoveBusinessAccountProfilePhoto implements BotApiMethod<bool> {
  /// The call of `removeBusinessAccountProfilePhoto` with its parameters.
  const RemoveBusinessAccountProfilePhoto({
    required this.businessConnectionId,
    this.isPublic,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Pass True to remove the public photo, which is visible even if the main
  /// photo is hidden by the business account's privacy settings. After the main
  /// photo is removed, the previous profile photo (if present) becomes the main
  /// photo.
  final bool? isPublic;

  @override
  String get methodName => 'removeBusinessAccountProfilePhoto';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'is_public': ?isPublic,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Changes the privacy settings pertaining to incoming gifts in a managed
/// business account. Requires the can_change_gift_settings business bot right.
/// Returns True on success.
final class SetBusinessAccountGiftSettings implements BotApiMethod<bool> {
  /// The call of `setBusinessAccountGiftSettings` with its parameters.
  const SetBusinessAccountGiftSettings({
    required this.businessConnectionId,
    required this.showGiftButton,
    required this.acceptedGiftTypes,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Pass True if a button for sending a gift to the user or by the business
  /// account must always be shown in the input field
  final bool showGiftButton;

  /// Types of gifts accepted by the business account
  final AcceptedGiftTypes acceptedGiftTypes;

  @override
  String get methodName => 'setBusinessAccountGiftSettings';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'show_gift_button': showGiftButton,
    'accepted_gift_types': acceptedGiftTypes.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Returns the amount of Telegram Stars owned by a managed business account.
/// Requires the can_view_gifts_and_stars business bot right. Returns StarAmount
/// on success.
final class GetBusinessAccountStarBalance implements BotApiMethod<StarAmount> {
  /// The call of `getBusinessAccountStarBalance` with its parameters.
  const GetBusinessAccountStarBalance({required this.businessConnectionId});

  /// Unique identifier of the business connection
  final String businessConnectionId;

  @override
  String get methodName => 'getBusinessAccountStarBalance';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
  };

  @override
  StarAmount readResult(Object? json) =>
      StarAmount.fromJson(json! as Map<String, Object?>);
}

/// Transfers Telegram Stars from the business account balance to the bot's
/// balance. Requires the can_transfer_stars business bot right. Returns True on
/// success.
final class TransferBusinessAccountStars implements BotApiMethod<bool> {
  /// The call of `transferBusinessAccountStars` with its parameters.
  const TransferBusinessAccountStars({
    required this.businessConnectionId,
    required this.starCount,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Number of Telegram Stars to transfer; 1-10000
  final int starCount;

  @override
  String get methodName => 'transferBusinessAccountStars';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'star_count': starCount,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Returns the gifts received and owned by a managed business account. Requires
/// the can_view_gifts_and_stars business bot right. Returns OwnedGifts on
/// success.
final class GetBusinessAccountGifts implements BotApiMethod<OwnedGifts> {
  /// The call of `getBusinessAccountGifts` with its parameters.
  const GetBusinessAccountGifts({
    required this.businessConnectionId,
    this.excludeUnsaved,
    this.excludeSaved,
    this.excludeUnlimited,
    this.excludeLimitedUpgradable,
    this.excludeLimitedNonUpgradable,
    this.excludeUnique,
    this.excludeFromBlockchain,
    this.sortByPrice,
    this.offset,
    this.limit,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Pass True to exclude gifts that aren't saved to the account's profile page
  final bool? excludeUnsaved;

  /// Pass True to exclude gifts that are saved to the account's profile page
  final bool? excludeSaved;

  /// Pass True to exclude gifts that can be purchased an unlimited number of
  /// times
  final bool? excludeUnlimited;

  /// Pass True to exclude gifts that can be purchased a limited number of times
  /// and can be upgraded to unique
  final bool? excludeLimitedUpgradable;

  /// Pass True to exclude gifts that can be purchased a limited number of times
  /// and can't be upgraded to unique
  final bool? excludeLimitedNonUpgradable;

  /// Pass True to exclude unique gifts
  final bool? excludeUnique;

  /// Pass True to exclude gifts that were assigned from the TON blockchain and
  /// can't be resold or transferred in Telegram
  final bool? excludeFromBlockchain;

  /// Pass True to sort results by gift price instead of send date. Sorting is
  /// applied before pagination.
  final bool? sortByPrice;

  /// Offset of the first entry to return as received from the previous request;
  /// use an empty string to get the first chunk of results
  final String? offset;

  /// The maximum number of gifts to be returned; 1-100. Defaults to 100.
  final int? limit;

  @override
  String get methodName => 'getBusinessAccountGifts';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'exclude_unsaved': ?excludeUnsaved,
    'exclude_saved': ?excludeSaved,
    'exclude_unlimited': ?excludeUnlimited,
    'exclude_limited_upgradable': ?excludeLimitedUpgradable,
    'exclude_limited_non_upgradable': ?excludeLimitedNonUpgradable,
    'exclude_unique': ?excludeUnique,
    'exclude_from_blockchain': ?excludeFromBlockchain,
    'sort_by_price': ?sortByPrice,
    'offset': ?offset,
    'limit': ?limit,
  };

  @override
  OwnedGifts readResult(Object? json) =>
      OwnedGifts.fromJson(json! as Map<String, Object?>);
}

/// Returns the gifts owned and hosted by a user. Returns OwnedGifts on success.
final class GetUserGifts implements BotApiMethod<OwnedGifts> {
  /// The call of `getUserGifts` with its parameters.
  const GetUserGifts({
    required this.userId,
    this.excludeUnlimited,
    this.excludeLimitedUpgradable,
    this.excludeLimitedNonUpgradable,
    this.excludeFromBlockchain,
    this.excludeUnique,
    this.sortByPrice,
    this.offset,
    this.limit,
  });

  /// Unique identifier of the user
  final int userId;

  /// Pass True to exclude gifts that can be purchased an unlimited number of
  /// times
  final bool? excludeUnlimited;

  /// Pass True to exclude gifts that can be purchased a limited number of times
  /// and can be upgraded to unique
  final bool? excludeLimitedUpgradable;

  /// Pass True to exclude gifts that can be purchased a limited number of times
  /// and can't be upgraded to unique
  final bool? excludeLimitedNonUpgradable;

  /// Pass True to exclude gifts that were assigned from the TON blockchain and
  /// can't be resold or transferred in Telegram
  final bool? excludeFromBlockchain;

  /// Pass True to exclude unique gifts
  final bool? excludeUnique;

  /// Pass True to sort results by gift price instead of send date. Sorting is
  /// applied before pagination.
  final bool? sortByPrice;

  /// Offset of the first entry to return as received from the previous request;
  /// use an empty string to get the first chunk of results
  final String? offset;

  /// The maximum number of gifts to be returned; 1-100. Defaults to 100.
  final int? limit;

  @override
  String get methodName => 'getUserGifts';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'exclude_unlimited': ?excludeUnlimited,
    'exclude_limited_upgradable': ?excludeLimitedUpgradable,
    'exclude_limited_non_upgradable': ?excludeLimitedNonUpgradable,
    'exclude_from_blockchain': ?excludeFromBlockchain,
    'exclude_unique': ?excludeUnique,
    'sort_by_price': ?sortByPrice,
    'offset': ?offset,
    'limit': ?limit,
  };

  @override
  OwnedGifts readResult(Object? json) =>
      OwnedGifts.fromJson(json! as Map<String, Object?>);
}

/// Returns the gifts owned by a chat. Returns OwnedGifts on success.
final class GetChatGifts implements BotApiMethod<OwnedGifts> {
  /// The call of `getChatGifts` with its parameters.
  const GetChatGifts({
    required this.chatId,
    this.excludeUnsaved,
    this.excludeSaved,
    this.excludeUnlimited,
    this.excludeLimitedUpgradable,
    this.excludeLimitedNonUpgradable,
    this.excludeFromBlockchain,
    this.excludeUnique,
    this.sortByPrice,
    this.offset,
    this.limit,
  });

  /// Unique identifier for the target chat or username of the target channel in
  /// the format @username
  final Object chatId;

  /// Pass True to exclude gifts that aren't saved to the chat's profile page.
  /// Always True, unless the bot has the can_post_messages administrator right
  /// in the channel.
  final bool? excludeUnsaved;

  /// Pass True to exclude gifts that are saved to the chat's profile page.
  /// Always False, unless the bot has the can_post_messages administrator right
  /// in the channel.
  final bool? excludeSaved;

  /// Pass True to exclude gifts that can be purchased an unlimited number of
  /// times
  final bool? excludeUnlimited;

  /// Pass True to exclude gifts that can be purchased a limited number of times
  /// and can be upgraded to unique
  final bool? excludeLimitedUpgradable;

  /// Pass True to exclude gifts that can be purchased a limited number of times
  /// and can't be upgraded to unique
  final bool? excludeLimitedNonUpgradable;

  /// Pass True to exclude gifts that were assigned from the TON blockchain and
  /// can't be resold or transferred in Telegram
  final bool? excludeFromBlockchain;

  /// Pass True to exclude unique gifts
  final bool? excludeUnique;

  /// Pass True to sort results by gift price instead of send date. Sorting is
  /// applied before pagination.
  final bool? sortByPrice;

  /// Offset of the first entry to return as received from the previous request;
  /// use an empty string to get the first chunk of results
  final String? offset;

  /// The maximum number of gifts to be returned; 1-100. Defaults to 100.
  final int? limit;

  @override
  String get methodName => 'getChatGifts';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'exclude_unsaved': ?excludeUnsaved,
    'exclude_saved': ?excludeSaved,
    'exclude_unlimited': ?excludeUnlimited,
    'exclude_limited_upgradable': ?excludeLimitedUpgradable,
    'exclude_limited_non_upgradable': ?excludeLimitedNonUpgradable,
    'exclude_from_blockchain': ?excludeFromBlockchain,
    'exclude_unique': ?excludeUnique,
    'sort_by_price': ?sortByPrice,
    'offset': ?offset,
    'limit': ?limit,
  };

  @override
  OwnedGifts readResult(Object? json) =>
      OwnedGifts.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get information about a unique gift by its name. Returns
/// a UniqueGift object on success.
final class GetUniqueGift implements BotApiMethod<UniqueGift> {
  /// The call of `getUniqueGift` with its parameters.
  const GetUniqueGift({required this.name});

  /// Unique name of the gift
  final String name;

  @override
  String get methodName => 'getUniqueGift';

  @override
  Map<String, Object?> parameters() => {'name': name};

  @override
  UniqueGift readResult(Object? json) =>
      UniqueGift.fromJson(json! as Map<String, Object?>);
}

/// Converts a given regular gift to Telegram Stars. Requires the
/// can_convert_gifts_to_stars business bot right. Returns True on success.
final class ConvertGiftToStars implements BotApiMethod<bool> {
  /// The call of `convertGiftToStars` with its parameters.
  const ConvertGiftToStars({
    required this.businessConnectionId,
    required this.ownedGiftId,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the regular gift that should be converted to Telegram
  /// Stars
  final String ownedGiftId;

  @override
  String get methodName => 'convertGiftToStars';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'owned_gift_id': ownedGiftId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Upgrades a given regular gift to a unique gift. Requires the
/// can_transfer_and_upgrade_gifts business bot right. Additionally requires the
/// can_transfer_stars business bot right if the upgrade is paid. Returns True
/// on success.
final class UpgradeGift implements BotApiMethod<bool> {
  /// The call of `upgradeGift` with its parameters.
  const UpgradeGift({
    required this.businessConnectionId,
    required this.ownedGiftId,
    this.keepOriginalDetails,
    this.starCount,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the regular gift that should be upgraded to a unique
  /// one
  final String ownedGiftId;

  /// Pass True to keep the original gift text, sender and receiver in the
  /// upgraded gift
  final bool? keepOriginalDetails;

  /// The amount of Telegram Stars that will be paid for the upgrade from the
  /// business account balance. If gift.prepaid_upgrade_star_count &gt; 0, then
  /// pass 0; otherwise, the can_transfer_stars business bot right is required
  /// and gift.upgrade_star_count must be passed.
  final int? starCount;

  @override
  String get methodName => 'upgradeGift';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'owned_gift_id': ownedGiftId,
    'keep_original_details': ?keepOriginalDetails,
    'star_count': ?starCount,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Transfers an owned unique gift to another user. Requires the
/// can_transfer_and_upgrade_gifts business bot right. Requires the
/// can_transfer_stars business bot right if the transfer is paid. Returns True
/// on success.
final class TransferGift implements BotApiMethod<bool> {
  /// The call of `transferGift` with its parameters.
  const TransferGift({
    required this.businessConnectionId,
    required this.ownedGiftId,
    required this.newOwnerChatId,
    this.starCount,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the unique gift that should be transferred
  final String ownedGiftId;

  /// Unique identifier of the chat which will own the gift. The chat must have
  /// been active in the last 24 hours.
  final int newOwnerChatId;

  /// The amount of Telegram Stars that will be paid for the transfer from the
  /// business account balance. If positive, then the can_transfer_stars
  /// business bot right is required.
  final int? starCount;

  @override
  String get methodName => 'transferGift';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'owned_gift_id': ownedGiftId,
    'new_owner_chat_id': newOwnerChatId,
    'star_count': ?starCount,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Deletes a regular gift owned by a managed business account without receiving
/// Telegram Stars for it. Requires the can_convert_gifts_to_stars business bot
/// right. The gift can be deleted only if it isn't limited (the field
/// total_count of the Gift is omitted) and wasn't refunded. Returns True on
/// success.
final class DeleteBusinessAccountGift implements BotApiMethod<bool> {
  /// The call of `deleteBusinessAccountGift` with its parameters.
  const DeleteBusinessAccountGift({
    required this.businessConnectionId,
    required this.ownedGiftId,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the regular gift that should be deleted
  final String ownedGiftId;

  @override
  String get methodName => 'deleteBusinessAccountGift';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'owned_gift_id': ownedGiftId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Posts a story on behalf of a managed business account. Requires the
/// can_manage_stories business bot right. Returns Story on success.
final class PostStory implements BotApiMethod<Story> {
  /// The call of `postStory` with its parameters.
  const PostStory({
    required this.businessConnectionId,
    required this.content,
    required this.activePeriod,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.areas,
    this.postToChatPage,
    this.protectContent,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Content of the story
  final InputStoryContent content;

  /// Period after which the story is moved to the archive, in seconds; must be
  /// one of 6 * 3600, 12 * 3600, 86400, or 2 * 86400
  final int activePeriod;

  /// Caption of the story, 0-2048 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the story caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// A JSON-serialized list of clickable areas to be shown on the story
  final List<StoryArea>? areas;

  /// Pass True to keep the story accessible after it expires
  final bool? postToChatPage;

  /// Pass True if the content of the story must be protected from forwarding
  /// and screenshotting
  final bool? protectContent;

  @override
  String get methodName => 'postStory';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'content': content.toJson(),
    'active_period': activePeriod,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    if (areas case final areas?) 'areas': [for (final e in areas) e.toJson()],
    'post_to_chat_page': ?postToChatPage,
    'protect_content': ?protectContent,
  };

  @override
  Story readResult(Object? json) =>
      Story.fromJson(json! as Map<String, Object?>);
}

/// Reposts a story on behalf of a business account from another business
/// account. Both business accounts must be managed by the same bot, and the
/// story on the source account must have been posted (or reposted) by the bot.
/// Requires the can_manage_stories business bot right for both business
/// accounts. Returns Story on success.
final class RepostStory implements BotApiMethod<Story> {
  /// The call of `repostStory` with its parameters.
  const RepostStory({
    required this.businessConnectionId,
    required this.fromChatId,
    required this.fromStoryId,
    required this.activePeriod,
    this.postToChatPage,
    this.protectContent,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the chat which posted the story that should be
  /// reposted
  final int fromChatId;

  /// Unique identifier of the story that should be reposted
  final int fromStoryId;

  /// Period after which the story is moved to the archive, in seconds; must be
  /// one of 6 * 3600, 12 * 3600, 86400, or 2 * 86400
  final int activePeriod;

  /// Pass True to keep the story accessible after it expires
  final bool? postToChatPage;

  /// Pass True if the content of the story must be protected from forwarding
  /// and screenshotting
  final bool? protectContent;

  @override
  String get methodName => 'repostStory';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'from_chat_id': fromChatId,
    'from_story_id': fromStoryId,
    'active_period': activePeriod,
    'post_to_chat_page': ?postToChatPage,
    'protect_content': ?protectContent,
  };

  @override
  Story readResult(Object? json) =>
      Story.fromJson(json! as Map<String, Object?>);
}

/// Edits a story previously posted by the bot on behalf of a managed business
/// account. Requires the can_manage_stories business bot right. Returns Story
/// on success.
final class EditStory implements BotApiMethod<Story> {
  /// The call of `editStory` with its parameters.
  const EditStory({
    required this.businessConnectionId,
    required this.storyId,
    required this.content,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.areas,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the story to edit
  final int storyId;

  /// Content of the story
  final InputStoryContent content;

  /// Caption of the story, 0-2048 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the story caption. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// A JSON-serialized list of clickable areas to be shown on the story
  final List<StoryArea>? areas;

  @override
  String get methodName => 'editStory';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'story_id': storyId,
    'content': content.toJson(),
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    if (areas case final areas?) 'areas': [for (final e in areas) e.toJson()],
  };

  @override
  Story readResult(Object? json) =>
      Story.fromJson(json! as Map<String, Object?>);
}

/// Deletes a story previously posted by the bot on behalf of a managed business
/// account. Requires the can_manage_stories business bot right. Returns True on
/// success.
final class DeleteStory implements BotApiMethod<bool> {
  /// The call of `deleteStory` with its parameters.
  const DeleteStory({
    required this.businessConnectionId,
    required this.storyId,
  });

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Unique identifier of the story to delete
  final int storyId;

  @override
  String get methodName => 'deleteStory';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'story_id': storyId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set the result of an interaction with a Web App and send
/// a corresponding message on behalf of the user to the chat from which the
/// query originated. On success, a SentWebAppMessage object is returned.
final class AnswerWebAppQuery implements BotApiMethod<SentWebAppMessage> {
  /// The call of `answerWebAppQuery` with its parameters.
  const AnswerWebAppQuery({required this.webAppQueryId, required this.result});

  /// Unique identifier for the query to be answered
  final String webAppQueryId;

  /// A JSON-serialized object describing the message to be sent
  final InlineQueryResult result;

  @override
  String get methodName => 'answerWebAppQuery';

  @override
  Map<String, Object?> parameters() => {
    'web_app_query_id': webAppQueryId,
    'result': result.toJson(),
  };

  @override
  SentWebAppMessage readResult(Object? json) =>
      SentWebAppMessage.fromJson(json! as Map<String, Object?>);
}

/// Stores a message that can be sent by a user of a Mini App. Returns a
/// PreparedInlineMessage object.
final class SavePreparedInlineMessage
    implements BotApiMethod<PreparedInlineMessage> {
  /// The call of `savePreparedInlineMessage` with its parameters.
  const SavePreparedInlineMessage({
    required this.userId,
    required this.result,
    this.allowUserChats,
    this.allowBotChats,
    this.allowGroupChats,
    this.allowChannelChats,
  });

  /// Unique identifier of the target user that can use the prepared message
  final int userId;

  /// A JSON-serialized object describing the message to be sent
  final InlineQueryResult result;

  /// Pass True if the message can be sent to private chats with users
  final bool? allowUserChats;

  /// Pass True if the message can be sent to private chats with bots
  final bool? allowBotChats;

  /// Pass True if the message can be sent to group and supergroup chats
  final bool? allowGroupChats;

  /// Pass True if the message can be sent to channel chats
  final bool? allowChannelChats;

  @override
  String get methodName => 'savePreparedInlineMessage';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'result': result.toJson(),
    'allow_user_chats': ?allowUserChats,
    'allow_bot_chats': ?allowBotChats,
    'allow_group_chats': ?allowGroupChats,
    'allow_channel_chats': ?allowChannelChats,
  };

  @override
  PreparedInlineMessage readResult(Object? json) =>
      PreparedInlineMessage.fromJson(json! as Map<String, Object?>);
}

/// Stores a keyboard button that can be used by a user within a Mini App.
/// Returns a PreparedKeyboardButton object.
final class SavePreparedKeyboardButton
    implements BotApiMethod<PreparedKeyboardButton> {
  /// The call of `savePreparedKeyboardButton` with its parameters.
  const SavePreparedKeyboardButton({
    required this.userId,
    required this.button,
  });

  /// Unique identifier of the target user that can use the button
  final int userId;

  /// A JSON-serialized object describing the button to be saved. The button
  /// must be of the type request_users, request_chat, or request_managed_bot.
  final KeyboardButton button;

  @override
  String get methodName => 'savePreparedKeyboardButton';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'button': button.toJson(),
  };

  @override
  PreparedKeyboardButton readResult(Object? json) =>
      PreparedKeyboardButton.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit text, rich and game messages. On success, if the
/// edited message is not an inline message, the edited Message is returned;
/// otherwise, True is returned. Note that business messages that were not sent
/// by the bot and do not contain an inline keyboard can only be edited within
/// 48 hours from the time they were sent.
final class EditMessageText implements BotApiMethod<Message?> {
  /// The call of `editMessageText` with its parameters.
  const EditMessageText({
    this.businessConnectionId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.text,
    this.parseMode,
    this.entities,
    this.linkPreviewOptions,
    this.richMessage,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target bot, supergroup, or channel in the
  /// format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// to edit.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// New text of the message, 1-4096 characters after entity parsing; required
  /// if rich_message isn't specified
  final String? text;

  /// Mode for parsing entities in the message text. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in message text,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? entities;

  /// Link preview generation options for the message
  final LinkPreviewOptions? linkPreviewOptions;

  /// New rich content of the message; required if text isn't specified. Direct
  /// upload of new files and explicit upload of files by a URL aren't supported
  /// when an inline message is edited.
  final InputRichMessage? richMessage;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editMessageText';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'text': ?text,
    'parse_mode': ?parseMode,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'link_preview_options': ?linkPreviewOptions?.toJson(),
    'rich_message': ?richMessage?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit captions of messages. On success, if the edited
/// message is not an inline message, the edited Message is returned; otherwise,
/// True is returned. Note that business messages that were not sent by the bot
/// and do not contain an inline keyboard can only be edited within 48 hours
/// from the time they were sent.
final class EditMessageCaption implements BotApiMethod<Message?> {
  /// The call of `editMessageCaption` with its parameters.
  const EditMessageCaption({
    this.businessConnectionId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target bot, supergroup, or channel in the
  /// format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// to edit.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// New caption of the message, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the message caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media. Supported
  /// only for animation, live photo, paid media, photo, video and widget
  /// messages.
  final bool? showCaptionAboveMedia;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editMessageCaption';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit animation, audio, document, live photo, photo, or
/// video messages, or to replace a text or a rich message with media. If a
/// message is part of a message album, then it can be edited only to an audio
/// for audio albums, only to a document for document albums and to a photo, a
/// live photo, or a video otherwise. When an inline message is edited, a new
/// file can't be uploaded; use a previously uploaded file via its file_id or
/// specify a URL. On success, if the edited message is not an inline message,
/// the edited Message is returned; otherwise, True is returned. Note that
/// business messages that were not sent by the bot and do not contain an inline
/// keyboard can only be edited within 48 hours from the time they were sent.
final class EditMessageMedia implements BotApiMethod<Message?> {
  /// The call of `editMessageMedia` with its parameters.
  const EditMessageMedia({
    required this.media,
    this.businessConnectionId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target bot, supergroup, or channel in the
  /// format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// to edit.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// A JSON-serialized object for the new media content of the message
  final InputMedia media;

  /// A JSON-serialized object for a new inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editMessageMedia';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'media': media.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit live location messages. A location can be edited
/// until its live_period expires or editing is explicitly disabled by a call to
/// stopMessageLiveLocation. On success, if the edited message is not an inline
/// message, the edited Message is returned; otherwise, True is returned.
final class EditMessageLiveLocation implements BotApiMethod<Message?> {
  /// The call of `editMessageLiveLocation` with its parameters.
  const EditMessageLiveLocation({
    required this.latitude,
    required this.longitude,
    this.businessConnectionId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.livePeriod,
    this.horizontalAccuracy,
    this.heading,
    this.proximityAlertRadius,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target bot, supergroup, or channel in the
  /// format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// to edit.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// Latitude of new location
  final double latitude;

  /// Longitude of new location
  final double longitude;

  /// New period in seconds during which the location can be updated, starting
  /// from the message send date. If 0x7FFFFFFF is specified, then the location
  /// can be updated forever. Otherwise, the new value must not exceed the
  /// current live_period by more than a day, and the live location expiration
  /// date must remain within the next 90 days. If not specified, then
  /// live_period remains unchanged.
  final int? livePeriod;

  /// The radius of uncertainty for the location, measured in meters; 0-1500
  final double? horizontalAccuracy;

  /// Direction in which the user is moving, in degrees. Must be between 1 and
  /// 360 if specified.
  final int? heading;

  /// The maximum distance for proximity alerts about approaching another chat
  /// member, in meters. Must be between 1 and 100000 if specified.
  final int? proximityAlertRadius;

  /// A JSON-serialized object for a new inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editMessageLiveLocation';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'latitude': latitude,
    'longitude': longitude,
    'live_period': ?livePeriod,
    'horizontal_accuracy': ?horizontalAccuracy,
    'heading': ?heading,
    'proximity_alert_radius': ?proximityAlertRadius,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to stop updating a live location message before live_period
/// expires. On success, if the message is not an inline message, the edited
/// Message is returned; otherwise, True is returned.
final class StopMessageLiveLocation implements BotApiMethod<Message?> {
  /// The call of `stopMessageLiveLocation` with its parameters.
  const StopMessageLiveLocation({
    this.businessConnectionId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target bot, supergroup, or channel in the
  /// format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// with live location to stop.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// A JSON-serialized object for a new inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'stopMessageLiveLocation';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit a checklist on behalf of a connected business
/// account. On success, the edited Message is returned.
final class EditMessageChecklist implements BotApiMethod<Message> {
  /// The call of `editMessageChecklist` with its parameters.
  const EditMessageChecklist({
    required this.businessConnectionId,
    required this.chatId,
    required this.messageId,
    required this.checklist,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot in the
  /// format @username
  final Object chatId;

  /// Unique identifier for the target message
  final int messageId;

  /// A JSON-serialized object for the new checklist
  final InputChecklist checklist;

  /// A JSON-serialized object for the new inline keyboard for the message
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editMessageChecklist';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': businessConnectionId,
    'chat_id': chatId,
    'message_id': messageId,
    'checklist': checklist.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit data of a widget in a message sent by the bot or via
/// the bot (for inline bots). Public data of a shared widget can be changed at
/// most once per second. On success, True is returned.
final class EditMessageWidgetData implements BotApiMethod<bool> {
  /// The call of `editMessageWidgetData` with its parameters.
  const EditMessageWidgetData({
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.publicData,
    this.chatData,
  });

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target supergroup in the format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// with the widget.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// New public data of the widget, 0-1024 bytes; pass an empty string to
  /// remove the public data. If omitted, then the public data isn't changed.
  final String? publicData;

  /// New data of the widget, which is specific to the message, 0-1024 bytes;
  /// pass an empty string to remove the data. If omitted, then the data isn't
  /// changed.
  final String? chatData;

  @override
  String get methodName => 'editMessageWidgetData';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'public_data': ?publicData,
    'chat_data': ?chatData,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to edit public data of a shared widget created by the bot. A
/// shared widget can be edited at most once per second. On success, True is
/// returned.
final class EditSharedWidgetData implements BotApiMethod<bool> {
  /// The call of `editSharedWidgetData` with its parameters.
  const EditSharedWidgetData({
    required this.widgetId,
    required this.publicData,
    this.cacheTime,
  });

  /// Unique identifier of the shared widget
  final String widgetId;

  /// New public data of the widget, 0-1024 bytes; pass an empty string to
  /// remove the public data
  final String publicData;

  /// The maximum amount of time in seconds that the public data of the widget
  /// may be cached client-side; 5-3600. If omitted, then the current value is
  /// kept, which is 30 by default.
  final int? cacheTime;

  @override
  String get methodName => 'editSharedWidgetData';

  @override
  Map<String, Object?> parameters() => {
    'widget_id': widgetId,
    'public_data': publicData,
    'cache_time': ?cacheTime,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to edit only the reply markup of messages. On success, if
/// the edited message is not an inline message, the edited Message is returned;
/// otherwise, True is returned. Note that business messages that were not sent
/// by the bot and do not contain an inline keyboard can only be edited within
/// 48 hours from the time they were sent.
final class EditMessageReplyMarkup implements BotApiMethod<Message?> {
  /// The call of `editMessageReplyMarkup` with its parameters.
  const EditMessageReplyMarkup({
    this.businessConnectionId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat or username of the target bot, supergroup, or channel in the
  /// format @username.
  final Object? chatId;

  /// Required if inline_message_id is not specified. Identifier of the message
  /// to edit.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editMessageReplyMarkup';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to stop a poll which was sent by the bot. On success, the
/// stopped Poll is returned.
final class StopPoll implements BotApiMethod<Poll> {
  /// The call of `stopPoll` with its parameters.
  const StopPoll({
    required this.chatId,
    required this.messageId,
    this.businessConnectionId,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message to be edited was sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Identifier of the original message with the poll
  final int messageId;

  /// A JSON-serialized object for a new message inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'stopPoll';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_id': messageId,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Poll readResult(Object? json) => Poll.fromJson(json! as Map<String, Object?>);
}

/// Use this method to edit an ephemeral text or rich message. Note that it is
/// not guaranteed that the user will receive the message edit event, especially
/// if they are offline. On success, True is returned.
final class EditEphemeralMessageText implements BotApiMethod<bool> {
  /// The call of `editEphemeralMessageText` with its parameters.
  const EditEphemeralMessageText({
    required this.chatId,
    required this.receiverUserId,
    required this.ephemeralMessageId,
    this.text,
    this.parseMode,
    this.entities,
    this.richMessage,
    this.linkPreviewOptions,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the user who received the message
  final int receiverUserId;

  /// Identifier of the ephemeral message to edit
  final int ephemeralMessageId;

  /// New text of the message, 1-4096 characters after entity parsing; required
  /// if rich_message isn't specified
  final String? text;

  /// Mode for parsing entities in the message text. See formatting options for
  /// more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in message text,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? entities;

  /// New rich content of the message; required if text isn't specified
  final InputRichMessage? richMessage;

  /// Link preview generation options for the message
  final LinkPreviewOptions? linkPreviewOptions;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editEphemeralMessageText';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'receiver_user_id': receiverUserId,
    'ephemeral_message_id': ephemeralMessageId,
    'text': ?text,
    'parse_mode': ?parseMode,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'rich_message': ?richMessage?.toJson(),
    'link_preview_options': ?linkPreviewOptions?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to edit the media of an ephemeral message. Note that it is
/// not guaranteed that the user will receive the message edit event, especially
/// if they are offline. On success, True is returned.
final class EditEphemeralMessageMedia implements BotApiMethod<bool> {
  /// The call of `editEphemeralMessageMedia` with its parameters.
  const EditEphemeralMessageMedia({
    required this.chatId,
    required this.receiverUserId,
    required this.ephemeralMessageId,
    required this.media,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the user who received the message
  final int receiverUserId;

  /// Identifier of the ephemeral message to edit
  final int ephemeralMessageId;

  /// A JSON-serialized object for the new media content of the message
  final InputMedia media;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editEphemeralMessageMedia';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'receiver_user_id': receiverUserId,
    'ephemeral_message_id': ephemeralMessageId,
    'media': media.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to edit the caption of an ephemeral message. Note that it is
/// not guaranteed that the user will receive the message edit event, especially
/// if they are offline. On success, True is returned.
final class EditEphemeralMessageCaption implements BotApiMethod<bool> {
  /// The call of `editEphemeralMessageCaption` with its parameters.
  const EditEphemeralMessageCaption({
    required this.chatId,
    required this.receiverUserId,
    required this.ephemeralMessageId,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the user who received the message
  final int receiverUserId;

  /// Identifier of the ephemeral message to edit
  final int ephemeralMessageId;

  /// New caption of the message, 0-1024 characters after entities parsing
  final String? caption;

  /// Mode for parsing entities in the message caption. See formatting options
  /// for more details.
  final String? parseMode;

  /// A JSON-serialized list of special entities that appear in the caption,
  /// which can be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Pass True if the caption must be shown above the message media. Supported
  /// only for animation, live photo, photo and video messages.
  final bool? showCaptionAboveMedia;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editEphemeralMessageCaption';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'receiver_user_id': receiverUserId,
    'ephemeral_message_id': ephemeralMessageId,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to edit only the reply markup of an ephemeral message. Note
/// that it is not guaranteed that the user will receive the message edit event,
/// especially if they are offline. On success, True is returned.
final class EditEphemeralMessageReplyMarkup implements BotApiMethod<bool> {
  /// The call of `editEphemeralMessageReplyMarkup` with its parameters.
  const EditEphemeralMessageReplyMarkup({
    required this.chatId,
    required this.receiverUserId,
    required this.ephemeralMessageId,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the user who received the message
  final int receiverUserId;

  /// Identifier of the ephemeral message to edit
  final int ephemeralMessageId;

  /// A JSON-serialized object for an inline keyboard
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'editEphemeralMessageReplyMarkup';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'receiver_user_id': receiverUserId,
    'ephemeral_message_id': ephemeralMessageId,
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to approve a suggested post in a direct messages chat. The
/// bot must have the 'can_post_messages' administrator right in the
/// corresponding channel chat. Returns True on success.
final class ApproveSuggestedPost implements BotApiMethod<bool> {
  /// The call of `approveSuggestedPost` with its parameters.
  const ApproveSuggestedPost({
    required this.chatId,
    required this.messageId,
    this.sendDate,
  });

  /// Unique identifier for the target direct messages chat
  final int chatId;

  /// Identifier of a suggested post message to approve
  final int messageId;

  /// Point in time (Unix timestamp) when the post is expected to be published;
  /// omit if the date has already been specified when the suggested post was
  /// created. If specified, then the date must not be more than 2678400 seconds
  /// (30 days) in the future.
  final int? sendDate;

  @override
  String get methodName => 'approveSuggestedPost';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_id': messageId,
    'send_date': ?sendDate,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to decline a suggested post in a direct messages chat. The
/// bot must have the 'can_manage_direct_messages' administrator right in the
/// corresponding channel chat. Returns True on success.
final class DeclineSuggestedPost implements BotApiMethod<bool> {
  /// The call of `declineSuggestedPost` with its parameters.
  const DeclineSuggestedPost({
    required this.chatId,
    required this.messageId,
    this.comment,
  });

  /// Unique identifier for the target direct messages chat
  final int chatId;

  /// Identifier of a suggested post message to decline
  final int messageId;

  /// Comment for the creator of the suggested post; 0-128 characters
  final String? comment;

  @override
  String get methodName => 'declineSuggestedPost';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_id': messageId,
    'comment': ?comment,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete a message, including service messages, with the
/// following limitations:- A message can only be deleted if it was sent less
/// than 48 hours ago.- Service messages about a supergroup, channel, or forum
/// topic creation can't be deleted.- A dice message in a private chat can only
/// be deleted if it was sent more than 24 hours ago.- Bots can delete outgoing
/// messages in private chats, groups, and supergroups.- Bots can delete
/// incoming messages in private chats.- Bots granted can_post_messages
/// permissions can delete outgoing messages in channels.- If the bot is an
/// administrator of a group, it can delete any message there.- If the bot has
/// the can_delete_messages administrator right in a supergroup or a channel, it
/// can delete any message there.- If the bot has the can_manage_direct_messages
/// administrator right in a channel, it can delete any message in the
/// corresponding direct messages chat.Returns True on success.
final class DeleteMessage implements BotApiMethod<bool> {
  /// The call of `deleteMessage` with its parameters.
  const DeleteMessage({required this.chatId, required this.messageId});

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Identifier of the message to delete
  final int messageId;

  @override
  String get methodName => 'deleteMessage';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_id': messageId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete multiple messages simultaneously. If some of the
/// specified messages can't be found, they are skipped. Returns True on
/// success.
final class DeleteMessages implements BotApiMethod<bool> {
  /// The call of `deleteMessages` with its parameters.
  const DeleteMessages({required this.chatId, required this.messageIds});

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// A JSON-serialized list of 1-100 identifiers of messages to delete. See
  /// deleteMessage for limitations on which messages can be deleted.
  final List<int> messageIds;

  @override
  String get methodName => 'deleteMessages';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_ids': messageIds,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete an ephemeral message. Note that it is not
/// guaranteed that the user will receive the message deletion event, especially
/// if they are offline. Returns True on success.
final class DeleteEphemeralMessage implements BotApiMethod<bool> {
  /// The call of `deleteEphemeralMessage` with its parameters.
  const DeleteEphemeralMessage({
    required this.chatId,
    required this.receiverUserId,
    required this.ephemeralMessageId,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the user who received the message
  final int receiverUserId;

  /// Identifier of the ephemeral message to delete
  final int ephemeralMessageId;

  @override
  String get methodName => 'deleteEphemeralMessage';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'receiver_user_id': receiverUserId,
    'ephemeral_message_id': ephemeralMessageId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to remove a reaction from a message in a group or a
/// supergroup chat. The bot must have the 'can_delete_messages' administrator
/// right in the chat. Returns True on success.
final class DeleteMessageReaction implements BotApiMethod<bool> {
  /// The call of `deleteMessageReaction` with its parameters.
  const DeleteMessageReaction({
    required this.chatId,
    required this.messageId,
    this.userId,
    this.actorChatId,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the target message
  final int messageId;

  /// Identifier of the user whose reaction will be removed, if the reaction was
  /// added by a user
  final int? userId;

  /// Identifier of the chat whose reaction will be removed, if the reaction was
  /// added by a chat
  final int? actorChatId;

  @override
  String get methodName => 'deleteMessageReaction';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_id': messageId,
    'user_id': ?userId,
    'actor_chat_id': ?actorChatId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to remove up to 10000 recent reactions in a group or a
/// supergroup chat added by a given user or chat. The bot must have the
/// 'can_delete_messages' administrator right in the chat. Returns True on
/// success.
final class DeleteAllMessageReactions implements BotApiMethod<bool> {
  /// The call of `deleteAllMessageReactions` with its parameters.
  const DeleteAllMessageReactions({
    required this.chatId,
    this.userId,
    this.actorChatId,
  });

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username
  final Object chatId;

  /// Identifier of the user whose reactions will be removed, if the reactions
  /// were added by a user
  final int? userId;

  /// Identifier of the chat whose reactions will be removed, if the reactions
  /// were added by a chat
  final int? actorChatId;

  @override
  String get methodName => 'deleteAllMessageReactions';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'user_id': ?userId,
    'actor_chat_id': ?actorChatId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send static .WEBP, animated .TGS, or video .WEBM
/// stickers. On success, the sent Message is returned.
final class SendSticker implements BotApiMethod<Message> {
  /// The call of `sendSticker` with its parameters.
  const SendSticker({
    required this.sticker,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.emoji,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// Sticker to send. Pass a file_id as String to send a file that exists on
  /// the Telegram servers (recommended), pass an HTTP URL as a String for
  /// Telegram to get a .WEBP sticker from the Internet, or upload a new .WEBP,
  /// .TGS, or .WEBM sticker using multipart/form-data. More information on
  /// Sending Files ». Video and animated stickers can't be sent via an HTTP
  /// URL.
  final InputFile sticker;

  /// Emoji associated with the sticker; only for just uploaded stickers
  final String? emoji;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendSticker';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'sticker': sticker,
    'emoji': ?emoji,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get a sticker set. On success, a StickerSet object is
/// returned.
final class GetStickerSet implements BotApiMethod<StickerSet> {
  /// The call of `getStickerSet` with its parameters.
  const GetStickerSet({required this.name});

  /// Name of the sticker set
  final String name;

  @override
  String get methodName => 'getStickerSet';

  @override
  Map<String, Object?> parameters() => {'name': name};

  @override
  StickerSet readResult(Object? json) =>
      StickerSet.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get information about custom emoji stickers by their
/// identifiers. Returns an Array of Sticker objects.
final class GetCustomEmojiStickers implements BotApiMethod<List<Sticker>> {
  /// The call of `getCustomEmojiStickers` with its parameters.
  const GetCustomEmojiStickers({required this.customEmojiIds});

  /// A JSON-serialized list of custom emoji identifiers. At most 200 custom
  /// emoji identifiers can be specified.
  final List<String> customEmojiIds;

  @override
  String get methodName => 'getCustomEmojiStickers';

  @override
  Map<String, Object?> parameters() => {'custom_emoji_ids': customEmojiIds};

  @override
  List<Sticker> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      Sticker.fromJson(e! as Map<String, Object?>),
  ];
}

/// Use this method to upload a file with a sticker for later use in the
/// createNewStickerSet, addStickerToSet, or replaceStickerInSet methods (the
/// file can be used multiple times). Returns the uploaded File on success.
final class UploadStickerFile implements BotApiMethod<File> {
  /// The call of `uploadStickerFile` with its parameters.
  const UploadStickerFile({
    required this.userId,
    required this.sticker,
    required this.stickerFormat,
  });

  /// User identifier of sticker file owner
  final int userId;

  /// A file with the sticker in .WEBP, .PNG, .TGS, or .WEBM format. See
  /// https://core.telegram.org/stickers for technical requirements. More
  /// information on Sending Files »
  final InputFile sticker;

  /// Format of the sticker, must be one of “static”, “animated”, “video”
  final String stickerFormat;

  @override
  String get methodName => 'uploadStickerFile';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'sticker': sticker,
    'sticker_format': stickerFormat,
  };

  @override
  File readResult(Object? json) => File.fromJson(json! as Map<String, Object?>);
}

/// Use this method to create a new sticker set owned by a user. The bot will be
/// able to edit the sticker set thus created. Returns True on success.
final class CreateNewStickerSet implements BotApiMethod<bool> {
  /// The call of `createNewStickerSet` with its parameters.
  const CreateNewStickerSet({
    required this.userId,
    required this.name,
    required this.title,
    required this.stickers,
    this.stickerType,
    this.needsRepainting,
  });

  /// User identifier of created sticker set owner
  final int userId;

  /// Short name of sticker set, to be used in t.me/addstickers/ URLs (e.g.,
  /// animals). Can contain only English letters, digits and underscores. Must
  /// begin with a letter, can't contain consecutive underscores and must end in
  /// "_by_&lt;bot_username&gt;". &lt;bot_username&gt; is case insensitive. 1-64
  /// characters.
  final String name;

  /// Sticker set title, 1-64 characters
  final String title;

  /// A JSON-serialized list of 1-50 initial stickers to be added to the sticker
  /// set
  final List<InputSticker> stickers;

  /// Type of stickers in the set, pass “regular”, “mask”, or “custom_emoji”. By
  /// default, a regular sticker set is created.
  final String? stickerType;

  /// Pass True if stickers in the sticker set must be repainted to the color of
  /// text when used in messages, the accent color if used as emoji status,
  /// white on chat photos, or another appropriate color based on context; for
  /// custom emoji sticker sets only
  final bool? needsRepainting;

  @override
  String get methodName => 'createNewStickerSet';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'name': name,
    'title': title,
    'stickers': [for (final e in stickers) e.toJson()],
    'sticker_type': ?stickerType,
    'needs_repainting': ?needsRepainting,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to add a new sticker to a set created by the bot. Emoji
/// sticker sets can have up to 200 stickers. Other sticker sets can have up to
/// 120 stickers. Returns True on success.
final class AddStickerToSet implements BotApiMethod<bool> {
  /// The call of `addStickerToSet` with its parameters.
  const AddStickerToSet({
    required this.userId,
    required this.name,
    required this.sticker,
  });

  /// User identifier of sticker set owner
  final int userId;

  /// Sticker set name
  final String name;

  /// A JSON-serialized object with information about the added sticker. If
  /// exactly the same sticker had already been added to the set, then the set
  /// isn't changed.
  final InputSticker sticker;

  @override
  String get methodName => 'addStickerToSet';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'name': name,
    'sticker': sticker.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to move a sticker in a set created by the bot to a specific
/// position. Returns True on success.
final class SetStickerPositionInSet implements BotApiMethod<bool> {
  /// The call of `setStickerPositionInSet` with its parameters.
  const SetStickerPositionInSet({
    required this.sticker,
    required this.position,
  });

  /// File identifier of the sticker
  final String sticker;

  /// New sticker position in the set, zero-based
  final int position;

  @override
  String get methodName => 'setStickerPositionInSet';

  @override
  Map<String, Object?> parameters() => {
    'sticker': sticker,
    'position': position,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete a sticker from a set created by the bot. Returns
/// True on success.
final class DeleteStickerFromSet implements BotApiMethod<bool> {
  /// The call of `deleteStickerFromSet` with its parameters.
  const DeleteStickerFromSet({required this.sticker});

  /// File identifier of the sticker
  final String sticker;

  @override
  String get methodName => 'deleteStickerFromSet';

  @override
  Map<String, Object?> parameters() => {'sticker': sticker};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to replace an existing sticker in a sticker set with a new
/// one. The method is equivalent to calling deleteStickerFromSet, then
/// addStickerToSet, then setStickerPositionInSet. Returns True on success.
final class ReplaceStickerInSet implements BotApiMethod<bool> {
  /// The call of `replaceStickerInSet` with its parameters.
  const ReplaceStickerInSet({
    required this.userId,
    required this.name,
    required this.oldSticker,
    required this.sticker,
  });

  /// User identifier of the sticker set owner
  final int userId;

  /// Sticker set name
  final String name;

  /// File identifier of the replaced sticker
  final String oldSticker;

  /// A JSON-serialized object with information about the added sticker. If
  /// exactly the same sticker had already been added to the set, then the set
  /// remains unchanged.
  final InputSticker sticker;

  @override
  String get methodName => 'replaceStickerInSet';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'name': name,
    'old_sticker': oldSticker,
    'sticker': sticker.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the list of emoji assigned to a regular or custom
/// emoji sticker. The sticker must belong to a sticker set created by the bot.
/// Returns True on success.
final class SetStickerEmojiList implements BotApiMethod<bool> {
  /// The call of `setStickerEmojiList` with its parameters.
  const SetStickerEmojiList({required this.sticker, required this.emojiList});

  /// File identifier of the sticker
  final String sticker;

  /// A JSON-serialized list of 1-20 emoji associated with the sticker
  final List<String> emojiList;

  @override
  String get methodName => 'setStickerEmojiList';

  @override
  Map<String, Object?> parameters() => {
    'sticker': sticker,
    'emoji_list': emojiList,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change search keywords assigned to a regular or custom
/// emoji sticker. The sticker must belong to a sticker set created by the bot.
/// Returns True on success.
final class SetStickerKeywords implements BotApiMethod<bool> {
  /// The call of `setStickerKeywords` with its parameters.
  const SetStickerKeywords({required this.sticker, this.keywords});

  /// File identifier of the sticker
  final String sticker;

  /// A JSON-serialized list of 0-20 search keywords for the sticker with a
  /// total length of up to 64 characters
  final List<String>? keywords;

  @override
  String get methodName => 'setStickerKeywords';

  @override
  Map<String, Object?> parameters() => {
    'sticker': sticker,
    'keywords': ?keywords,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to change the mask position of a mask sticker. The sticker
/// must belong to a sticker set that was created by the bot. Returns True on
/// success.
final class SetStickerMaskPosition implements BotApiMethod<bool> {
  /// The call of `setStickerMaskPosition` with its parameters.
  const SetStickerMaskPosition({required this.sticker, this.maskPosition});

  /// File identifier of the sticker
  final String sticker;

  /// A JSON-serialized object with the position where the mask should be placed
  /// on faces. Omit the parameter to remove the mask position.
  final MaskPosition? maskPosition;

  @override
  String get methodName => 'setStickerMaskPosition';

  @override
  Map<String, Object?> parameters() => {
    'sticker': sticker,
    'mask_position': ?maskPosition?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set the title of a created sticker set. Returns True on
/// success.
final class SetStickerSetTitle implements BotApiMethod<bool> {
  /// The call of `setStickerSetTitle` with its parameters.
  const SetStickerSetTitle({required this.name, required this.title});

  /// Sticker set name
  final String name;

  /// Sticker set title, 1-64 characters
  final String title;

  @override
  String get methodName => 'setStickerSetTitle';

  @override
  Map<String, Object?> parameters() => {'name': name, 'title': title};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set the thumbnail of a regular or mask sticker set. The
/// format of the thumbnail file must match the format of the stickers in the
/// set. Returns True on success.
final class SetStickerSetThumbnail implements BotApiMethod<bool> {
  /// The call of `setStickerSetThumbnail` with its parameters.
  const SetStickerSetThumbnail({
    required this.name,
    required this.userId,
    required this.format,
    this.thumbnail,
  });

  /// Sticker set name
  final String name;

  /// User identifier of the sticker set owner
  final int userId;

  /// A .WEBP or .PNG image with the thumbnail, must be up to 128 kilobytes in
  /// size and have a width and height of exactly 100px, or a .TGS animation
  /// with a thumbnail up to 32 kilobytes in size (see
  /// https://core.telegram.org/stickers#animation-requirements for animated
  /// sticker technical requirements), or a .WEBM video with the thumbnail up to
  /// 32 kilobytes in size; see
  /// https://core.telegram.org/stickers#video-requirements for video sticker
  /// technical requirements. Pass a file_id as a String to send a file that
  /// already exists on the Telegram servers, pass an HTTP URL as a String for
  /// Telegram to get a file from the Internet, or upload a new one using
  /// multipart/form-data. More information on Sending Files ». Animated and
  /// video sticker set thumbnails can't be uploaded via HTTP URL. If omitted,
  /// then the thumbnail is dropped and the first sticker is used as the
  /// thumbnail.
  final InputFile? thumbnail;

  /// Format of the thumbnail, must be one of “static” for a .WEBP or .PNG
  /// image, “animated” for a .TGS animation, or “video” for a .WEBM video
  final String format;

  @override
  String get methodName => 'setStickerSetThumbnail';

  @override
  Map<String, Object?> parameters() => {
    'name': name,
    'user_id': userId,
    'thumbnail': ?thumbnail,
    'format': format,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to set the thumbnail of a custom emoji sticker set. Returns
/// True on success.
final class SetCustomEmojiStickerSetThumbnail implements BotApiMethod<bool> {
  /// The call of `setCustomEmojiStickerSetThumbnail` with its parameters.
  const SetCustomEmojiStickerSetThumbnail({
    required this.name,
    this.customEmojiId,
  });

  /// Sticker set name
  final String name;

  /// Custom emoji identifier of a sticker from the sticker set; pass an empty
  /// string to drop the thumbnail and use the first sticker as the thumbnail
  final String? customEmojiId;

  @override
  String get methodName => 'setCustomEmojiStickerSetThumbnail';

  @override
  Map<String, Object?> parameters() => {
    'name': name,
    'custom_emoji_id': ?customEmojiId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to delete a sticker set that was created by the bot. Returns
/// True on success.
final class DeleteStickerSet implements BotApiMethod<bool> {
  /// The call of `deleteStickerSet` with its parameters.
  const DeleteStickerSet({required this.name});

  /// Sticker set name
  final String name;

  @override
  String get methodName => 'deleteStickerSet';

  @override
  Map<String, Object?> parameters() => {'name': name};

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send rich messages. If the message contains a block with
/// a media element, then the bot must have the right to send the media to the
/// chat. On success, the sent Message is returned.
final class SendRichMessage implements BotApiMethod<Message> {
  /// The call of `sendRichMessage` with its parameters.
  const SendRichMessage({
    required this.richMessage,
    this.businessConnectionId,
    this.chatId,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.ephemeralMessageParameters,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent. The bot can send rich messages on behalf of a
  /// business account only if the corresponding user can send rich messages.
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username; required unless the
  /// message is sent as an ephemeral reply to a callback query
  final Object? chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// A JSON-serialized object containing the parameters of the ephemeral
  /// message to send
  final EphemeralMessageParameters? ephemeralMessageParameters;

  /// The message to be sent
  final InputRichMessage richMessage;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// Additional interface options. A JSON-serialized object for an inline
  /// keyboard, custom reply keyboard, instructions to remove a reply keyboard
  /// or to force a reply from the user.
  final ReplyMarkup? replyMarkup;

  @override
  String get methodName => 'sendRichMessage';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': ?chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'ephemeral_message_parameters': ?ephemeralMessageParameters?.toJson(),
    'rich_message': richMessage.toJson(),
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to stream a partial rich message to a user while the message
/// is being generated. Note that the streamed draft is ephemeral and acts as a
/// temporary 30-second preview - once the output is finalized, you must call
/// sendRichMessage with the complete message to persist it in the user's chat.
/// Returns True on success.
final class SendRichMessageDraft implements BotApiMethod<bool> {
  /// The call of `sendRichMessageDraft` with its parameters.
  const SendRichMessageDraft({
    required this.chatId,
    required this.draftId,
    required this.richMessage,
    this.messageThreadId,
    this.canStop,
    this.keepOnStop,
  });

  /// Unique identifier for the target private chat
  final int chatId;

  /// Unique identifier for the target message thread
  final int? messageThreadId;

  /// Unique identifier of the message draft; must be non-zero. Changes to
  /// drafts with the same identifier are animated. Otherwise, the draft is
  /// replaced without animation.
  final int draftId;

  /// The partial message to be streamed. Direct upload of new files and
  /// explicit upload of files by a URL aren't supported.
  final InputRichMessage richMessage;

  /// Pass True to show the user a button to stop further drafts. The bot will
  /// receive an Update “stopped_message_generation” if the user presses the
  /// button.
  final bool? canStop;

  /// Pass True to keep the draft in the chat when the button is pressed. The
  /// draft will still disappear after a short time or if the bot sends a
  /// message. To fully preserve the partial draft, the bot should send it as a
  /// new message.
  final bool? keepOnStop;

  @override
  String get methodName => 'sendRichMessageDraft';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'draft_id': draftId,
    'rich_message': richMessage.toJson(),
    'can_stop': ?canStop,
    'keep_on_stop': ?keepOnStop,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send answers to an inline query. On success, True is
/// returned.No more than 50 results per query are allowed.
final class AnswerInlineQuery implements BotApiMethod<bool> {
  /// The call of `answerInlineQuery` with its parameters.
  const AnswerInlineQuery({
    required this.inlineQueryId,
    required this.results,
    this.cacheTime,
    this.isPersonal,
    this.nextOffset,
    this.button,
  });

  /// Unique identifier for the answered query
  final String inlineQueryId;

  /// A JSON-serialized Array of results for the inline query
  final List<InlineQueryResult> results;

  /// The maximum amount of time in seconds that the result of the inline query
  /// may be cached on the server. Defaults to 300.
  final int? cacheTime;

  /// Pass True if results may be cached on the server side only for the user
  /// that sent the query. By default, results may be returned to any user who
  /// sends the same query.
  final bool? isPersonal;

  /// Pass the offset that a client should send in the next query with the same
  /// text to receive more results. Pass an empty string if there are no more
  /// results or if you don't support pagination. Offset length can't exceed 64
  /// bytes.
  final String? nextOffset;

  /// A JSON-serialized object describing a button to be shown above inline
  /// query results
  final InlineQueryResultsButton? button;

  @override
  String get methodName => 'answerInlineQuery';

  @override
  Map<String, Object?> parameters() => {
    'inline_query_id': inlineQueryId,
    'results': [for (final e in results) e.toJson()],
    'cache_time': ?cacheTime,
    'is_personal': ?isPersonal,
    'next_offset': ?nextOffset,
    'button': ?button?.toJson(),
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send invoices. On success, the sent Message is returned.
final class SendInvoice implements BotApiMethod<Message> {
  /// The call of `sendInvoice` with its parameters.
  const SendInvoice({
    required this.chatId,
    required this.title,
    required this.description,
    required this.payload,
    required this.currency,
    required this.prices,
    this.messageThreadId,
    this.directMessagesTopicId,
    this.providerToken,
    this.maxTipAmount,
    this.suggestedTipAmounts,
    this.startParameter,
    this.providerData,
    this.photoUrl,
    this.photoSize,
    this.photoWidth,
    this.photoHeight,
    this.needName,
    this.needPhoneNumber,
    this.needEmail,
    this.needShippingAddress,
    this.sendPhoneNumberToProvider,
    this.sendEmailToProvider,
    this.isFlexible,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.suggestedPostParameters,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier for the target chat or username of the target bot,
  /// supergroup, or channel in the format @username
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Identifier of the direct messages topic to which the message will be sent;
  /// required if the message is sent to a direct messages chat
  final int? directMessagesTopicId;

  /// Product name, 1-32 characters
  final String title;

  /// Product description, 1-255 characters
  final String description;

  /// Bot-defined invoice payload, 1-128 bytes. This will not be displayed to
  /// the user; use it for your internal processes.
  final String payload;

  /// Payment provider token, obtained via @BotFather. Pass an empty string for
  /// payments in Telegram Stars.
  final String? providerToken;

  /// Three-letter ISO 4217 currency code, see more on currencies. Pass “XTR”
  /// for payments in Telegram Stars.
  final String currency;

  /// Price breakdown, a JSON-serialized list of components (e.g. product price,
  /// tax, discount, delivery cost, delivery tax, bonus, etc.). Must contain
  /// exactly one item for payments in Telegram Stars.
  final List<LabeledPrice> prices;

  /// The maximum accepted amount for tips in the smallest units of the currency
  /// (integer, not float/double). For example, for a maximum tip of US$ 1.45
  /// pass max_tip_amount = 145. See the exp parameter in currencies.json; it
  /// shows the number of digits past the decimal point for each currency (2 for
  /// the majority of currencies). Defaults to 0. Not supported for payments in
  /// Telegram Stars.
  final int? maxTipAmount;

  /// A JSON-serialized Array of suggested amounts of tips in the smallest units
  /// of the currency (integer, not float/double). At most 4 suggested tip
  /// amounts can be specified. The suggested tip amounts must be positive,
  /// passed in a strictly increasing order and must not exceed max_tip_amount.
  final List<int>? suggestedTipAmounts;

  /// Unique deep-linking parameter. If left empty, forwarded copies of the sent
  /// message will have a Pay button, allowing multiple users to pay directly
  /// from the forwarded message, using the same invoice. If non-empty,
  /// forwarded copies of the sent message will have a URL button with a deep
  /// link to the bot (instead of a Pay button), with the value used as the
  /// start parameter.
  final String? startParameter;

  /// JSON-serialized data about the invoice, which will be shared with the
  /// payment provider. A detailed description of the required fields should be
  /// provided by the payment provider.
  final String? providerData;

  /// URL of the product photo for the invoice. Can be a photo of the goods or a
  /// marketing image for a service. People like it better when they see what
  /// they are paying for.
  final String? photoUrl;

  /// Photo size in bytes
  final int? photoSize;

  /// Photo width
  final int? photoWidth;

  /// Photo height
  final int? photoHeight;

  /// Pass True if you require the user's full name to complete the order.
  /// Ignored for payments in Telegram Stars.
  final bool? needName;

  /// Pass True if you require the user's phone number to complete the order.
  /// Ignored for payments in Telegram Stars.
  final bool? needPhoneNumber;

  /// Pass True if you require the user's email address to complete the order.
  /// Ignored for payments in Telegram Stars.
  final bool? needEmail;

  /// Pass True if you require the user's shipping address to complete the
  /// order. Ignored for payments in Telegram Stars.
  final bool? needShippingAddress;

  /// Pass True if the user's phone number should be sent to the provider.
  /// Ignored for payments in Telegram Stars.
  final bool? sendPhoneNumberToProvider;

  /// Pass True if the user's email address should be sent to the provider.
  /// Ignored for payments in Telegram Stars.
  final bool? sendEmailToProvider;

  /// Pass True if the final price depends on the shipping method. Ignored for
  /// payments in Telegram Stars.
  final bool? isFlexible;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// A JSON-serialized object containing the parameters of the suggested post
  /// to send; for direct messages chats only. If the message is sent as a reply
  /// to another suggested post, then that suggested post is automatically
  /// declined.
  final SuggestedPostParameters? suggestedPostParameters;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// A JSON-serialized object for an inline keyboard. If empty, one 'Pay total
  /// price' button will be shown. If not empty, the first button must be a Pay
  /// button.
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'sendInvoice';

  @override
  Map<String, Object?> parameters() => {
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic_id': ?directMessagesTopicId,
    'title': title,
    'description': description,
    'payload': payload,
    'provider_token': ?providerToken,
    'currency': currency,
    'prices': [for (final e in prices) e.toJson()],
    'max_tip_amount': ?maxTipAmount,
    'suggested_tip_amounts': ?suggestedTipAmounts,
    'start_parameter': ?startParameter,
    'provider_data': ?providerData,
    'photo_url': ?photoUrl,
    'photo_size': ?photoSize,
    'photo_width': ?photoWidth,
    'photo_height': ?photoHeight,
    'need_name': ?needName,
    'need_phone_number': ?needPhoneNumber,
    'need_email': ?needEmail,
    'need_shipping_address': ?needShippingAddress,
    'send_phone_number_to_provider': ?sendPhoneNumberToProvider,
    'send_email_to_provider': ?sendEmailToProvider,
    'is_flexible': ?isFlexible,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'suggested_post_parameters': ?suggestedPostParameters?.toJson(),
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to create a link for an invoice. Returns the created invoice
/// link as String on success.
final class CreateInvoiceLink implements BotApiMethod<String> {
  /// The call of `createInvoiceLink` with its parameters.
  const CreateInvoiceLink({
    required this.title,
    required this.description,
    required this.payload,
    required this.currency,
    required this.prices,
    this.businessConnectionId,
    this.providerToken,
    this.subscriptionPeriod,
    this.maxTipAmount,
    this.suggestedTipAmounts,
    this.providerData,
    this.photoUrl,
    this.photoSize,
    this.photoWidth,
    this.photoHeight,
    this.needName,
    this.needPhoneNumber,
    this.needEmail,
    this.needShippingAddress,
    this.sendPhoneNumberToProvider,
    this.sendEmailToProvider,
    this.isFlexible,
  });

  /// Unique identifier of the business connection on behalf of which the link
  /// will be created. For payments in Telegram Stars only.
  final String? businessConnectionId;

  /// Product name, 1-32 characters
  final String title;

  /// Product description, 1-255 characters
  final String description;

  /// Bot-defined invoice payload, 1-128 bytes. This will not be displayed to
  /// the user; use it for your internal processes.
  final String payload;

  /// Payment provider token, obtained via @BotFather. Pass an empty string for
  /// payments in Telegram Stars.
  final String? providerToken;

  /// Three-letter ISO 4217 currency code, see more on currencies. Pass “XTR”
  /// for payments in Telegram Stars.
  final String currency;

  /// Price breakdown, a JSON-serialized list of components (e.g. product price,
  /// tax, discount, delivery cost, delivery tax, bonus, etc.). Must contain
  /// exactly one item for payments in Telegram Stars.
  final List<LabeledPrice> prices;

  /// The number of seconds the subscription will be active for before the next
  /// payment. The currency must be set to “XTR” (Telegram Stars) if the
  /// parameter is used. Currently, it must always be 2592000 (30 days) if
  /// specified. Any number of subscriptions can be active for a given bot at
  /// the same time, including multiple concurrent subscriptions from the same
  /// user. Subscription price must not exceed 10000 Telegram Stars.
  final int? subscriptionPeriod;

  /// The maximum accepted amount for tips in the smallest units of the currency
  /// (integer, not float/double). For example, for a maximum tip of US$ 1.45
  /// pass max_tip_amount = 145. See the exp parameter in currencies.json; it
  /// shows the number of digits past the decimal point for each currency (2 for
  /// the majority of currencies). Defaults to 0. Not supported for payments in
  /// Telegram Stars.
  final int? maxTipAmount;

  /// A JSON-serialized Array of suggested amounts of tips in the smallest units
  /// of the currency (integer, not float/double). At most 4 suggested tip
  /// amounts can be specified. The suggested tip amounts must be positive,
  /// passed in a strictly increasing order and must not exceed max_tip_amount.
  final List<int>? suggestedTipAmounts;

  /// JSON-serialized data about the invoice, which will be shared with the
  /// payment provider. A detailed description of the required fields should be
  /// provided by the payment provider.
  final String? providerData;

  /// URL of the product photo for the invoice. Can be a photo of the goods or a
  /// marketing image for a service.
  final String? photoUrl;

  /// Photo size in bytes
  final int? photoSize;

  /// Photo width
  final int? photoWidth;

  /// Photo height
  final int? photoHeight;

  /// Pass True if you require the user's full name to complete the order.
  /// Ignored for payments in Telegram Stars.
  final bool? needName;

  /// Pass True if you require the user's phone number to complete the order.
  /// Ignored for payments in Telegram Stars.
  final bool? needPhoneNumber;

  /// Pass True if you require the user's email address to complete the order.
  /// Ignored for payments in Telegram Stars.
  final bool? needEmail;

  /// Pass True if you require the user's shipping address to complete the
  /// order. Ignored for payments in Telegram Stars.
  final bool? needShippingAddress;

  /// Pass True if the user's phone number should be sent to the provider.
  /// Ignored for payments in Telegram Stars.
  final bool? sendPhoneNumberToProvider;

  /// Pass True if the user's email address should be sent to the provider.
  /// Ignored for payments in Telegram Stars.
  final bool? sendEmailToProvider;

  /// Pass True if the final price depends on the shipping method. Ignored for
  /// payments in Telegram Stars.
  final bool? isFlexible;

  @override
  String get methodName => 'createInvoiceLink';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'title': title,
    'description': description,
    'payload': payload,
    'provider_token': ?providerToken,
    'currency': currency,
    'prices': [for (final e in prices) e.toJson()],
    'subscription_period': ?subscriptionPeriod,
    'max_tip_amount': ?maxTipAmount,
    'suggested_tip_amounts': ?suggestedTipAmounts,
    'provider_data': ?providerData,
    'photo_url': ?photoUrl,
    'photo_size': ?photoSize,
    'photo_width': ?photoWidth,
    'photo_height': ?photoHeight,
    'need_name': ?needName,
    'need_phone_number': ?needPhoneNumber,
    'need_email': ?needEmail,
    'need_shipping_address': ?needShippingAddress,
    'send_phone_number_to_provider': ?sendPhoneNumberToProvider,
    'send_email_to_provider': ?sendEmailToProvider,
    'is_flexible': ?isFlexible,
  };

  @override
  String readResult(Object? json) => json! as String;
}

/// If you sent an invoice requesting a shipping address and the parameter
/// is_flexible was specified, the Bot API will send an Update with a
/// shipping_query field to the bot. Use this method to reply to shipping
/// queries. On success, True is returned.
final class AnswerShippingQuery implements BotApiMethod<bool> {
  /// The call of `answerShippingQuery` with its parameters.
  const AnswerShippingQuery({
    required this.shippingQueryId,
    required this.ok,
    this.shippingOptions,
    this.errorMessage,
  });

  /// Unique identifier for the query to be answered
  final String shippingQueryId;

  /// Pass True if delivery to the specified address is possible and False if
  /// there are any problems (for example, if delivery to the specified address
  /// is not possible)
  final bool ok;

  /// Required if ok is True. A JSON-serialized Array of available shipping
  /// options.
  final List<ShippingOption>? shippingOptions;

  /// Required if ok is False. Error message in human-readable form that
  /// explains why it is impossible to complete the order (e.g. “Sorry, delivery
  /// to your desired address is unavailable”). Telegram will display this
  /// message to the user.
  final String? errorMessage;

  @override
  String get methodName => 'answerShippingQuery';

  @override
  Map<String, Object?> parameters() => {
    'shipping_query_id': shippingQueryId,
    'ok': ok,
    if (shippingOptions case final shippingOptions?)
      'shipping_options': [for (final e in shippingOptions) e.toJson()],
    'error_message': ?errorMessage,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Once the user has confirmed their payment and shipping details, the Bot API
/// sends the final confirmation in the form of an Update with the field
/// pre_checkout_query. Use this method to respond to such pre-checkout queries.
/// On success, True is returned. Note: The Bot API must receive an answer
/// within 10 seconds after the pre-checkout query was sent.
final class AnswerPreCheckoutQuery implements BotApiMethod<bool> {
  /// The call of `answerPreCheckoutQuery` with its parameters.
  const AnswerPreCheckoutQuery({
    required this.preCheckoutQueryId,
    required this.ok,
    this.errorMessage,
  });

  /// Unique identifier for the query to be answered
  final String preCheckoutQueryId;

  /// Specify True if everything is alright (goods are available, etc.) and the
  /// bot is ready to proceed with the order. Use False if there are any
  /// problems.
  final bool ok;

  /// Required if ok is False. Error message in human-readable form that
  /// explains the reason for failure to proceed with the checkout (e.g. "Sorry,
  /// somebody just bought the last of our amazing black T-shirts while you were
  /// busy filling out your payment details. Please choose a different color or
  /// garment!"). Telegram will display this message to the user.
  final String? errorMessage;

  @override
  String get methodName => 'answerPreCheckoutQuery';

  @override
  Map<String, Object?> parameters() => {
    'pre_checkout_query_id': preCheckoutQueryId,
    'ok': ok,
    'error_message': ?errorMessage,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// A method to get the current Telegram Stars balance of the bot. Requires no
/// parameters. On success, returns a StarAmount object.
final class GetMyStarBalance implements BotApiMethod<StarAmount> {
  /// The call of `getMyStarBalance` with its parameters.
  const GetMyStarBalance();

  @override
  String get methodName => 'getMyStarBalance';

  @override
  Map<String, Object?> parameters() => {};

  @override
  StarAmount readResult(Object? json) =>
      StarAmount.fromJson(json! as Map<String, Object?>);
}

/// Returns the bot's Telegram Star transactions in chronological order. On
/// success, returns a StarTransactions object.
final class GetStarTransactions implements BotApiMethod<StarTransactions> {
  /// The call of `getStarTransactions` with its parameters.
  const GetStarTransactions({this.offset, this.limit});

  /// Number of transactions to skip in the response
  final int? offset;

  /// The maximum number of transactions to be retrieved. Values between 1-100
  /// are accepted. Defaults to 100.
  final int? limit;

  @override
  String get methodName => 'getStarTransactions';

  @override
  Map<String, Object?> parameters() => {'offset': ?offset, 'limit': ?limit};

  @override
  StarTransactions readResult(Object? json) =>
      StarTransactions.fromJson(json! as Map<String, Object?>);
}

/// Refunds a successful payment in Telegram Stars. Returns True on success.
final class RefundStarPayment implements BotApiMethod<bool> {
  /// The call of `refundStarPayment` with its parameters.
  const RefundStarPayment({
    required this.userId,
    required this.telegramPaymentChargeId,
  });

  /// Identifier of the user whose payment will be refunded
  final int userId;

  /// Telegram payment identifier
  final String telegramPaymentChargeId;

  @override
  String get methodName => 'refundStarPayment';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'telegram_payment_charge_id': telegramPaymentChargeId,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Allows the bot to cancel or re-enable extension of a subscription paid in
/// Telegram Stars. Returns True on success.
final class EditUserStarSubscription implements BotApiMethod<bool> {
  /// The call of `editUserStarSubscription` with its parameters.
  const EditUserStarSubscription({
    required this.userId,
    required this.telegramPaymentChargeId,
    required this.isCanceled,
  });

  /// Identifier of the user whose subscription will be edited
  final int userId;

  /// Telegram payment identifier for the subscription
  final String telegramPaymentChargeId;

  /// Pass True to cancel extension of the user subscription; the subscription
  /// must be active up to the end of the current subscription period. Pass
  /// False to allow the user to re-enable a subscription that was previously
  /// canceled by the bot.
  final bool isCanceled;

  @override
  String get methodName => 'editUserStarSubscription';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'telegram_payment_charge_id': telegramPaymentChargeId,
    'is_canceled': isCanceled,
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Informs a user that some of the Telegram Passport elements they provided
/// contain errors. The user will not be able to re-submit their Passport to you
/// until the errors are fixed (the contents of the field for which you returned
/// the error must change). Returns True on success.
///
/// Use this if the data submitted by the user doesn't satisfy the standards
/// your service requires for any reason. For example, if a birthday date seems
/// invalid, a submitted document is blurry, a scan shows evidence of tampering,
/// etc. Supply some details in the error message to make sure the user knows
/// how to correct the issues.
final class SetPassportDataErrors implements BotApiMethod<bool> {
  /// The call of `setPassportDataErrors` with its parameters.
  const SetPassportDataErrors({required this.userId, required this.errors});

  /// User identifier
  final int userId;

  /// A JSON-serialized Array describing the errors
  final List<PassportElementError> errors;

  @override
  String get methodName => 'setPassportDataErrors';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'errors': [for (final e in errors) e.toJson()],
  };

  @override
  bool readResult(Object? json) => json! as bool;
}

/// Use this method to send a game. On success, the sent Message is returned.
final class SendGame implements BotApiMethod<Message> {
  /// The call of `sendGame` with its parameters.
  const SendGame({
    required this.chatId,
    required this.gameShortName,
    this.businessConnectionId,
    this.messageThreadId,
    this.disableNotification,
    this.protectContent,
    this.allowPaidBroadcast,
    this.messageEffectId,
    this.replyParameters,
    this.replyMarkup,
  });

  /// Unique identifier of the business connection on behalf of which the
  /// message will be sent
  final String? businessConnectionId;

  /// Unique identifier for the target chat or username of the target bot in the
  /// format @username. Games can't be sent to channel direct messages chats and
  /// channel chats.
  final Object chatId;

  /// Unique identifier for the target message thread (topic) of a forum; for
  /// forum supergroups and private chats of bots with forum topic mode enabled
  /// only
  final int? messageThreadId;

  /// Short name of the game, serves as the unique identifier for the game. Set
  /// up your games via @BotFather.
  final String gameShortName;

  /// Sends the message silently. Users will receive a notification with no
  /// sound.
  final bool? disableNotification;

  /// Protects the contents of the sent message from forwarding and saving
  final bool? protectContent;

  /// Pass True to allow up to 1000 messages per second, ignoring broadcasting
  /// limits for a fee of 0.1 Telegram Stars per message. The relevant Stars
  /// will be withdrawn from the bot's balance.
  final bool? allowPaidBroadcast;

  /// Unique identifier of the message effect to be added to the message; for
  /// private chats only
  final String? messageEffectId;

  /// Description of the message to reply to
  final ReplyParameters? replyParameters;

  /// A JSON-serialized object for an inline keyboard. If empty, one 'Play
  /// game_title' button will be shown. If not empty, the first button must
  /// launch the game.
  final InlineKeyboardMarkup? replyMarkup;

  @override
  String get methodName => 'sendGame';

  @override
  Map<String, Object?> parameters() => {
    'business_connection_id': ?businessConnectionId,
    'chat_id': chatId,
    'message_thread_id': ?messageThreadId,
    'game_short_name': gameShortName,
    'disable_notification': ?disableNotification,
    'protect_content': ?protectContent,
    'allow_paid_broadcast': ?allowPaidBroadcast,
    'message_effect_id': ?messageEffectId,
    'reply_parameters': ?replyParameters?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };

  @override
  Message readResult(Object? json) =>
      Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to set the score of the specified user in a game message. On
/// success, if the message is not an inline message, the Message is returned;
/// otherwise, True is returned. Returns an error if the new score is not
/// greater than the user's current score in the chat and force is False.
final class SetGameScore implements BotApiMethod<Message?> {
  /// The call of `setGameScore` with its parameters.
  const SetGameScore({
    required this.userId,
    required this.score,
    this.force,
    this.disableEditMessage,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
  });

  /// User identifier
  final int userId;

  /// New score, must be non-negative
  final int score;

  /// Pass True if the high score is allowed to decrease. This can be useful
  /// when fixing mistakes or banning cheaters.
  final bool? force;

  /// Pass True if the game message should not be automatically edited to
  /// include the current scoreboard
  final bool? disableEditMessage;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat.
  final int? chatId;

  /// Required if inline_message_id is not specified. Identifier of the sent
  /// message.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  @override
  String get methodName => 'setGameScore';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'score': score,
    'force': ?force,
    'disable_edit_message': ?disableEditMessage,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
  };

  @override
  Message? readResult(Object? json) =>
      json is bool ? null : Message.fromJson(json! as Map<String, Object?>);
}

/// Use this method to get data for high score tables. Will return the score of
/// the specified user and several of their neighbors in a game. Returns an
/// Array of GameHighScore objects.
///
/// This method will currently return scores for the target user, plus two of
/// their closest neighbors on each side. Will also return the top three users
/// if the user and their neighbors are not among them. Please note that this
/// behavior is subject to change.
final class GetGameHighScores implements BotApiMethod<List<GameHighScore>> {
  /// The call of `getGameHighScores` with its parameters.
  const GetGameHighScores({
    required this.userId,
    this.chatId,
    this.messageId,
    this.inlineMessageId,
  });

  /// Target user id
  final int userId;

  /// Required if inline_message_id is not specified. Unique identifier for the
  /// target chat.
  final int? chatId;

  /// Required if inline_message_id is not specified. Identifier of the sent
  /// message.
  final int? messageId;

  /// Required if chat_id and message_id are not specified. Identifier of the
  /// inline message.
  final String? inlineMessageId;

  @override
  String get methodName => 'getGameHighScores';

  @override
  Map<String, Object?> parameters() => {
    'user_id': userId,
    'chat_id': ?chatId,
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
  };

  @override
  List<GameHighScore> readResult(Object? json) => [
    for (final e in json! as List<Object?>)
      GameHighScore.fromJson(e! as Map<String, Object?>),
  ];
}
