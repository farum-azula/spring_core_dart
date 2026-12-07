// Written by tool/telegram_bot_api.dart: do not edit.
// ignore_for_file: lines_longer_than_80_chars

part of 'telegram_bot_api.dart';

/// This object represents an incoming update.At most one of the optional fields
/// can be present in any given update.
final class Update {
  /// An Update of its fields.
  const Update({
    required this.updateId,
    this.message,
    this.editedMessage,
    this.channelPost,
    this.editedChannelPost,
    this.businessConnection,
    this.businessMessage,
    this.editedBusinessMessage,
    this.deletedBusinessMessages,
    this.guestMessage,
    this.messageReaction,
    this.messageReactionCount,
    this.inlineQuery,
    this.chosenInlineResult,
    this.callbackQuery,
    this.widgetQuery,
    this.sharedWidgetQuery,
    this.shippingQuery,
    this.preCheckoutQuery,
    this.purchasedPaidMedia,
    this.poll,
    this.pollAnswer,
    this.myChatMember,
    this.chatMember,
    this.chatJoinRequest,
    this.chatBoost,
    this.removedChatBoost,
    this.managedBot,
    this.subscription,
    this.stoppedMessageGeneration,
    this.json = const {},
  });

  /// Reads an Update from the JSON of the Bot API; unknown fields are ignored.
  factory Update.fromJson(Map<String, Object?> json) => Update(
    updateId: (json['update_id']! as num).toInt(),
    message: json['message'] == null
        ? null
        : Message.fromJson(json['message']! as Map<String, Object?>),
    editedMessage: json['edited_message'] == null
        ? null
        : Message.fromJson(json['edited_message']! as Map<String, Object?>),
    channelPost: json['channel_post'] == null
        ? null
        : Message.fromJson(json['channel_post']! as Map<String, Object?>),
    editedChannelPost: json['edited_channel_post'] == null
        ? null
        : Message.fromJson(
            json['edited_channel_post']! as Map<String, Object?>,
          ),
    businessConnection: json['business_connection'] == null
        ? null
        : BusinessConnection.fromJson(
            json['business_connection']! as Map<String, Object?>,
          ),
    businessMessage: json['business_message'] == null
        ? null
        : Message.fromJson(json['business_message']! as Map<String, Object?>),
    editedBusinessMessage: json['edited_business_message'] == null
        ? null
        : Message.fromJson(
            json['edited_business_message']! as Map<String, Object?>,
          ),
    deletedBusinessMessages: json['deleted_business_messages'] == null
        ? null
        : BusinessMessagesDeleted.fromJson(
            json['deleted_business_messages']! as Map<String, Object?>,
          ),
    guestMessage: json['guest_message'] == null
        ? null
        : Message.fromJson(json['guest_message']! as Map<String, Object?>),
    messageReaction: json['message_reaction'] == null
        ? null
        : MessageReactionUpdated.fromJson(
            json['message_reaction']! as Map<String, Object?>,
          ),
    messageReactionCount: json['message_reaction_count'] == null
        ? null
        : MessageReactionCountUpdated.fromJson(
            json['message_reaction_count']! as Map<String, Object?>,
          ),
    inlineQuery: json['inline_query'] == null
        ? null
        : InlineQuery.fromJson(json['inline_query']! as Map<String, Object?>),
    chosenInlineResult: json['chosen_inline_result'] == null
        ? null
        : ChosenInlineResult.fromJson(
            json['chosen_inline_result']! as Map<String, Object?>,
          ),
    callbackQuery: json['callback_query'] == null
        ? null
        : CallbackQuery.fromJson(
            json['callback_query']! as Map<String, Object?>,
          ),
    widgetQuery: json['widget_query'] == null
        ? null
        : WidgetQuery.fromJson(json['widget_query']! as Map<String, Object?>),
    sharedWidgetQuery: json['shared_widget_query'] == null
        ? null
        : SharedWidgetQuery.fromJson(
            json['shared_widget_query']! as Map<String, Object?>,
          ),
    shippingQuery: json['shipping_query'] == null
        ? null
        : ShippingQuery.fromJson(
            json['shipping_query']! as Map<String, Object?>,
          ),
    preCheckoutQuery: json['pre_checkout_query'] == null
        ? null
        : PreCheckoutQuery.fromJson(
            json['pre_checkout_query']! as Map<String, Object?>,
          ),
    purchasedPaidMedia: json['purchased_paid_media'] == null
        ? null
        : PaidMediaPurchased.fromJson(
            json['purchased_paid_media']! as Map<String, Object?>,
          ),
    poll: json['poll'] == null
        ? null
        : Poll.fromJson(json['poll']! as Map<String, Object?>),
    pollAnswer: json['poll_answer'] == null
        ? null
        : PollAnswer.fromJson(json['poll_answer']! as Map<String, Object?>),
    myChatMember: json['my_chat_member'] == null
        ? null
        : ChatMemberUpdated.fromJson(
            json['my_chat_member']! as Map<String, Object?>,
          ),
    chatMember: json['chat_member'] == null
        ? null
        : ChatMemberUpdated.fromJson(
            json['chat_member']! as Map<String, Object?>,
          ),
    chatJoinRequest: json['chat_join_request'] == null
        ? null
        : ChatJoinRequest.fromJson(
            json['chat_join_request']! as Map<String, Object?>,
          ),
    chatBoost: json['chat_boost'] == null
        ? null
        : ChatBoostUpdated.fromJson(
            json['chat_boost']! as Map<String, Object?>,
          ),
    removedChatBoost: json['removed_chat_boost'] == null
        ? null
        : ChatBoostRemoved.fromJson(
            json['removed_chat_boost']! as Map<String, Object?>,
          ),
    managedBot: json['managed_bot'] == null
        ? null
        : ManagedBotUpdated.fromJson(
            json['managed_bot']! as Map<String, Object?>,
          ),
    subscription: json['subscription'] == null
        ? null
        : BotSubscriptionUpdated.fromJson(
            json['subscription']! as Map<String, Object?>,
          ),
    stoppedMessageGeneration: json['stopped_message_generation'] == null
        ? null
        : MessageGenerationStopped.fromJson(
            json['stopped_message_generation']! as Map<String, Object?>,
          ),
    json: json,
  );

  /// The update's unique identifier. Update identifiers start from a certain
  /// positive number and increase sequentially. This identifier becomes
  /// especially handy if you're using webhooks, since it allows you to ignore
  /// repeated updates or to restore the correct update sequence, should they
  /// get out of order. If there are no new updates for at least a week, then
  /// the identifier of the next update will be chosen randomly instead of
  /// sequentially.
  final int updateId;

  /// Optional. New incoming message of any kind - text, photo, sticker, etc.
  final Message? message;

  /// Optional. New version of a message that is known to the bot and was
  /// edited. This update may at times be triggered by changes to message fields
  /// that are either unavailable or not actively used by your bot.
  final Message? editedMessage;

  /// Optional. New incoming channel post of any kind - text, photo, sticker,
  /// etc.
  final Message? channelPost;

  /// Optional. New version of a channel post that is known to the bot and was
  /// edited. This update may at times be triggered by changes to message fields
  /// that are either unavailable or not actively used by your bot.
  final Message? editedChannelPost;

  /// Optional. The bot was connected to or disconnected from a business
  /// account, or a user edited an existing connection with the bot
  final BusinessConnection? businessConnection;

  /// Optional. New message from a connected business account
  final Message? businessMessage;

  /// Optional. New version of a message from a connected business account
  final Message? editedBusinessMessage;

  /// Optional. Messages were deleted from a connected business account
  final BusinessMessagesDeleted? deletedBusinessMessages;

  /// Optional. New guest message. The bot can use the field
  /// Message.guest_query_id and the method answerGuestQuery to send a message
  /// in response.
  final Message? guestMessage;

  /// Optional. A reaction to a message was changed by a user. The bot must be
  /// an administrator in the chat and must explicitly specify
  /// "message_reaction" in the list of allowed_updates to receive these
  /// updates. The update isn't received for reactions set by bots.
  final MessageReactionUpdated? messageReaction;

  /// Optional. Reactions to a message with anonymous reactions were changed.
  /// The bot must be an administrator in the chat and must explicitly specify
  /// "message_reaction_count" in the list of allowed_updates to receive these
  /// updates. The updates are grouped and can be sent with a delay of up to a
  /// few minutes.
  final MessageReactionCountUpdated? messageReactionCount;

  /// Optional. New incoming inline query
  final InlineQuery? inlineQuery;

  /// Optional. The result of an inline query that was chosen by a user and sent
  /// to their chat partner. Please see our documentation on the feedback
  /// collecting for details on how to enable these updates for your bot. The
  /// updates can also be enabled using the parameter
  /// inline_feedback_share_denominator of the method setMySettings.
  final ChosenInlineResult? chosenInlineResult;

  /// Optional. New incoming callback query
  final CallbackQuery? callbackQuery;

  /// Optional. New incoming query from a widget in a message sent by the bot or
  /// via the bot
  final WidgetQuery? widgetQuery;

  /// Optional. New incoming query from a forwarded message with a shared widget
  final SharedWidgetQuery? sharedWidgetQuery;

  /// Optional. New incoming shipping query. Only for invoices with flexible
  /// price.
  final ShippingQuery? shippingQuery;

  /// Optional. New incoming pre-checkout query. Contains full information about
  /// checkout.
  final PreCheckoutQuery? preCheckoutQuery;

  /// Optional. A user purchased paid media with a non-empty payload sent by the
  /// bot in a non-channel chat
  final PaidMediaPurchased? purchasedPaidMedia;

  /// Optional. New poll state. Bots receive only updates about manually stopped
  /// polls and polls which are sent by the bot.
  final Poll? poll;

  /// Optional. A user changed their answer in a non-anonymous poll. Bots
  /// receive new votes only in polls that were sent by the bot itself.
  final PollAnswer? pollAnswer;

  /// Optional. The bot's chat member status was updated in a chat. For private
  /// chats, this update is received only when the bot is blocked or unblocked
  /// by the user.
  final ChatMemberUpdated? myChatMember;

  /// Optional. A chat member's status was updated in a chat. The bot must be an
  /// administrator in the chat and must explicitly specify "chat_member" in the
  /// list of allowed_updates to receive these updates.
  final ChatMemberUpdated? chatMember;

  /// Optional. A request to join the chat has been sent. The bot must have the
  /// can_invite_users administrator right in the chat to receive these updates.
  final ChatJoinRequest? chatJoinRequest;

  /// Optional. A chat boost was added or changed. The bot must be an
  /// administrator in the chat to receive these updates.
  final ChatBoostUpdated? chatBoost;

  /// Optional. A boost was removed from a chat. The bot must be an
  /// administrator in the chat to receive these updates.
  final ChatBoostRemoved? removedChatBoost;

  /// Optional. A new bot was created to be managed by the bot, or the token or
  /// owner of a managed bot was changed
  final ManagedBotUpdated? managedBot;

  /// Optional. User payment subscription has changed
  final BotSubscriptionUpdated? subscription;

  /// Optional. A user asked the bot to stop the generation of a message
  final MessageGenerationStopped? stoppedMessageGeneration;

  /// The update as Telegram sent it: an update of a kind newer than the model is read from here.
  final Map<String, Object?> json;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'update_id': updateId,
    'message': ?message?.toJson(),
    'edited_message': ?editedMessage?.toJson(),
    'channel_post': ?channelPost?.toJson(),
    'edited_channel_post': ?editedChannelPost?.toJson(),
    'business_connection': ?businessConnection?.toJson(),
    'business_message': ?businessMessage?.toJson(),
    'edited_business_message': ?editedBusinessMessage?.toJson(),
    'deleted_business_messages': ?deletedBusinessMessages?.toJson(),
    'guest_message': ?guestMessage?.toJson(),
    'message_reaction': ?messageReaction?.toJson(),
    'message_reaction_count': ?messageReactionCount?.toJson(),
    'inline_query': ?inlineQuery?.toJson(),
    'chosen_inline_result': ?chosenInlineResult?.toJson(),
    'callback_query': ?callbackQuery?.toJson(),
    'widget_query': ?widgetQuery?.toJson(),
    'shared_widget_query': ?sharedWidgetQuery?.toJson(),
    'shipping_query': ?shippingQuery?.toJson(),
    'pre_checkout_query': ?preCheckoutQuery?.toJson(),
    'purchased_paid_media': ?purchasedPaidMedia?.toJson(),
    'poll': ?poll?.toJson(),
    'poll_answer': ?pollAnswer?.toJson(),
    'my_chat_member': ?myChatMember?.toJson(),
    'chat_member': ?chatMember?.toJson(),
    'chat_join_request': ?chatJoinRequest?.toJson(),
    'chat_boost': ?chatBoost?.toJson(),
    'removed_chat_boost': ?removedChatBoost?.toJson(),
    'managed_bot': ?managedBot?.toJson(),
    'subscription': ?subscription?.toJson(),
    'stopped_message_generation': ?stoppedMessageGeneration?.toJson(),
  };
}

/// Describes the current status of a webhook.
final class WebhookInfo {
  /// A WebhookInfo of its fields.
  const WebhookInfo({
    required this.url,
    required this.hasCustomCertificate,
    required this.pendingUpdateCount,
    this.ipAddress,
    this.lastErrorDate,
    this.lastErrorMessage,
    this.lastSynchronizationErrorDate,
    this.maxConnections,
    this.allowedUpdates,
  });

  /// Reads a WebhookInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory WebhookInfo.fromJson(Map<String, Object?> json) => WebhookInfo(
    url: json['url']! as String,
    hasCustomCertificate: json['has_custom_certificate']! as bool,
    pendingUpdateCount: (json['pending_update_count']! as num).toInt(),
    ipAddress: json['ip_address'] == null
        ? null
        : json['ip_address']! as String,
    lastErrorDate: json['last_error_date'] == null
        ? null
        : (json['last_error_date']! as num).toInt(),
    lastErrorMessage: json['last_error_message'] == null
        ? null
        : json['last_error_message']! as String,
    lastSynchronizationErrorDate:
        json['last_synchronization_error_date'] == null
        ? null
        : (json['last_synchronization_error_date']! as num).toInt(),
    maxConnections: json['max_connections'] == null
        ? null
        : (json['max_connections']! as num).toInt(),
    allowedUpdates: json['allowed_updates'] == null
        ? null
        : [
            for (final e in json['allowed_updates']! as List<Object?>)
              e! as String,
          ],
  );

  /// Webhook URL, may be empty if webhook is not set up
  final String url;

  /// True, if a custom certificate was provided for webhook certificate checks
  final bool hasCustomCertificate;

  /// Number of updates awaiting delivery
  final int pendingUpdateCount;

  /// Optional. Currently used webhook IP address
  final String? ipAddress;

  /// Optional. Unix time for the most recent error that happened when trying to
  /// deliver an update via webhook
  final int? lastErrorDate;

  /// Optional. Error message in human-readable format for the most recent error
  /// that happened when trying to deliver an update via webhook
  final String? lastErrorMessage;

  /// Optional. Unix time of the most recent error that happened when trying to
  /// synchronize available updates with Telegram datacenters
  final int? lastSynchronizationErrorDate;

  /// Optional. The maximum allowed number of simultaneous HTTPS connections to
  /// the webhook for update delivery
  final int? maxConnections;

  /// Optional. A list of update types the bot is subscribed to. Defaults to all
  /// update types except chat_member, message_reaction, and
  /// message_reaction_count.
  final List<String>? allowedUpdates;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'url': url,
    'has_custom_certificate': hasCustomCertificate,
    'pending_update_count': pendingUpdateCount,
    'ip_address': ?ipAddress,
    'last_error_date': ?lastErrorDate,
    'last_error_message': ?lastErrorMessage,
    'last_synchronization_error_date': ?lastSynchronizationErrorDate,
    'max_connections': ?maxConnections,
    'allowed_updates': ?allowedUpdates,
  };
}

/// The kinds of [Update]: which of its fields is set.
enum UpdateKind {
  /// Optional. New incoming message of any kind - text, photo, sticker, etc.
  message('message', Message),

  /// Optional. New version of a message that is known to the bot and was
  /// edited. This update may at times be triggered by changes to message fields
  /// that are either unavailable or not actively used by your bot.
  editedMessage('edited_message', Message),

  /// Optional. New incoming channel post of any kind - text, photo, sticker,
  /// etc.
  channelPost('channel_post', Message),

  /// Optional. New version of a channel post that is known to the bot and was
  /// edited. This update may at times be triggered by changes to message fields
  /// that are either unavailable or not actively used by your bot.
  editedChannelPost('edited_channel_post', Message),

  /// Optional. The bot was connected to or disconnected from a business
  /// account, or a user edited an existing connection with the bot
  businessConnection('business_connection', BusinessConnection),

  /// Optional. New message from a connected business account
  businessMessage('business_message', Message),

  /// Optional. New version of a message from a connected business account
  editedBusinessMessage('edited_business_message', Message),

  /// Optional. Messages were deleted from a connected business account
  deletedBusinessMessages('deleted_business_messages', BusinessMessagesDeleted),

  /// Optional. New guest message. The bot can use the field
  /// Message.guest_query_id and the method answerGuestQuery to send a message
  /// in response.
  guestMessage('guest_message', Message),

  /// Optional. A reaction to a message was changed by a user. The bot must be
  /// an administrator in the chat and must explicitly specify
  /// "message_reaction" in the list of allowed_updates to receive these
  /// updates. The update isn't received for reactions set by bots.
  messageReaction('message_reaction', MessageReactionUpdated),

  /// Optional. Reactions to a message with anonymous reactions were changed.
  /// The bot must be an administrator in the chat and must explicitly specify
  /// "message_reaction_count" in the list of allowed_updates to receive these
  /// updates. The updates are grouped and can be sent with a delay of up to a
  /// few minutes.
  messageReactionCount('message_reaction_count', MessageReactionCountUpdated),

  /// Optional. New incoming inline query
  inlineQuery('inline_query', InlineQuery),

  /// Optional. The result of an inline query that was chosen by a user and sent
  /// to their chat partner. Please see our documentation on the feedback
  /// collecting for details on how to enable these updates for your bot. The
  /// updates can also be enabled using the parameter
  /// inline_feedback_share_denominator of the method setMySettings.
  chosenInlineResult('chosen_inline_result', ChosenInlineResult),

  /// Optional. New incoming callback query
  callbackQuery('callback_query', CallbackQuery),

  /// Optional. New incoming query from a widget in a message sent by the bot or
  /// via the bot
  widgetQuery('widget_query', WidgetQuery),

  /// Optional. New incoming query from a forwarded message with a shared widget
  sharedWidgetQuery('shared_widget_query', SharedWidgetQuery),

  /// Optional. New incoming shipping query. Only for invoices with flexible
  /// price.
  shippingQuery('shipping_query', ShippingQuery),

  /// Optional. New incoming pre-checkout query. Contains full information about
  /// checkout.
  preCheckoutQuery('pre_checkout_query', PreCheckoutQuery),

  /// Optional. A user purchased paid media with a non-empty payload sent by the
  /// bot in a non-channel chat
  purchasedPaidMedia('purchased_paid_media', PaidMediaPurchased),

  /// Optional. New poll state. Bots receive only updates about manually stopped
  /// polls and polls which are sent by the bot.
  poll('poll', Poll),

  /// Optional. A user changed their answer in a non-anonymous poll. Bots
  /// receive new votes only in polls that were sent by the bot itself.
  pollAnswer('poll_answer', PollAnswer),

  /// Optional. The bot's chat member status was updated in a chat. For private
  /// chats, this update is received only when the bot is blocked or unblocked
  /// by the user.
  myChatMember('my_chat_member', ChatMemberUpdated),

  /// Optional. A chat member's status was updated in a chat. The bot must be an
  /// administrator in the chat and must explicitly specify "chat_member" in the
  /// list of allowed_updates to receive these updates.
  chatMember('chat_member', ChatMemberUpdated),

  /// Optional. A request to join the chat has been sent. The bot must have the
  /// can_invite_users administrator right in the chat to receive these updates.
  chatJoinRequest('chat_join_request', ChatJoinRequest),

  /// Optional. A chat boost was added or changed. The bot must be an
  /// administrator in the chat to receive these updates.
  chatBoost('chat_boost', ChatBoostUpdated),

  /// Optional. A boost was removed from a chat. The bot must be an
  /// administrator in the chat to receive these updates.
  removedChatBoost('removed_chat_boost', ChatBoostRemoved),

  /// Optional. A new bot was created to be managed by the bot, or the token or
  /// owner of a managed bot was changed
  managedBot('managed_bot', ManagedBotUpdated),

  /// Optional. User payment subscription has changed
  subscription('subscription', BotSubscriptionUpdated),

  /// Optional. A user asked the bot to stop the generation of a message
  stoppedMessageGeneration(
    'stopped_message_generation',
    MessageGenerationStopped,
  );

  UpdateKind(this.apiName, this.payloadType);

  /// The field's name on the Bot API, as `allowed_updates` names it.
  final String apiName;

  /// The class of the field's value.
  final Type payloadType;

  /// The field's value in [update], or `null`.
  Object? payloadOf(Update update) => switch (this) {
    UpdateKind.message => update.message,
    UpdateKind.editedMessage => update.editedMessage,
    UpdateKind.channelPost => update.channelPost,
    UpdateKind.editedChannelPost => update.editedChannelPost,
    UpdateKind.businessConnection => update.businessConnection,
    UpdateKind.businessMessage => update.businessMessage,
    UpdateKind.editedBusinessMessage => update.editedBusinessMessage,
    UpdateKind.deletedBusinessMessages => update.deletedBusinessMessages,
    UpdateKind.guestMessage => update.guestMessage,
    UpdateKind.messageReaction => update.messageReaction,
    UpdateKind.messageReactionCount => update.messageReactionCount,
    UpdateKind.inlineQuery => update.inlineQuery,
    UpdateKind.chosenInlineResult => update.chosenInlineResult,
    UpdateKind.callbackQuery => update.callbackQuery,
    UpdateKind.widgetQuery => update.widgetQuery,
    UpdateKind.sharedWidgetQuery => update.sharedWidgetQuery,
    UpdateKind.shippingQuery => update.shippingQuery,
    UpdateKind.preCheckoutQuery => update.preCheckoutQuery,
    UpdateKind.purchasedPaidMedia => update.purchasedPaidMedia,
    UpdateKind.poll => update.poll,
    UpdateKind.pollAnswer => update.pollAnswer,
    UpdateKind.myChatMember => update.myChatMember,
    UpdateKind.chatMember => update.chatMember,
    UpdateKind.chatJoinRequest => update.chatJoinRequest,
    UpdateKind.chatBoost => update.chatBoost,
    UpdateKind.removedChatBoost => update.removedChatBoost,
    UpdateKind.managedBot => update.managedBot,
    UpdateKind.subscription => update.subscription,
    UpdateKind.stoppedMessageGeneration => update.stoppedMessageGeneration,
  };

  /// The kind of [update]: its first field that is set, or `null` for a kind newer than the model.
  static UpdateKind? of(Update update) {
    for (final kind in values) {
      if (kind.payloadOf(update) != null) {
        return kind;
      }
    }
    return null;
  }
}
