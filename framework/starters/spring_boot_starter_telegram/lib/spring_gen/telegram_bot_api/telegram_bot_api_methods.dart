// Written by tool/telegram_bot_api.dart: do not edit.

part of 'telegram_bot_api.dart';

/// One method per method of the Bot API, each executing its method class.
abstract mixin class TelegramBotApiMethods {
  /// Executes [method] and reads its result.
  Future<R> execute<R>(BotApiMethod<R> method);

  /// Use this method to receive incoming updates using long polling (wiki).
  /// Returns an Array of Update objects.
  ///
  /// Notes1. This method will not work if an outgoing webhook is set up.2. In
  /// order to avoid getting duplicate updates, recalculate offset after each
  /// server response.
  Future<List<Update>> getUpdates({
    int? offset,
    int? limit,
    int? timeout,
    List<String>? allowedUpdates,
  }) => execute(
    GetUpdates(
      offset: offset,
      limit: limit,
      timeout: timeout,
      allowedUpdates: allowedUpdates,
    ),
  );

  /// Use this method to specify a URL and receive incoming updates via an
  /// outgoing webhook. Whenever there is an update for the bot, we will send an
  /// HTTPS POST request to the specified URL, containing a JSON-serialized
  /// Update. In case of an unsuccessful request (a request with response HTTP
  /// status code different from 2XY), we will repeat the request and give up
  /// after a reasonable number of attempts. Returns True on success.
  ///
  /// If you'd like to make sure that the webhook was set by you, you can
  /// specify secret data in the parameter secret_token. If specified, the
  /// request will contain a header “X-Telegram-Bot-Api-Secret-Token” with the
  /// secret token as content.
  ///
  /// Notes1. You will not be able to receive updates using getUpdates for as
  /// long as an outgoing webhook is set up.2. To use a self-signed certificate,
  /// you need to upload your public key certificate using the certificate
  /// parameter. Please upload it as InputFile; sending a String will not
  /// work.3. Ports currently supported for webhooks: 443, 80, 88, 8443. If
  /// you're having any trouble setting up webhooks, please check out this
  /// amazing guide to webhooks.
  Future<bool> setWebhook({
    required String url,
    InputFile? certificate,
    String? ipAddress,
    int? maxConnections,
    List<String>? allowedUpdates,
    bool? dropPendingUpdates,
    String? secretToken,
  }) => execute(
    SetWebhook(
      url: url,
      certificate: certificate,
      ipAddress: ipAddress,
      maxConnections: maxConnections,
      allowedUpdates: allowedUpdates,
      dropPendingUpdates: dropPendingUpdates,
      secretToken: secretToken,
    ),
  );

  /// Use this method to remove webhook integration if you decide to switch back
  /// to getUpdates. Returns True on success.
  Future<bool> deleteWebhook({bool? dropPendingUpdates}) =>
      execute(DeleteWebhook(dropPendingUpdates: dropPendingUpdates));

  /// Use this method to get the current webhook status. Requires no parameters.
  /// On success, returns a WebhookInfo object. If the bot is using getUpdates,
  /// it will return an object with the url field empty.
  Future<WebhookInfo> getWebhookInfo() => execute(const GetWebhookInfo());

  /// A simple method for testing your bot's authentication token. Requires no
  /// parameters. Returns information about the bot in the form of a BotFullInfo
  /// object.
  Future<BotFullInfo> getMe() => execute(const GetMe());

  /// Use this method to log out from the cloud Bot API server before launching
  /// the bot locally. You must log out the bot before running it locally;
  /// otherwise, there is no guarantee that the bot will receive updates. After
  /// a successful call, you can immediately log in on a local server, but will
  /// not be able to log back in to the cloud Bot API server for 10 minutes.
  /// Returns True on success. Requires no parameters.
  Future<bool> logOut() => execute(const LogOut());

  /// Use this method to close the bot instance before moving it from one local
  /// server to another. You need to delete the webhook before calling this
  /// method to ensure that the bot isn't launched again after server restart.
  /// The method will return error 429 in the first 10 minutes after the bot is
  /// launched. Returns True on success. Requires no parameters.
  Future<bool> close() => execute(const Close());

  /// Use this method to send text messages. On success, the sent Message is
  /// returned.
  Future<Message> sendMessage({
    required String text,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? parseMode,
    List<MessageEntity>? entities,
    LinkPreviewOptions? linkPreviewOptions,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendMessage(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      text: text,
      parseMode: parseMode,
      entities: entities,
      linkPreviewOptions: linkPreviewOptions,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to forward messages of any kind. Service messages and
  /// messages with protected content can't be forwarded. On success, the sent
  /// Message is returned.
  Future<Message> forwardMessage({
    required Object chatId,
    required Object fromChatId,
    required int messageId,
    int? messageThreadId,
    int? directMessagesTopicId,
    int? videoStartTimestamp,
    bool? disableNotification,
    bool? protectContent,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
  }) => execute(
    ForwardMessage(
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      fromChatId: fromChatId,
      videoStartTimestamp: videoStartTimestamp,
      disableNotification: disableNotification,
      protectContent: protectContent,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      messageId: messageId,
    ),
  );

  /// Use this method to forward multiple messages of any kind. If some of the
  /// specified messages can't be found or forwarded, they are skipped. Service
  /// messages and messages with protected content can't be forwarded. Album
  /// grouping is kept for forwarded messages. On success, an Array of MessageId
  /// of the sent messages is returned.
  Future<List<MessageId>> forwardMessages({
    required Object chatId,
    required Object fromChatId,
    required List<int> messageIds,
    int? messageThreadId,
    int? directMessagesTopicId,
    bool? disableNotification,
    bool? protectContent,
  }) => execute(
    ForwardMessages(
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      fromChatId: fromChatId,
      messageIds: messageIds,
      disableNotification: disableNotification,
      protectContent: protectContent,
    ),
  );

  /// Use this method to copy messages of any kind. Service messages, paid media
  /// messages, giveaway messages, giveaway winners messages, invoice messages,
  /// and widget messages can't be copied. A quiz poll can be copied only if the
  /// value of the field correct_option_ids is known to the bot. The method is
  /// analogous to the method forwardMessage, but the copied message doesn't
  /// have a link to the original message. Returns the MessageId of the sent
  /// message on success.
  Future<MessageId> copyMessage({
    required Object chatId,
    required Object fromChatId,
    required int messageId,
    int? messageThreadId,
    int? directMessagesTopicId,
    int? videoStartTimestamp,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    CopyMessage(
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      fromChatId: fromChatId,
      messageId: messageId,
      videoStartTimestamp: videoStartTimestamp,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to copy messages of any kind. If some of the specified
  /// messages can't be found or copied, they are skipped. Service messages,
  /// paid media messages, giveaway messages, giveaway winners messages, invoice
  /// messages, and widget messages can't be copied. A quiz poll can be copied
  /// only if the value of the field correct_option_ids is known to the bot. The
  /// method is analogous to the method forwardMessages, but the copied messages
  /// don't have a link to the original message. Album grouping is kept for
  /// copied messages. On success, an Array of MessageId of the sent messages is
  /// returned.
  Future<List<MessageId>> copyMessages({
    required Object chatId,
    required Object fromChatId,
    required List<int> messageIds,
    int? messageThreadId,
    int? directMessagesTopicId,
    bool? disableNotification,
    bool? protectContent,
    bool? removeCaption,
  }) => execute(
    CopyMessages(
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      fromChatId: fromChatId,
      messageIds: messageIds,
      disableNotification: disableNotification,
      protectContent: protectContent,
      removeCaption: removeCaption,
    ),
  );

  /// Use this method to send photos. On success, the sent Message is returned.
  Future<Message> sendPhoto({
    required InputFile photo,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? hasSpoiler,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendPhoto(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      photo: photo,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      hasSpoiler: hasSpoiler,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send live photos. On success, the sent Message is
  /// returned.
  Future<Message> sendLivePhoto({
    required InputFile livePhoto,
    required InputFile photo,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? hasSpoiler,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendLivePhoto(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      livePhoto: livePhoto,
      photo: photo,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      hasSpoiler: hasSpoiler,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send audio files, if you want Telegram clients to
  /// display them in the music player. Your audio must be in the .MP3 or .M4A
  /// format. On success, the sent Message is returned. Bots can currently send
  /// audio files of up to 50 MB in size; this limit may be changed in the
  /// future.
  ///
  /// For sending voice messages, use the sendVoice method instead.
  Future<Message> sendAudio({
    required InputFile audio,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    int? duration,
    String? performer,
    String? title,
    InputFile? thumbnail,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendAudio(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      audio: audio,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      duration: duration,
      performer: performer,
      title: title,
      thumbnail: thumbnail,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send general files. On success, the sent Message is
  /// returned. Bots can currently send files of any type of up to 50 MB in
  /// size; this limit may be changed in the future.
  Future<Message> sendDocument({
    required InputFile document,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    InputFile? thumbnail,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? disableContentTypeDetection,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendDocument(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      document: document,
      thumbnail: thumbnail,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      disableContentTypeDetection: disableContentTypeDetection,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send video files; Telegram clients support MPEG4 videos
  /// (other formats may be sent as Document). On success, the sent Message is
  /// returned. Bots can currently send video files of up to 50 MB in size; this
  /// limit may be changed in the future.
  Future<Message> sendVideo({
    required InputFile video,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    int? duration,
    int? width,
    int? height,
    InputFile? thumbnail,
    InputFile? cover,
    int? startTimestamp,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? hasSpoiler,
    bool? supportsStreaming,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendVideo(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      video: video,
      duration: duration,
      width: width,
      height: height,
      thumbnail: thumbnail,
      cover: cover,
      startTimestamp: startTimestamp,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      hasSpoiler: hasSpoiler,
      supportsStreaming: supportsStreaming,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send animation files (GIF or H.264/MPEG-4 AVC video
  /// without sound). On success, the sent Message is returned. Bots can
  /// currently send animation files of up to 50 MB in size; this limit may be
  /// changed in the future.
  Future<Message> sendAnimation({
    required InputFile animation,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    int? duration,
    int? width,
    int? height,
    InputFile? thumbnail,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? hasSpoiler,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendAnimation(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      animation: animation,
      duration: duration,
      width: width,
      height: height,
      thumbnail: thumbnail,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      hasSpoiler: hasSpoiler,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send audio files, if you want Telegram clients to
  /// display the file as a playable voice message. For this to work, your audio
  /// must be in an .OGG file encoded with OPUS, or in .MP3 format, or in .M4A
  /// format (other formats may be sent as Audio or Document). On success, the
  /// sent Message is returned. Bots can currently send voice messages of up to
  /// 50 MB in size; this limit may be changed in the future.
  Future<Message> sendVoice({
    required InputFile voice,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    int? duration,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendVoice(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      voice: voice,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      duration: duration,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send a rounded square MPEG4 video up to 1 minute long.
  /// On success, the sent Message is returned.
  Future<Message> sendVideoNote({
    required InputFile videoNote,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    int? duration,
    int? length,
    InputFile? thumbnail,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendVideoNote(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      videoNote: videoNote,
      duration: duration,
      length: length,
      thumbnail: thumbnail,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send a message with an HTML widget. Currently, in the
  /// production environment, widgets can be sent only to private chats, and
  /// sent widgets automatically have protected content and therefore can't be
  /// forwarded. On success, the sent Message is returned.
  Future<Message> sendWidget({
    required Object chatId,
    required String html,
    int? messageThreadId,
    int? width,
    int? height,
    String? publicData,
    String? chatData,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? allowQueries,
    bool? isShared,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendWidget(
      chatId: chatId,
      messageThreadId: messageThreadId,
      html: html,
      width: width,
      height: height,
      publicData: publicData,
      chatData: chatData,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      allowQueries: allowQueries,
      isShared: isShared,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to resend a shared widget created by the bot. Currently,
  /// in the production environment, widgets can be sent only to private chats,
  /// and sent widgets automatically have protected content and therefore can't
  /// be forwarded. On success, the sent Message is returned.
  Future<Message> sendSharedWidget({
    required Object chatId,
    required String widgetId,
    int? messageThreadId,
    String? chatData,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendSharedWidget(
      chatId: chatId,
      messageThreadId: messageThreadId,
      widgetId: widgetId,
      chatData: chatData,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send paid media. On success, the sent Message is
  /// returned.
  Future<Message> sendPaidMedia({
    required Object chatId,
    required int starCount,
    required List<InputPaidMedia> media,
    String? businessConnectionId,
    int? messageThreadId,
    int? directMessagesTopicId,
    String? payload,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendPaidMedia(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      starCount: starCount,
      media: media,
      payload: payload,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send a group of photos, live photos, videos, documents
  /// or audios as an album. Documents and audio files can only be grouped in an
  /// album with messages of the same type. On success, an Array of Message
  /// objects that were sent is returned.
  Future<List<Message>> sendMediaGroup({
    required Object chatId,
    required List<InputMedia> media,
    String? businessConnectionId,
    int? messageThreadId,
    int? directMessagesTopicId,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    ReplyParameters? replyParameters,
  }) => execute(
    SendMediaGroup(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      media: media,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      replyParameters: replyParameters,
    ),
  );

  /// Use this method to send a point on the map. On success, the sent Message
  /// is returned.
  Future<Message> sendLocation({
    required double latitude,
    required double longitude,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    double? horizontalAccuracy,
    int? livePeriod,
    int? heading,
    int? proximityAlertRadius,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendLocation(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      latitude: latitude,
      longitude: longitude,
      horizontalAccuracy: horizontalAccuracy,
      livePeriod: livePeriod,
      heading: heading,
      proximityAlertRadius: proximityAlertRadius,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send information about a venue. On success, the sent
  /// Message is returned.
  Future<Message> sendVenue({
    required double latitude,
    required double longitude,
    required String title,
    required String address,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? foursquareId,
    String? foursquareType,
    String? googlePlaceId,
    String? googlePlaceType,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendVenue(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      latitude: latitude,
      longitude: longitude,
      title: title,
      address: address,
      foursquareId: foursquareId,
      foursquareType: foursquareType,
      googlePlaceId: googlePlaceId,
      googlePlaceType: googlePlaceType,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send phone contacts. On success, the sent Message is
  /// returned.
  Future<Message> sendContact({
    required String phoneNumber,
    required String firstName,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? lastName,
    String? vcard,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendContact(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      phoneNumber: phoneNumber,
      firstName: firstName,
      lastName: lastName,
      vcard: vcard,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send a native poll. On success, the sent Message is
  /// returned.
  Future<Message> sendPoll({
    required Object chatId,
    required String question,
    required List<InputPollOption> options,
    String? businessConnectionId,
    int? messageThreadId,
    String? questionParseMode,
    List<MessageEntity>? questionEntities,
    bool? isAnonymous,
    String? type,
    bool? allowsMultipleAnswers,
    bool? allowsRevoting,
    bool? shuffleOptions,
    bool? allowAddingOptions,
    bool? hideResultsUntilCloses,
    bool? membersOnly,
    List<String>? countryCodes,
    List<int>? correctOptionIds,
    String? explanation,
    String? explanationParseMode,
    List<MessageEntity>? explanationEntities,
    InputPollMedia? explanationMedia,
    int? openPeriod,
    int? closeDate,
    bool? isClosed,
    String? description,
    String? descriptionParseMode,
    List<MessageEntity>? descriptionEntities,
    InputPollMedia? media,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendPoll(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      question: question,
      questionParseMode: questionParseMode,
      questionEntities: questionEntities,
      options: options,
      isAnonymous: isAnonymous,
      type: type,
      allowsMultipleAnswers: allowsMultipleAnswers,
      allowsRevoting: allowsRevoting,
      shuffleOptions: shuffleOptions,
      allowAddingOptions: allowAddingOptions,
      hideResultsUntilCloses: hideResultsUntilCloses,
      membersOnly: membersOnly,
      countryCodes: countryCodes,
      correctOptionIds: correctOptionIds,
      explanation: explanation,
      explanationParseMode: explanationParseMode,
      explanationEntities: explanationEntities,
      explanationMedia: explanationMedia,
      openPeriod: openPeriod,
      closeDate: closeDate,
      isClosed: isClosed,
      description: description,
      descriptionParseMode: descriptionParseMode,
      descriptionEntities: descriptionEntities,
      media: media,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send a checklist on behalf of a connected business
  /// account. On success, the sent Message is returned.
  Future<Message> sendChecklist({
    required String businessConnectionId,
    required Object chatId,
    required InputChecklist checklist,
    bool? disableNotification,
    bool? protectContent,
    String? messageEffectId,
    ReplyParameters? replyParameters,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    SendChecklist(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      checklist: checklist,
      disableNotification: disableNotification,
      protectContent: protectContent,
      messageEffectId: messageEffectId,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to send an animated emoji that will display a random
  /// value. On success, the sent Message is returned.
  Future<Message> sendDice({
    required Object chatId,
    String? businessConnectionId,
    int? messageThreadId,
    int? directMessagesTopicId,
    String? emoji,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendDice(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      emoji: emoji,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to stream a partial message to a user while the message is
  /// being generated. Note that the streamed draft is ephemeral and acts as a
  /// temporary 30-second preview - once the output is finalized, you must call
  /// sendMessage with the complete message to persist it in the user's chat.
  /// Returns True on success.
  Future<bool> sendMessageDraft({
    required int chatId,
    required int draftId,
    int? messageThreadId,
    String? text,
    String? parseMode,
    List<MessageEntity>? entities,
    bool? canStop,
    bool? keepOnStop,
  }) => execute(
    SendMessageDraft(
      chatId: chatId,
      messageThreadId: messageThreadId,
      draftId: draftId,
      text: text,
      parseMode: parseMode,
      entities: entities,
      canStop: canStop,
      keepOnStop: keepOnStop,
    ),
  );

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
  /// We only recommend using this method when a response from the bot will take
  /// a noticeable amount of time to arrive.
  Future<bool> sendChatAction({
    required Object chatId,
    required String action,
    String? businessConnectionId,
    int? messageThreadId,
  }) => execute(
    SendChatAction(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      action: action,
    ),
  );

  /// Use this method to change the chosen reactions on a message. Service
  /// messages of some types can't be reacted to. Automatically forwarded
  /// messages from a channel to its discussion group have the same available
  /// reactions as messages in the channel. Bots can't use paid reactions.
  /// Returns True on success.
  Future<bool> setMessageReaction({
    required Object chatId,
    required int messageId,
    List<ReactionType>? reaction,
    bool? isBig,
  }) => execute(
    SetMessageReaction(
      chatId: chatId,
      messageId: messageId,
      reaction: reaction,
      isBig: isBig,
    ),
  );

  /// Use this method to get a list of profile pictures for a user. Returns a
  /// UserProfilePhotos object.
  Future<UserProfilePhotos> getUserProfilePhotos({
    required int userId,
    int? offset,
    int? limit,
  }) => execute(
    GetUserProfilePhotos(userId: userId, offset: offset, limit: limit),
  );

  /// Use this method to get a list of profile audios for a user. Returns a
  /// UserProfileAudios object.
  Future<UserProfileAudios> getUserProfileAudios({
    required int userId,
    int? offset,
    int? limit,
  }) => execute(
    GetUserProfileAudios(userId: userId, offset: offset, limit: limit),
  );

  /// Changes the emoji status for a given user that previously allowed the bot
  /// to manage their emoji status via the Mini App method
  /// requestEmojiStatusAccess. Returns True on success.
  Future<bool> setUserEmojiStatus({
    required int userId,
    String? emojiStatusCustomEmojiId,
    int? emojiStatusExpirationDate,
  }) => execute(
    SetUserEmojiStatus(
      userId: userId,
      emojiStatusCustomEmojiId: emojiStatusCustomEmojiId,
      emojiStatusExpirationDate: emojiStatusExpirationDate,
    ),
  );

  /// Use this method to get basic information about a file and prepare it for
  /// downloading. For the moment, bots can download files of up to 20MB in
  /// size. On success, a File object is returned. The file can then be
  /// downloaded via the link
  /// https://api.telegram.org/file/bot&lt;token&gt;/&lt;file_path&gt;, where
  /// &lt;file_path&gt; is taken from the response. It is guaranteed that the
  /// link will be valid for at least 1 hour. When the link expires, a new one
  /// can be requested by calling getFile again.
  ///
  /// Note: This function may not preserve the original file name and MIME type.
  /// You should save the file's MIME type and name (if available) when the File
  /// object is received.
  Future<File> getFile({required String fileId}) =>
      execute(GetFile(fileId: fileId));

  /// Use this method to ban a user in a group, a supergroup or a channel. In
  /// the case of supergroups and channels, the user will not be able to return
  /// to the chat on their own using invite links, etc., unless unbanned first.
  /// The bot must be an administrator in the chat for this to work and must
  /// have the appropriate administrator rights. Returns True on success.
  Future<bool> banChatMember({
    required Object chatId,
    required int userId,
    int? untilDate,
    bool? revokeMessages,
  }) => execute(
    BanChatMember(
      chatId: chatId,
      userId: userId,
      untilDate: untilDate,
      revokeMessages: revokeMessages,
    ),
  );

  /// Use this method to unban a previously banned user in a supergroup or
  /// channel. The user will not return to the group or channel automatically,
  /// but will be able to join via link, etc. The bot must be an administrator
  /// for this to work. By default, this method guarantees that after the call
  /// the user is not a member of the chat, but will be able to join it. So if
  /// the user is a member of the chat they will also be removed from the chat.
  /// If you don't want this, use the parameter only_if_banned. Returns True on
  /// success.
  Future<bool> unbanChatMember({
    required Object chatId,
    required int userId,
    bool? onlyIfBanned,
  }) => execute(
    UnbanChatMember(chatId: chatId, userId: userId, onlyIfBanned: onlyIfBanned),
  );

  /// Use this method to restrict a user in a supergroup. The bot must be an
  /// administrator in the supergroup for this to work and must have the
  /// appropriate administrator rights. Pass True for all permissions to lift
  /// restrictions from a user. Returns True on success.
  Future<bool> restrictChatMember({
    required Object chatId,
    required int userId,
    required ChatPermissions permissions,
    bool? useIndependentChatPermissions,
    int? untilDate,
  }) => execute(
    RestrictChatMember(
      chatId: chatId,
      userId: userId,
      permissions: permissions,
      useIndependentChatPermissions: useIndependentChatPermissions,
      untilDate: untilDate,
    ),
  );

  /// Use this method to promote or demote a user in a supergroup or a channel.
  /// The bot must be an administrator in the chat for this to work and must
  /// have the appropriate administrator rights. Pass False for all boolean
  /// parameters to demote a user. Returns True on success.
  Future<bool> promoteChatMember({
    required Object chatId,
    required int userId,
    bool? isAnonymous,
    bool? canManageChat,
    bool? canDeleteMessages,
    bool? canManageVideoChats,
    bool? canRestrictMembers,
    bool? canPromoteMembers,
    bool? canChangeInfo,
    bool? canInviteUsers,
    bool? canPostStories,
    bool? canEditStories,
    bool? canDeleteStories,
    bool? canPostMessages,
    bool? canEditMessages,
    bool? canPinMessages,
    bool? canManageTopics,
    bool? canManageDirectMessages,
    bool? canManageTags,
    bool? canSendWelcomeMessages,
  }) => execute(
    PromoteChatMember(
      chatId: chatId,
      userId: userId,
      isAnonymous: isAnonymous,
      canManageChat: canManageChat,
      canDeleteMessages: canDeleteMessages,
      canManageVideoChats: canManageVideoChats,
      canRestrictMembers: canRestrictMembers,
      canPromoteMembers: canPromoteMembers,
      canChangeInfo: canChangeInfo,
      canInviteUsers: canInviteUsers,
      canPostStories: canPostStories,
      canEditStories: canEditStories,
      canDeleteStories: canDeleteStories,
      canPostMessages: canPostMessages,
      canEditMessages: canEditMessages,
      canPinMessages: canPinMessages,
      canManageTopics: canManageTopics,
      canManageDirectMessages: canManageDirectMessages,
      canManageTags: canManageTags,
      canSendWelcomeMessages: canSendWelcomeMessages,
    ),
  );

  /// Use this method to set a custom title for an administrator in a supergroup
  /// promoted by the bot. Returns True on success.
  Future<bool> setChatAdministratorCustomTitle({
    required Object chatId,
    required int userId,
    required String customTitle,
  }) => execute(
    SetChatAdministratorCustomTitle(
      chatId: chatId,
      userId: userId,
      customTitle: customTitle,
    ),
  );

  /// Use this method to set a tag for a regular member in a group or a
  /// supergroup. The bot must be an administrator in the chat for this to work
  /// and must have the can_manage_tags administrator right. Returns True on
  /// success.
  Future<bool> setChatMemberTag({
    required Object chatId,
    required int userId,
    String? tag,
  }) => execute(SetChatMemberTag(chatId: chatId, userId: userId, tag: tag));

  /// Use this method to ban a channel chat in a supergroup or a channel. Until
  /// the chat is unbanned, the owner of the banned chat won't be able to send
  /// messages on behalf of any of their channels. The bot must be an
  /// administrator in the supergroup or channel for this to work and must have
  /// the appropriate administrator rights. Returns True on success.
  Future<bool> banChatSenderChat({
    required Object chatId,
    required int senderChatId,
  }) => execute(BanChatSenderChat(chatId: chatId, senderChatId: senderChatId));

  /// Use this method to unban a previously banned channel chat in a supergroup
  /// or channel. The bot must be an administrator for this to work and must
  /// have the appropriate administrator rights. Returns True on success.
  Future<bool> unbanChatSenderChat({
    required Object chatId,
    required int senderChatId,
  }) =>
      execute(UnbanChatSenderChat(chatId: chatId, senderChatId: senderChatId));

  /// Use this method to set default chat permissions for all members. The bot
  /// must be an administrator in the group or a supergroup for this to work and
  /// must have the can_restrict_members administrator right. Returns True on
  /// success.
  Future<bool> setChatPermissions({
    required Object chatId,
    required ChatPermissions permissions,
    bool? useIndependentChatPermissions,
  }) => execute(
    SetChatPermissions(
      chatId: chatId,
      permissions: permissions,
      useIndependentChatPermissions: useIndependentChatPermissions,
    ),
  );

  /// Use this method to generate a new primary invite link for a chat; any
  /// previously generated primary link is revoked. The bot must be an
  /// administrator in the chat for this to work and must have the appropriate
  /// administrator rights. Returns the new invite link as String on success.
  ///
  /// Note: Each administrator in a chat generates their own invite links. Bots
  /// can't use invite links generated by other administrators. If you want your
  /// bot to work with invite links, it will need to generate its own link using
  /// exportChatInviteLink or by calling the getChat method. If your bot needs
  /// to generate a new primary invite link replacing its previous one, use
  /// exportChatInviteLink again.
  Future<String> exportChatInviteLink({required Object chatId}) =>
      execute(ExportChatInviteLink(chatId: chatId));

  /// Use this method to create an additional invite link for a chat. The bot
  /// must be an administrator in the chat for this to work and must have the
  /// appropriate administrator rights. The link can be revoked using the method
  /// revokeChatInviteLink. Returns the new invite link as a ChatInviteLink
  /// object.
  Future<ChatInviteLink> createChatInviteLink({
    required Object chatId,
    String? name,
    int? expireDate,
    int? memberLimit,
    bool? createsJoinRequest,
  }) => execute(
    CreateChatInviteLink(
      chatId: chatId,
      name: name,
      expireDate: expireDate,
      memberLimit: memberLimit,
      createsJoinRequest: createsJoinRequest,
    ),
  );

  /// Use this method to edit a non-primary invite link created by the bot. The
  /// bot must be an administrator in the chat for this to work and must have
  /// the appropriate administrator rights. Returns the edited invite link as a
  /// ChatInviteLink object.
  Future<ChatInviteLink> editChatInviteLink({
    required Object chatId,
    required String inviteLink,
    String? name,
    int? expireDate,
    int? memberLimit,
    bool? createsJoinRequest,
  }) => execute(
    EditChatInviteLink(
      chatId: chatId,
      inviteLink: inviteLink,
      name: name,
      expireDate: expireDate,
      memberLimit: memberLimit,
      createsJoinRequest: createsJoinRequest,
    ),
  );

  /// Use this method to create a subscription invite link for a channel chat.
  /// The bot must have the can_invite_users administrator right. The link can
  /// be edited using the method editChatSubscriptionInviteLink or revoked using
  /// the method revokeChatInviteLink. Returns the new invite link as a
  /// ChatInviteLink object.
  Future<ChatInviteLink> createChatSubscriptionInviteLink({
    required Object chatId,
    required int subscriptionPeriod,
    required int subscriptionPrice,
    String? name,
  }) => execute(
    CreateChatSubscriptionInviteLink(
      chatId: chatId,
      name: name,
      subscriptionPeriod: subscriptionPeriod,
      subscriptionPrice: subscriptionPrice,
    ),
  );

  /// Use this method to edit a subscription invite link created by the bot. The
  /// bot must have the can_invite_users administrator right. Returns the edited
  /// invite link as a ChatInviteLink object.
  Future<ChatInviteLink> editChatSubscriptionInviteLink({
    required Object chatId,
    required String inviteLink,
    String? name,
  }) => execute(
    EditChatSubscriptionInviteLink(
      chatId: chatId,
      inviteLink: inviteLink,
      name: name,
    ),
  );

  /// Use this method to revoke an invite link created by the bot. If the
  /// primary link is revoked, a new link is automatically generated. The bot
  /// must be an administrator in the chat for this to work and must have the
  /// appropriate administrator rights. Returns the revoked invite link as a
  /// ChatInviteLink object.
  Future<ChatInviteLink> revokeChatInviteLink({
    required Object chatId,
    required String inviteLink,
  }) => execute(RevokeChatInviteLink(chatId: chatId, inviteLink: inviteLink));

  /// Use this method to approve a chat join request. The bot must be an
  /// administrator in the chat for this to work and must have the
  /// can_invite_users administrator right. Returns True on success.
  Future<bool> approveChatJoinRequest({
    required Object chatId,
    required int userId,
  }) => execute(ApproveChatJoinRequest(chatId: chatId, userId: userId));

  /// Use this method to decline a chat join request. The bot must be an
  /// administrator in the chat for this to work and must have the
  /// can_invite_users administrator right. Returns True on success.
  Future<bool> declineChatJoinRequest({
    required Object chatId,
    required int userId,
  }) => execute(DeclineChatJoinRequest(chatId: chatId, userId: userId));

  /// Use this method to process a received chat join request query. Returns
  /// True on success.
  Future<bool> answerChatJoinRequestQuery({
    required String chatJoinRequestQueryId,
    required String result,
  }) => execute(
    AnswerChatJoinRequestQuery(
      chatJoinRequestQueryId: chatJoinRequestQueryId,
      result: result,
    ),
  );

  /// Use this method to process a received chat join request query by showing a
  /// Mini App to the user before deciding the outcome. Call
  /// answerChatJoinRequestQuery to resolve the join request query based on the
  /// user interaction with the Mini App. Returns True on success.
  Future<bool> sendChatJoinRequestWebApp({
    required String chatJoinRequestQueryId,
    required String webAppUrl,
  }) => execute(
    SendChatJoinRequestWebApp(
      chatJoinRequestQueryId: chatJoinRequestQueryId,
      webAppUrl: webAppUrl,
    ),
  );

  /// Use this method to set a new profile photo for the chat. Photos can't be
  /// changed for private chats. The bot must be an administrator in the chat
  /// for this to work and must have the appropriate administrator rights.
  /// Returns True on success.
  Future<bool> setChatPhoto({
    required Object chatId,
    required InputFile photo,
  }) => execute(SetChatPhoto(chatId: chatId, photo: photo));

  /// Use this method to delete a chat photo. Photos can't be changed for
  /// private chats. The bot must be an administrator in the chat for this to
  /// work and must have the appropriate administrator rights. Returns True on
  /// success.
  Future<bool> deleteChatPhoto({required Object chatId}) =>
      execute(DeleteChatPhoto(chatId: chatId));

  /// Use this method to change the title of a chat. Titles can't be changed for
  /// private chats. The bot must be an administrator in the chat for this to
  /// work and must have the appropriate administrator rights. Returns True on
  /// success.
  Future<bool> setChatTitle({required Object chatId, required String title}) =>
      execute(SetChatTitle(chatId: chatId, title: title));

  /// Use this method to change the description of a group, a supergroup or a
  /// channel. The bot must be an administrator in the chat for this to work and
  /// must have the appropriate administrator rights. Returns True on success.
  Future<bool> setChatDescription({
    required Object chatId,
    String? description,
  }) => execute(SetChatDescription(chatId: chatId, description: description));

  /// Use this method to add a message to the list of pinned messages in a chat.
  /// In private chats and channel direct messages chats, all non-service
  /// messages can be pinned. Conversely, the bot must be an administrator with
  /// the 'can_pin_messages' right or the 'can_edit_messages' right to pin
  /// messages in groups and channels respectively. Returns True on success.
  Future<bool> pinChatMessage({
    required Object chatId,
    required int messageId,
    String? businessConnectionId,
    bool? disableNotification,
  }) => execute(
    PinChatMessage(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      disableNotification: disableNotification,
    ),
  );

  /// Use this method to remove a message from the list of pinned messages in a
  /// chat. In private chats and channel direct messages chats, all messages can
  /// be unpinned. Conversely, the bot must be an administrator with the
  /// 'can_pin_messages' right or the 'can_edit_messages' right to unpin
  /// messages in groups and channels respectively. Returns True on success.
  Future<bool> unpinChatMessage({
    required Object chatId,
    String? businessConnectionId,
    int? messageId,
  }) => execute(
    UnpinChatMessage(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
    ),
  );

  /// Use this method to clear the list of pinned messages in a chat. In private
  /// chats and channel direct messages chats, no additional rights are required
  /// to unpin all pinned messages. Conversely, the bot must be an administrator
  /// with the 'can_pin_messages' right or the 'can_edit_messages' right to
  /// unpin all pinned messages in groups and channels respectively. Returns
  /// True on success.
  Future<bool> unpinAllChatMessages({required Object chatId}) =>
      execute(UnpinAllChatMessages(chatId: chatId));

  /// Use this method for your bot to leave a group, supergroup or channel.
  /// Returns True on success.
  Future<bool> leaveChat({required Object chatId}) =>
      execute(LeaveChat(chatId: chatId));

  /// Use this method to get up-to-date information about the chat. Returns a
  /// ChatFullInfo object on success.
  Future<ChatFullInfo> getChat({required Object chatId}) =>
      execute(GetChat(chatId: chatId));

  /// Use this method to get a list of administrators in a chat. Returns an
  /// Array of ChatMember objects.
  Future<List<ChatMember>> getChatAdministrators({
    required Object chatId,
    bool? returnBots,
  }) => execute(GetChatAdministrators(chatId: chatId, returnBots: returnBots));

  /// Use this method to get the number of members in a chat. Returns Integer on
  /// success.
  Future<int> getChatMemberCount({required Object chatId}) =>
      execute(GetChatMemberCount(chatId: chatId));

  /// Use this method to get information about a member of a chat. The method is
  /// only guaranteed to work for other users if the bot is an administrator in
  /// the chat. Returns a ChatMember object on success.
  Future<ChatMember> getChatMember({
    required Object chatId,
    required int userId,
  }) => execute(GetChatMember(chatId: chatId, userId: userId));

  /// Use this method to get the list of backdrops, which can be used as the
  /// background of a theme of the screen for sharing a link to a user or a
  /// chat. Requires no parameters. Returns a ChatShareThemeBackdrops object.
  Future<ChatShareThemeBackdrops> getChatShareThemeBackdrops() =>
      execute(const GetChatShareThemeBackdrops());

  /// Use this method to get the last messages from the personal chat (i.e., the
  /// chat currently added to their profile) of a given user. On success, an
  /// Array of Message objects is returned.
  Future<List<Message>> getUserPersonalChatMessages({
    required int userId,
    required int limit,
  }) => execute(GetUserPersonalChatMessages(userId: userId, limit: limit));

  /// Use this method to set a new group sticker set for a supergroup. The bot
  /// must be an administrator in the chat for this to work and must have the
  /// appropriate administrator rights. Use the field can_set_sticker_set
  /// optionally returned in getChat requests to check if the bot can use this
  /// method. Returns True on success.
  Future<bool> setChatStickerSet({
    required Object chatId,
    required String stickerSetName,
  }) => execute(
    SetChatStickerSet(chatId: chatId, stickerSetName: stickerSetName),
  );

  /// Use this method to delete a group sticker set from a supergroup. The bot
  /// must be an administrator in the chat for this to work and must have the
  /// appropriate administrator rights. Use the field can_set_sticker_set
  /// optionally returned in getChat requests to check if the bot can use this
  /// method. Returns True on success.
  Future<bool> deleteChatStickerSet({required Object chatId}) =>
      execute(DeleteChatStickerSet(chatId: chatId));

  /// Use this method to get custom emoji stickers, which can be used as a forum
  /// topic icon by any user. Requires no parameters. Returns an Array of
  /// Sticker objects.
  Future<List<Sticker>> getForumTopicIconStickers() =>
      execute(const GetForumTopicIconStickers());

  /// Use this method to create a topic in a forum supergroup chat or a private
  /// chat with a user. In the case of a supergroup chat the bot must be an
  /// administrator in the chat for this to work and must have the
  /// can_manage_topics administrator right. In the case of a private chat, a
  /// link to the topic can be created in the format
  /// https://t.me/&lt;bot_username&gt;/&lt;message_thread_id&gt;; the link
  /// opens the topic only for the user. Returns information about the created
  /// topic as a ForumTopic object.
  Future<ForumTopic> createForumTopic({
    required Object chatId,
    required String name,
    int? iconColor,
    String? iconCustomEmojiId,
  }) => execute(
    CreateForumTopic(
      chatId: chatId,
      name: name,
      iconColor: iconColor,
      iconCustomEmojiId: iconCustomEmojiId,
    ),
  );

  /// Use this method to edit the name and icon of a topic in a forum supergroup
  /// chat or a private chat with a user. In the case of a supergroup chat the
  /// bot must be an administrator in the chat for this to work and must have
  /// the can_manage_topics administrator right, unless it is the creator of the
  /// topic. Returns True on success.
  Future<bool> editForumTopic({
    required Object chatId,
    required int messageThreadId,
    String? name,
    String? iconCustomEmojiId,
  }) => execute(
    EditForumTopic(
      chatId: chatId,
      messageThreadId: messageThreadId,
      name: name,
      iconCustomEmojiId: iconCustomEmojiId,
    ),
  );

  /// Use this method to close an open topic in a forum supergroup chat. The bot
  /// must be an administrator in the chat for this to work and must have the
  /// can_manage_topics administrator right, unless it is the creator of the
  /// topic. Returns True on success.
  Future<bool> closeForumTopic({
    required Object chatId,
    required int messageThreadId,
  }) => execute(
    CloseForumTopic(chatId: chatId, messageThreadId: messageThreadId),
  );

  /// Use this method to reopen a closed topic in a forum supergroup chat. The
  /// bot must be an administrator in the chat for this to work and must have
  /// the can_manage_topics administrator right, unless it is the creator of the
  /// topic. Returns True on success.
  Future<bool> reopenForumTopic({
    required Object chatId,
    required int messageThreadId,
  }) => execute(
    ReopenForumTopic(chatId: chatId, messageThreadId: messageThreadId),
  );

  /// Use this method to delete a forum topic along with all its messages in a
  /// forum supergroup chat or a private chat with a user. In the case of a
  /// supergroup chat the bot must be an administrator in the chat for this to
  /// work and must have the can_delete_messages administrator right. Returns
  /// True on success.
  Future<bool> deleteForumTopic({
    required Object chatId,
    required int messageThreadId,
  }) => execute(
    DeleteForumTopic(chatId: chatId, messageThreadId: messageThreadId),
  );

  /// Use this method to clear the list of pinned messages in a forum topic in a
  /// forum supergroup chat or a private chat with a user. In the case of a
  /// supergroup chat the bot must be an administrator in the chat for this to
  /// work and must have the can_pin_messages administrator right in the
  /// supergroup. Returns True on success.
  Future<bool> unpinAllForumTopicMessages({
    required Object chatId,
    required int messageThreadId,
  }) => execute(
    UnpinAllForumTopicMessages(
      chatId: chatId,
      messageThreadId: messageThreadId,
    ),
  );

  /// Use this method to edit the name of the 'General' topic in a forum
  /// supergroup chat. The bot must be an administrator in the chat for this to
  /// work and must have the can_manage_topics administrator right. Returns True
  /// on success.
  Future<bool> editGeneralForumTopic({
    required Object chatId,
    required String name,
  }) => execute(EditGeneralForumTopic(chatId: chatId, name: name));

  /// Use this method to close an open 'General' topic in a forum supergroup
  /// chat. The bot must be an administrator in the chat for this to work and
  /// must have the can_manage_topics administrator right. Returns True on
  /// success.
  Future<bool> closeGeneralForumTopic({required Object chatId}) =>
      execute(CloseGeneralForumTopic(chatId: chatId));

  /// Use this method to reopen a closed 'General' topic in a forum supergroup
  /// chat. The bot must be an administrator in the chat for this to work and
  /// must have the can_manage_topics administrator right. The topic will be
  /// automatically unhidden if it was hidden. Returns True on success.
  Future<bool> reopenGeneralForumTopic({required Object chatId}) =>
      execute(ReopenGeneralForumTopic(chatId: chatId));

  /// Use this method to hide the 'General' topic in a forum supergroup chat.
  /// The bot must be an administrator in the chat for this to work and must
  /// have the can_manage_topics administrator right. The topic will be
  /// automatically closed if it was open. Returns True on success.
  Future<bool> hideGeneralForumTopic({required Object chatId}) =>
      execute(HideGeneralForumTopic(chatId: chatId));

  /// Use this method to unhide the 'General' topic in a forum supergroup chat.
  /// The bot must be an administrator in the chat for this to work and must
  /// have the can_manage_topics administrator right. Returns True on success.
  Future<bool> unhideGeneralForumTopic({required Object chatId}) =>
      execute(UnhideGeneralForumTopic(chatId: chatId));

  /// Use this method to clear the list of pinned messages in a General forum
  /// topic. The bot must be an administrator in the chat for this to work and
  /// must have the can_pin_messages administrator right in the supergroup.
  /// Returns True on success.
  Future<bool> unpinAllGeneralForumTopicMessages({required Object chatId}) =>
      execute(UnpinAllGeneralForumTopicMessages(chatId: chatId));

  /// Use this method to send answers to callback queries sent from inline
  /// keyboards or rich messages. The answer will be displayed to the user as a
  /// notification at the top of the chat screen or as an alert. On success,
  /// True is returned.
  ///
  /// Alternatively, the user can be redirected to the specified Game URL. For
  /// this option to work, you must first create a game for your bot via
  /// @BotFather and accept the terms. Otherwise, you may use links like
  /// t.me/your_bot?start=XXXX that open your bot with a parameter.
  Future<bool> answerCallbackQuery({
    required String callbackQueryId,
    String? text,
    bool? showAlert,
    String? url,
    int? cacheTime,
  }) => execute(
    AnswerCallbackQuery(
      callbackQueryId: callbackQueryId,
      text: text,
      showAlert: showAlert,
      url: url,
      cacheTime: cacheTime,
    ),
  );

  /// Use this method to send an answer to a query from a widget. The query must
  /// be answered within 15 seconds. The answer is received only by the widget
  /// that sent the query and doesn't change data of the widget; use
  /// editMessageWidgetData or editSharedWidgetData to change it. On success,
  /// True is returned.
  Future<bool> answerWidgetQuery({
    required String widgetQueryId,
    String? data,
  }) => execute(AnswerWidgetQuery(widgetQueryId: widgetQueryId, data: data));

  /// Use this method to reply to a received guest message. On success, a
  /// SentGuestMessage object is returned.
  Future<SentGuestMessage> answerGuestQuery({
    required String guestQueryId,
    required InlineQueryResult result,
  }) => execute(AnswerGuestQuery(guestQueryId: guestQueryId, result: result));

  /// Use this method to get the list of boosts added to a chat by a user.
  /// Requires administrator rights in the chat. Returns a UserChatBoosts
  /// object.
  Future<UserChatBoosts> getUserChatBoosts({
    required Object chatId,
    required int userId,
  }) => execute(GetUserChatBoosts(chatId: chatId, userId: userId));

  /// Use this method to get information about the connection of the bot with a
  /// business account. Returns a BusinessConnection object on success.
  Future<BusinessConnection> getBusinessConnection({
    required String businessConnectionId,
  }) => execute(
    GetBusinessConnection(businessConnectionId: businessConnectionId),
  );

  /// Use this method to get the token of a managed bot. Returns the token as
  /// String on success.
  Future<String> getManagedBotToken({required int userId}) =>
      execute(GetManagedBotToken(userId: userId));

  /// Use this method to revoke the current token of a managed bot and generate
  /// a new one. Returns the new token as String on success.
  Future<String> replaceManagedBotToken({required int userId}) =>
      execute(ReplaceManagedBotToken(userId: userId));

  /// Use this method to get the access settings of a managed bot. Returns a
  /// BotAccessSettings object on success.
  Future<BotAccessSettings> getManagedBotAccessSettings({
    required int userId,
  }) => execute(GetManagedBotAccessSettings(userId: userId));

  /// Use this method to change the access settings of a managed bot. Returns
  /// True on success.
  Future<bool> setManagedBotAccessSettings({
    required int userId,
    required bool isAccessRestricted,
    List<int>? addedUserIds,
  }) => execute(
    SetManagedBotAccessSettings(
      userId: userId,
      isAccessRestricted: isAccessRestricted,
      addedUserIds: addedUserIds,
    ),
  );

  /// Use this method to change the settings of the bot. Settings that aren't
  /// specified remain unchanged. Returns True on success.
  Future<bool> setMySettings({
    bool? supportsInlineQueries,
    String? inlineQueryPlaceholder,
    bool? needsInlineQueryLocation,
    int? inlineFeedbackShareDenominator,
    bool? canJoinGroups,
    bool? canReadAllGroupMessages,
    bool? canConnectToBusiness,
    bool? canManageBots,
    bool? supportsGuestQueries,
    bool? supportsJoinRequestQueries,
    bool? hasTopicsEnabled,
    bool? allowsUsersToCreateTopics,
    bool? hasTopicSidebar,
    bool? canCommunicateWithBots,
    String? callbackQueryMode,
  }) => execute(
    SetMySettings(
      supportsInlineQueries: supportsInlineQueries,
      inlineQueryPlaceholder: inlineQueryPlaceholder,
      needsInlineQueryLocation: needsInlineQueryLocation,
      inlineFeedbackShareDenominator: inlineFeedbackShareDenominator,
      canJoinGroups: canJoinGroups,
      canReadAllGroupMessages: canReadAllGroupMessages,
      canConnectToBusiness: canConnectToBusiness,
      canManageBots: canManageBots,
      supportsGuestQueries: supportsGuestQueries,
      supportsJoinRequestQueries: supportsJoinRequestQueries,
      hasTopicsEnabled: hasTopicsEnabled,
      allowsUsersToCreateTopics: allowsUsersToCreateTopics,
      hasTopicSidebar: hasTopicSidebar,
      canCommunicateWithBots: canCommunicateWithBots,
      callbackQueryMode: callbackQueryMode,
    ),
  );

  /// Use this method to change the list of the bot's commands. See this manual
  /// for more details about bot commands. Returns True on success.
  Future<bool> setMyCommands({
    required List<BotCommand> commands,
    BotCommandScope? scope,
    String? languageCode,
  }) => execute(
    SetMyCommands(commands: commands, scope: scope, languageCode: languageCode),
  );

  /// Use this method to delete the list of the bot's commands for the given
  /// scope and user language. After deletion, higher level commands will be
  /// shown to affected users. Returns True on success.
  Future<bool> deleteMyCommands({
    BotCommandScope? scope,
    String? languageCode,
  }) => execute(DeleteMyCommands(scope: scope, languageCode: languageCode));

  /// Use this method to get the current list of the bot's commands for the
  /// given scope and user language. Returns an Array of BotCommand objects. If
  /// commands aren't set, an empty list is returned.
  Future<List<BotCommand>> getMyCommands({
    BotCommandScope? scope,
    String? languageCode,
  }) => execute(GetMyCommands(scope: scope, languageCode: languageCode));

  /// Use this method to change the bot's name. Returns True on success.
  Future<bool> setMyName({String? name, String? languageCode}) =>
      execute(SetMyName(name: name, languageCode: languageCode));

  /// Use this method to get the current bot name for the given user language.
  /// Returns BotName on success.
  Future<BotName> getMyName({String? languageCode}) =>
      execute(GetMyName(languageCode: languageCode));

  /// Use this method to change the bot's description, which is shown in the
  /// chat with the bot if the chat is empty. Returns True on success.
  Future<bool> setMyDescription({String? description, String? languageCode}) =>
      execute(
        SetMyDescription(description: description, languageCode: languageCode),
      );

  /// Use this method to get the current bot description for the given user
  /// language. Returns BotDescription on success.
  Future<BotDescription> getMyDescription({String? languageCode}) =>
      execute(GetMyDescription(languageCode: languageCode));

  /// Use this method to change the bot's short description, which is shown on
  /// the bot's profile page and is sent together with the link when users share
  /// the bot. Returns True on success.
  Future<bool> setMyShortDescription({
    String? shortDescription,
    String? languageCode,
  }) => execute(
    SetMyShortDescription(
      shortDescription: shortDescription,
      languageCode: languageCode,
    ),
  );

  /// Use this method to get the current bot short description for the given
  /// user language. Returns BotShortDescription on success.
  Future<BotShortDescription> getMyShortDescription({String? languageCode}) =>
      execute(GetMyShortDescription(languageCode: languageCode));

  /// Changes the profile photo of the bot. Returns True on success.
  Future<bool> setMyProfilePhoto({required InputProfilePhoto photo}) =>
      execute(SetMyProfilePhoto(photo: photo));

  /// Removes the profile photo of the bot. Requires no parameters. Returns True
  /// on success.
  Future<bool> removeMyProfilePhoto() => execute(const RemoveMyProfilePhoto());

  /// Use this method to change the bot's menu button in a private chat, or the
  /// default menu button. Returns True on success.
  Future<bool> setChatMenuButton({int? chatId, MenuButton? menuButton}) =>
      execute(SetChatMenuButton(chatId: chatId, menuButton: menuButton));

  /// Use this method to get the current value of the bot's menu button in a
  /// private chat, or the default menu button. Returns MenuButton on success.
  Future<MenuButton> getChatMenuButton({int? chatId}) =>
      execute(GetChatMenuButton(chatId: chatId));

  /// Use this method to change the default administrator rights requested by
  /// the bot when it's added as an administrator to groups or channels. These
  /// rights will be suggested to users, but they are free to modify the list
  /// before adding the bot. Returns True on success.
  Future<bool> setMyDefaultAdministratorRights({
    ChatAdministratorRights? rights,
    bool? forChannels,
  }) => execute(
    SetMyDefaultAdministratorRights(rights: rights, forChannels: forChannels),
  );

  /// Use this method to get the current default administrator rights of the
  /// bot. Returns ChatAdministratorRights on success.
  Future<ChatAdministratorRights> getMyDefaultAdministratorRights({
    bool? forChannels,
  }) => execute(GetMyDefaultAdministratorRights(forChannels: forChannels));

  /// Returns the list of gifts that can be sent by the bot to users and channel
  /// chats. Requires no parameters. Returns a Gifts object.
  Future<Gifts> getAvailableGifts() => execute(const GetAvailableGifts());

  /// Sends a gift to the given user or channel chat. The gift can't be
  /// converted to Telegram Stars by the receiver. Returns True on success.
  Future<bool> sendGift({
    required String giftId,
    int? userId,
    Object? chatId,
    bool? payForUpgrade,
    String? text,
    String? textParseMode,
    List<MessageEntity>? textEntities,
  }) => execute(
    SendGift(
      userId: userId,
      chatId: chatId,
      giftId: giftId,
      payForUpgrade: payForUpgrade,
      text: text,
      textParseMode: textParseMode,
      textEntities: textEntities,
    ),
  );

  /// Gifts a Telegram Premium subscription to the given user. Returns True on
  /// success.
  Future<bool> giftPremiumSubscription({
    required int userId,
    required int monthCount,
    required int starCount,
    String? text,
    String? textParseMode,
    List<MessageEntity>? textEntities,
  }) => execute(
    GiftPremiumSubscription(
      userId: userId,
      monthCount: monthCount,
      starCount: starCount,
      text: text,
      textParseMode: textParseMode,
      textEntities: textEntities,
    ),
  );

  /// Verifies a user on behalf of the organization which is represented by the
  /// bot. Returns True on success.
  Future<bool> verifyUser({
    required int userId,
    String? customDescription,
    String? customDescriptionParseMode,
    List<MessageEntity>? customDescriptionEntities,
  }) => execute(
    VerifyUser(
      userId: userId,
      customDescription: customDescription,
      customDescriptionParseMode: customDescriptionParseMode,
      customDescriptionEntities: customDescriptionEntities,
    ),
  );

  /// Verifies a chat on behalf of the organization which is represented by the
  /// bot. Returns True on success.
  Future<bool> verifyChat({
    required Object chatId,
    String? customDescription,
    String? customDescriptionParseMode,
    List<MessageEntity>? customDescriptionEntities,
  }) => execute(
    VerifyChat(
      chatId: chatId,
      customDescription: customDescription,
      customDescriptionParseMode: customDescriptionParseMode,
      customDescriptionEntities: customDescriptionEntities,
    ),
  );

  /// Removes verification from a user who is currently verified on behalf of
  /// the organization represented by the bot. Returns True on success.
  Future<bool> removeUserVerification({required int userId}) =>
      execute(RemoveUserVerification(userId: userId));

  /// Removes verification from a chat that is currently verified on behalf of
  /// the organization represented by the bot. Returns True on success.
  Future<bool> removeChatVerification({required Object chatId}) =>
      execute(RemoveChatVerification(chatId: chatId));

  /// Marks an incoming message as read on behalf of a business account.
  /// Requires the can_read_messages business bot right. Returns True on
  /// success.
  Future<bool> readBusinessMessage({
    required String businessConnectionId,
    required int chatId,
    required int messageId,
  }) => execute(
    ReadBusinessMessage(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
    ),
  );

  /// Deletes messages on behalf of a business account. Requires the
  /// can_delete_sent_messages business bot right to delete messages sent by the
  /// bot itself, or the can_delete_all_messages business bot right to delete
  /// any message. Returns True on success.
  Future<bool> deleteBusinessMessages({
    required String businessConnectionId,
    required List<int> messageIds,
  }) => execute(
    DeleteBusinessMessages(
      businessConnectionId: businessConnectionId,
      messageIds: messageIds,
    ),
  );

  /// Changes the first and last name of a managed business account. Requires
  /// the can_edit_name business bot right. Returns True on success.
  Future<bool> setBusinessAccountName({
    required String businessConnectionId,
    required String firstName,
    String? lastName,
  }) => execute(
    SetBusinessAccountName(
      businessConnectionId: businessConnectionId,
      firstName: firstName,
      lastName: lastName,
    ),
  );

  /// Changes the username of a managed business account. Requires the
  /// can_edit_username business bot right. Returns True on success.
  Future<bool> setBusinessAccountUsername({
    required String businessConnectionId,
    String? username,
  }) => execute(
    SetBusinessAccountUsername(
      businessConnectionId: businessConnectionId,
      username: username,
    ),
  );

  /// Changes the bio of a managed business account. Requires the can_edit_bio
  /// business bot right. Returns True on success.
  Future<bool> setBusinessAccountBio({
    required String businessConnectionId,
    String? bio,
  }) => execute(
    SetBusinessAccountBio(businessConnectionId: businessConnectionId, bio: bio),
  );

  /// Changes the profile photo of a managed business account. Requires the
  /// can_edit_profile_photo business bot right. Returns True on success.
  Future<bool> setBusinessAccountProfilePhoto({
    required String businessConnectionId,
    required InputProfilePhoto photo,
    bool? isPublic,
  }) => execute(
    SetBusinessAccountProfilePhoto(
      businessConnectionId: businessConnectionId,
      photo: photo,
      isPublic: isPublic,
    ),
  );

  /// Removes the current profile photo of a managed business account. Requires
  /// the can_edit_profile_photo business bot right. Returns True on success.
  Future<bool> removeBusinessAccountProfilePhoto({
    required String businessConnectionId,
    bool? isPublic,
  }) => execute(
    RemoveBusinessAccountProfilePhoto(
      businessConnectionId: businessConnectionId,
      isPublic: isPublic,
    ),
  );

  /// Changes the privacy settings pertaining to incoming gifts in a managed
  /// business account. Requires the can_change_gift_settings business bot
  /// right. Returns True on success.
  Future<bool> setBusinessAccountGiftSettings({
    required String businessConnectionId,
    required bool showGiftButton,
    required AcceptedGiftTypes acceptedGiftTypes,
  }) => execute(
    SetBusinessAccountGiftSettings(
      businessConnectionId: businessConnectionId,
      showGiftButton: showGiftButton,
      acceptedGiftTypes: acceptedGiftTypes,
    ),
  );

  /// Returns the amount of Telegram Stars owned by a managed business account.
  /// Requires the can_view_gifts_and_stars business bot right. Returns
  /// StarAmount on success.
  Future<StarAmount> getBusinessAccountStarBalance({
    required String businessConnectionId,
  }) => execute(
    GetBusinessAccountStarBalance(businessConnectionId: businessConnectionId),
  );

  /// Transfers Telegram Stars from the business account balance to the bot's
  /// balance. Requires the can_transfer_stars business bot right. Returns True
  /// on success.
  Future<bool> transferBusinessAccountStars({
    required String businessConnectionId,
    required int starCount,
  }) => execute(
    TransferBusinessAccountStars(
      businessConnectionId: businessConnectionId,
      starCount: starCount,
    ),
  );

  /// Returns the gifts received and owned by a managed business account.
  /// Requires the can_view_gifts_and_stars business bot right. Returns
  /// OwnedGifts on success.
  Future<OwnedGifts> getBusinessAccountGifts({
    required String businessConnectionId,
    bool? excludeUnsaved,
    bool? excludeSaved,
    bool? excludeUnlimited,
    bool? excludeLimitedUpgradable,
    bool? excludeLimitedNonUpgradable,
    bool? excludeUnique,
    bool? excludeFromBlockchain,
    bool? sortByPrice,
    String? offset,
    int? limit,
  }) => execute(
    GetBusinessAccountGifts(
      businessConnectionId: businessConnectionId,
      excludeUnsaved: excludeUnsaved,
      excludeSaved: excludeSaved,
      excludeUnlimited: excludeUnlimited,
      excludeLimitedUpgradable: excludeLimitedUpgradable,
      excludeLimitedNonUpgradable: excludeLimitedNonUpgradable,
      excludeUnique: excludeUnique,
      excludeFromBlockchain: excludeFromBlockchain,
      sortByPrice: sortByPrice,
      offset: offset,
      limit: limit,
    ),
  );

  /// Returns the gifts owned and hosted by a user. Returns OwnedGifts on
  /// success.
  Future<OwnedGifts> getUserGifts({
    required int userId,
    bool? excludeUnlimited,
    bool? excludeLimitedUpgradable,
    bool? excludeLimitedNonUpgradable,
    bool? excludeFromBlockchain,
    bool? excludeUnique,
    bool? sortByPrice,
    String? offset,
    int? limit,
  }) => execute(
    GetUserGifts(
      userId: userId,
      excludeUnlimited: excludeUnlimited,
      excludeLimitedUpgradable: excludeLimitedUpgradable,
      excludeLimitedNonUpgradable: excludeLimitedNonUpgradable,
      excludeFromBlockchain: excludeFromBlockchain,
      excludeUnique: excludeUnique,
      sortByPrice: sortByPrice,
      offset: offset,
      limit: limit,
    ),
  );

  /// Returns the gifts owned by a chat. Returns OwnedGifts on success.
  Future<OwnedGifts> getChatGifts({
    required Object chatId,
    bool? excludeUnsaved,
    bool? excludeSaved,
    bool? excludeUnlimited,
    bool? excludeLimitedUpgradable,
    bool? excludeLimitedNonUpgradable,
    bool? excludeFromBlockchain,
    bool? excludeUnique,
    bool? sortByPrice,
    String? offset,
    int? limit,
  }) => execute(
    GetChatGifts(
      chatId: chatId,
      excludeUnsaved: excludeUnsaved,
      excludeSaved: excludeSaved,
      excludeUnlimited: excludeUnlimited,
      excludeLimitedUpgradable: excludeLimitedUpgradable,
      excludeLimitedNonUpgradable: excludeLimitedNonUpgradable,
      excludeFromBlockchain: excludeFromBlockchain,
      excludeUnique: excludeUnique,
      sortByPrice: sortByPrice,
      offset: offset,
      limit: limit,
    ),
  );

  /// Use this method to get information about a unique gift by its name.
  /// Returns a UniqueGift object on success.
  Future<UniqueGift> getUniqueGift({required String name}) =>
      execute(GetUniqueGift(name: name));

  /// Converts a given regular gift to Telegram Stars. Requires the
  /// can_convert_gifts_to_stars business bot right. Returns True on success.
  Future<bool> convertGiftToStars({
    required String businessConnectionId,
    required String ownedGiftId,
  }) => execute(
    ConvertGiftToStars(
      businessConnectionId: businessConnectionId,
      ownedGiftId: ownedGiftId,
    ),
  );

  /// Upgrades a given regular gift to a unique gift. Requires the
  /// can_transfer_and_upgrade_gifts business bot right. Additionally requires
  /// the can_transfer_stars business bot right if the upgrade is paid. Returns
  /// True on success.
  Future<bool> upgradeGift({
    required String businessConnectionId,
    required String ownedGiftId,
    bool? keepOriginalDetails,
    int? starCount,
  }) => execute(
    UpgradeGift(
      businessConnectionId: businessConnectionId,
      ownedGiftId: ownedGiftId,
      keepOriginalDetails: keepOriginalDetails,
      starCount: starCount,
    ),
  );

  /// Transfers an owned unique gift to another user. Requires the
  /// can_transfer_and_upgrade_gifts business bot right. Requires the
  /// can_transfer_stars business bot right if the transfer is paid. Returns
  /// True on success.
  Future<bool> transferGift({
    required String businessConnectionId,
    required String ownedGiftId,
    required int newOwnerChatId,
    int? starCount,
  }) => execute(
    TransferGift(
      businessConnectionId: businessConnectionId,
      ownedGiftId: ownedGiftId,
      newOwnerChatId: newOwnerChatId,
      starCount: starCount,
    ),
  );

  /// Deletes a regular gift owned by a managed business account without
  /// receiving Telegram Stars for it. Requires the can_convert_gifts_to_stars
  /// business bot right. The gift can be deleted only if it isn't limited (the
  /// field total_count of the Gift is omitted) and wasn't refunded. Returns
  /// True on success.
  Future<bool> deleteBusinessAccountGift({
    required String businessConnectionId,
    required String ownedGiftId,
  }) => execute(
    DeleteBusinessAccountGift(
      businessConnectionId: businessConnectionId,
      ownedGiftId: ownedGiftId,
    ),
  );

  /// Posts a story on behalf of a managed business account. Requires the
  /// can_manage_stories business bot right. Returns Story on success.
  Future<Story> postStory({
    required String businessConnectionId,
    required InputStoryContent content,
    required int activePeriod,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    List<StoryArea>? areas,
    bool? postToChatPage,
    bool? protectContent,
  }) => execute(
    PostStory(
      businessConnectionId: businessConnectionId,
      content: content,
      activePeriod: activePeriod,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      areas: areas,
      postToChatPage: postToChatPage,
      protectContent: protectContent,
    ),
  );

  /// Reposts a story on behalf of a business account from another business
  /// account. Both business accounts must be managed by the same bot, and the
  /// story on the source account must have been posted (or reposted) by the
  /// bot. Requires the can_manage_stories business bot right for both business
  /// accounts. Returns Story on success.
  Future<Story> repostStory({
    required String businessConnectionId,
    required int fromChatId,
    required int fromStoryId,
    required int activePeriod,
    bool? postToChatPage,
    bool? protectContent,
  }) => execute(
    RepostStory(
      businessConnectionId: businessConnectionId,
      fromChatId: fromChatId,
      fromStoryId: fromStoryId,
      activePeriod: activePeriod,
      postToChatPage: postToChatPage,
      protectContent: protectContent,
    ),
  );

  /// Edits a story previously posted by the bot on behalf of a managed business
  /// account. Requires the can_manage_stories business bot right. Returns Story
  /// on success.
  Future<Story> editStory({
    required String businessConnectionId,
    required int storyId,
    required InputStoryContent content,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    List<StoryArea>? areas,
  }) => execute(
    EditStory(
      businessConnectionId: businessConnectionId,
      storyId: storyId,
      content: content,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      areas: areas,
    ),
  );

  /// Deletes a story previously posted by the bot on behalf of a managed
  /// business account. Requires the can_manage_stories business bot right.
  /// Returns True on success.
  Future<bool> deleteStory({
    required String businessConnectionId,
    required int storyId,
  }) => execute(
    DeleteStory(businessConnectionId: businessConnectionId, storyId: storyId),
  );

  /// Use this method to set the result of an interaction with a Web App and
  /// send a corresponding message on behalf of the user to the chat from which
  /// the query originated. On success, a SentWebAppMessage object is returned.
  Future<SentWebAppMessage> answerWebAppQuery({
    required String webAppQueryId,
    required InlineQueryResult result,
  }) =>
      execute(AnswerWebAppQuery(webAppQueryId: webAppQueryId, result: result));

  /// Stores a message that can be sent by a user of a Mini App. Returns a
  /// PreparedInlineMessage object.
  Future<PreparedInlineMessage> savePreparedInlineMessage({
    required int userId,
    required InlineQueryResult result,
    bool? allowUserChats,
    bool? allowBotChats,
    bool? allowGroupChats,
    bool? allowChannelChats,
  }) => execute(
    SavePreparedInlineMessage(
      userId: userId,
      result: result,
      allowUserChats: allowUserChats,
      allowBotChats: allowBotChats,
      allowGroupChats: allowGroupChats,
      allowChannelChats: allowChannelChats,
    ),
  );

  /// Stores a keyboard button that can be used by a user within a Mini App.
  /// Returns a PreparedKeyboardButton object.
  Future<PreparedKeyboardButton> savePreparedKeyboardButton({
    required int userId,
    required KeyboardButton button,
  }) => execute(SavePreparedKeyboardButton(userId: userId, button: button));

  /// Use this method to edit text, rich and game messages. On success, if the
  /// edited message is not an inline message, the edited Message is returned;
  /// otherwise, True is returned. Note that business messages that were not
  /// sent by the bot and do not contain an inline keyboard can only be edited
  /// within 48 hours from the time they were sent.
  Future<Message?> editMessageText({
    String? businessConnectionId,
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    String? text,
    String? parseMode,
    List<MessageEntity>? entities,
    LinkPreviewOptions? linkPreviewOptions,
    InputRichMessage? richMessage,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditMessageText(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      text: text,
      parseMode: parseMode,
      entities: entities,
      linkPreviewOptions: linkPreviewOptions,
      richMessage: richMessage,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit captions of messages. On success, if the edited
  /// message is not an inline message, the edited Message is returned;
  /// otherwise, True is returned. Note that business messages that were not
  /// sent by the bot and do not contain an inline keyboard can only be edited
  /// within 48 hours from the time they were sent.
  Future<Message?> editMessageCaption({
    String? businessConnectionId,
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditMessageCaption(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit animation, audio, document, live photo, photo, or
  /// video messages, or to replace a text or a rich message with media. If a
  /// message is part of a message album, then it can be edited only to an audio
  /// for audio albums, only to a document for document albums and to a photo, a
  /// live photo, or a video otherwise. When an inline message is edited, a new
  /// file can't be uploaded; use a previously uploaded file via its file_id or
  /// specify a URL. On success, if the edited message is not an inline message,
  /// the edited Message is returned; otherwise, True is returned. Note that
  /// business messages that were not sent by the bot and do not contain an
  /// inline keyboard can only be edited within 48 hours from the time they were
  /// sent.
  Future<Message?> editMessageMedia({
    required InputMedia media,
    String? businessConnectionId,
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditMessageMedia(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      media: media,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit live location messages. A location can be edited
  /// until its live_period expires or editing is explicitly disabled by a call
  /// to stopMessageLiveLocation. On success, if the edited message is not an
  /// inline message, the edited Message is returned; otherwise, True is
  /// returned.
  Future<Message?> editMessageLiveLocation({
    required double latitude,
    required double longitude,
    String? businessConnectionId,
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    int? livePeriod,
    double? horizontalAccuracy,
    int? heading,
    int? proximityAlertRadius,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditMessageLiveLocation(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      latitude: latitude,
      longitude: longitude,
      livePeriod: livePeriod,
      horizontalAccuracy: horizontalAccuracy,
      heading: heading,
      proximityAlertRadius: proximityAlertRadius,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to stop updating a live location message before
  /// live_period expires. On success, if the message is not an inline message,
  /// the edited Message is returned; otherwise, True is returned.
  Future<Message?> stopMessageLiveLocation({
    String? businessConnectionId,
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    StopMessageLiveLocation(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit a checklist on behalf of a connected business
  /// account. On success, the edited Message is returned.
  Future<Message> editMessageChecklist({
    required String businessConnectionId,
    required Object chatId,
    required int messageId,
    required InputChecklist checklist,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditMessageChecklist(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      checklist: checklist,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit data of a widget in a message sent by the bot or
  /// via the bot (for inline bots). Public data of a shared widget can be
  /// changed at most once per second. On success, True is returned.
  Future<bool> editMessageWidgetData({
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    String? publicData,
    String? chatData,
  }) => execute(
    EditMessageWidgetData(
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      publicData: publicData,
      chatData: chatData,
    ),
  );

  /// Use this method to edit public data of a shared widget created by the bot.
  /// A shared widget can be edited at most once per second. On success, True is
  /// returned.
  Future<bool> editSharedWidgetData({
    required String widgetId,
    required String publicData,
    int? cacheTime,
  }) => execute(
    EditSharedWidgetData(
      widgetId: widgetId,
      publicData: publicData,
      cacheTime: cacheTime,
    ),
  );

  /// Use this method to edit only the reply markup of messages. On success, if
  /// the edited message is not an inline message, the edited Message is
  /// returned; otherwise, True is returned. Note that business messages that
  /// were not sent by the bot and do not contain an inline keyboard can only be
  /// edited within 48 hours from the time they were sent.
  Future<Message?> editMessageReplyMarkup({
    String? businessConnectionId,
    Object? chatId,
    int? messageId,
    String? inlineMessageId,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditMessageReplyMarkup(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to stop a poll which was sent by the bot. On success, the
  /// stopped Poll is returned.
  Future<Poll> stopPoll({
    required Object chatId,
    required int messageId,
    String? businessConnectionId,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    StopPoll(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageId: messageId,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit an ephemeral text or rich message. Note that it is
  /// not guaranteed that the user will receive the message edit event,
  /// especially if they are offline. On success, True is returned.
  Future<bool> editEphemeralMessageText({
    required Object chatId,
    required int receiverUserId,
    required int ephemeralMessageId,
    String? text,
    String? parseMode,
    List<MessageEntity>? entities,
    InputRichMessage? richMessage,
    LinkPreviewOptions? linkPreviewOptions,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditEphemeralMessageText(
      chatId: chatId,
      receiverUserId: receiverUserId,
      ephemeralMessageId: ephemeralMessageId,
      text: text,
      parseMode: parseMode,
      entities: entities,
      richMessage: richMessage,
      linkPreviewOptions: linkPreviewOptions,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit the media of an ephemeral message. Note that it is
  /// not guaranteed that the user will receive the message edit event,
  /// especially if they are offline. On success, True is returned.
  Future<bool> editEphemeralMessageMedia({
    required Object chatId,
    required int receiverUserId,
    required int ephemeralMessageId,
    required InputMedia media,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditEphemeralMessageMedia(
      chatId: chatId,
      receiverUserId: receiverUserId,
      ephemeralMessageId: ephemeralMessageId,
      media: media,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit the caption of an ephemeral message. Note that it
  /// is not guaranteed that the user will receive the message edit event,
  /// especially if they are offline. On success, True is returned.
  Future<bool> editEphemeralMessageCaption({
    required Object chatId,
    required int receiverUserId,
    required int ephemeralMessageId,
    String? caption,
    String? parseMode,
    List<MessageEntity>? captionEntities,
    bool? showCaptionAboveMedia,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditEphemeralMessageCaption(
      chatId: chatId,
      receiverUserId: receiverUserId,
      ephemeralMessageId: ephemeralMessageId,
      caption: caption,
      parseMode: parseMode,
      captionEntities: captionEntities,
      showCaptionAboveMedia: showCaptionAboveMedia,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to edit only the reply markup of an ephemeral message.
  /// Note that it is not guaranteed that the user will receive the message edit
  /// event, especially if they are offline. On success, True is returned.
  Future<bool> editEphemeralMessageReplyMarkup({
    required Object chatId,
    required int receiverUserId,
    required int ephemeralMessageId,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    EditEphemeralMessageReplyMarkup(
      chatId: chatId,
      receiverUserId: receiverUserId,
      ephemeralMessageId: ephemeralMessageId,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to approve a suggested post in a direct messages chat. The
  /// bot must have the 'can_post_messages' administrator right in the
  /// corresponding channel chat. Returns True on success.
  Future<bool> approveSuggestedPost({
    required int chatId,
    required int messageId,
    int? sendDate,
  }) => execute(
    ApproveSuggestedPost(
      chatId: chatId,
      messageId: messageId,
      sendDate: sendDate,
    ),
  );

  /// Use this method to decline a suggested post in a direct messages chat. The
  /// bot must have the 'can_manage_direct_messages' administrator right in the
  /// corresponding channel chat. Returns True on success.
  Future<bool> declineSuggestedPost({
    required int chatId,
    required int messageId,
    String? comment,
  }) => execute(
    DeclineSuggestedPost(
      chatId: chatId,
      messageId: messageId,
      comment: comment,
    ),
  );

  /// Use this method to delete a message, including service messages, with the
  /// following limitations:- A message can only be deleted if it was sent less
  /// than 48 hours ago.- Service messages about a supergroup, channel, or forum
  /// topic creation can't be deleted.- A dice message in a private chat can
  /// only be deleted if it was sent more than 24 hours ago.- Bots can delete
  /// outgoing messages in private chats, groups, and supergroups.- Bots can
  /// delete incoming messages in private chats.- Bots granted can_post_messages
  /// permissions can delete outgoing messages in channels.- If the bot is an
  /// administrator of a group, it can delete any message there.- If the bot has
  /// the can_delete_messages administrator right in a supergroup or a channel,
  /// it can delete any message there.- If the bot has the
  /// can_manage_direct_messages administrator right in a channel, it can delete
  /// any message in the corresponding direct messages chat.Returns True on
  /// success.
  Future<bool> deleteMessage({
    required Object chatId,
    required int messageId,
  }) => execute(DeleteMessage(chatId: chatId, messageId: messageId));

  /// Use this method to delete multiple messages simultaneously. If some of the
  /// specified messages can't be found, they are skipped. Returns True on
  /// success.
  Future<bool> deleteMessages({
    required Object chatId,
    required List<int> messageIds,
  }) => execute(DeleteMessages(chatId: chatId, messageIds: messageIds));

  /// Use this method to delete an ephemeral message. Note that it is not
  /// guaranteed that the user will receive the message deletion event,
  /// especially if they are offline. Returns True on success.
  Future<bool> deleteEphemeralMessage({
    required Object chatId,
    required int receiverUserId,
    required int ephemeralMessageId,
  }) => execute(
    DeleteEphemeralMessage(
      chatId: chatId,
      receiverUserId: receiverUserId,
      ephemeralMessageId: ephemeralMessageId,
    ),
  );

  /// Use this method to remove a reaction from a message in a group or a
  /// supergroup chat. The bot must have the 'can_delete_messages' administrator
  /// right in the chat. Returns True on success.
  Future<bool> deleteMessageReaction({
    required Object chatId,
    required int messageId,
    int? userId,
    int? actorChatId,
  }) => execute(
    DeleteMessageReaction(
      chatId: chatId,
      messageId: messageId,
      userId: userId,
      actorChatId: actorChatId,
    ),
  );

  /// Use this method to remove up to 10000 recent reactions in a group or a
  /// supergroup chat added by a given user or chat. The bot must have the
  /// 'can_delete_messages' administrator right in the chat. Returns True on
  /// success.
  Future<bool> deleteAllMessageReactions({
    required Object chatId,
    int? userId,
    int? actorChatId,
  }) => execute(
    DeleteAllMessageReactions(
      chatId: chatId,
      userId: userId,
      actorChatId: actorChatId,
    ),
  );

  /// Use this method to send static .WEBP, animated .TGS, or video .WEBM
  /// stickers. On success, the sent Message is returned.
  Future<Message> sendSticker({
    required InputFile sticker,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    String? emoji,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendSticker(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      sticker: sticker,
      emoji: emoji,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to get a sticker set. On success, a StickerSet object is
  /// returned.
  Future<StickerSet> getStickerSet({required String name}) =>
      execute(GetStickerSet(name: name));

  /// Use this method to get information about custom emoji stickers by their
  /// identifiers. Returns an Array of Sticker objects.
  Future<List<Sticker>> getCustomEmojiStickers({
    required List<String> customEmojiIds,
  }) => execute(GetCustomEmojiStickers(customEmojiIds: customEmojiIds));

  /// Use this method to upload a file with a sticker for later use in the
  /// createNewStickerSet, addStickerToSet, or replaceStickerInSet methods (the
  /// file can be used multiple times). Returns the uploaded File on success.
  Future<File> uploadStickerFile({
    required int userId,
    required InputFile sticker,
    required String stickerFormat,
  }) => execute(
    UploadStickerFile(
      userId: userId,
      sticker: sticker,
      stickerFormat: stickerFormat,
    ),
  );

  /// Use this method to create a new sticker set owned by a user. The bot will
  /// be able to edit the sticker set thus created. Returns True on success.
  Future<bool> createNewStickerSet({
    required int userId,
    required String name,
    required String title,
    required List<InputSticker> stickers,
    String? stickerType,
    bool? needsRepainting,
  }) => execute(
    CreateNewStickerSet(
      userId: userId,
      name: name,
      title: title,
      stickers: stickers,
      stickerType: stickerType,
      needsRepainting: needsRepainting,
    ),
  );

  /// Use this method to add a new sticker to a set created by the bot. Emoji
  /// sticker sets can have up to 200 stickers. Other sticker sets can have up
  /// to 120 stickers. Returns True on success.
  Future<bool> addStickerToSet({
    required int userId,
    required String name,
    required InputSticker sticker,
  }) => execute(AddStickerToSet(userId: userId, name: name, sticker: sticker));

  /// Use this method to move a sticker in a set created by the bot to a
  /// specific position. Returns True on success.
  Future<bool> setStickerPositionInSet({
    required String sticker,
    required int position,
  }) => execute(SetStickerPositionInSet(sticker: sticker, position: position));

  /// Use this method to delete a sticker from a set created by the bot. Returns
  /// True on success.
  Future<bool> deleteStickerFromSet({required String sticker}) =>
      execute(DeleteStickerFromSet(sticker: sticker));

  /// Use this method to replace an existing sticker in a sticker set with a new
  /// one. The method is equivalent to calling deleteStickerFromSet, then
  /// addStickerToSet, then setStickerPositionInSet. Returns True on success.
  Future<bool> replaceStickerInSet({
    required int userId,
    required String name,
    required String oldSticker,
    required InputSticker sticker,
  }) => execute(
    ReplaceStickerInSet(
      userId: userId,
      name: name,
      oldSticker: oldSticker,
      sticker: sticker,
    ),
  );

  /// Use this method to change the list of emoji assigned to a regular or
  /// custom emoji sticker. The sticker must belong to a sticker set created by
  /// the bot. Returns True on success.
  Future<bool> setStickerEmojiList({
    required String sticker,
    required List<String> emojiList,
  }) => execute(SetStickerEmojiList(sticker: sticker, emojiList: emojiList));

  /// Use this method to change search keywords assigned to a regular or custom
  /// emoji sticker. The sticker must belong to a sticker set created by the
  /// bot. Returns True on success.
  Future<bool> setStickerKeywords({
    required String sticker,
    List<String>? keywords,
  }) => execute(SetStickerKeywords(sticker: sticker, keywords: keywords));

  /// Use this method to change the mask position of a mask sticker. The sticker
  /// must belong to a sticker set that was created by the bot. Returns True on
  /// success.
  Future<bool> setStickerMaskPosition({
    required String sticker,
    MaskPosition? maskPosition,
  }) => execute(
    SetStickerMaskPosition(sticker: sticker, maskPosition: maskPosition),
  );

  /// Use this method to set the title of a created sticker set. Returns True on
  /// success.
  Future<bool> setStickerSetTitle({
    required String name,
    required String title,
  }) => execute(SetStickerSetTitle(name: name, title: title));

  /// Use this method to set the thumbnail of a regular or mask sticker set. The
  /// format of the thumbnail file must match the format of the stickers in the
  /// set. Returns True on success.
  Future<bool> setStickerSetThumbnail({
    required String name,
    required int userId,
    required String format,
    InputFile? thumbnail,
  }) => execute(
    SetStickerSetThumbnail(
      name: name,
      userId: userId,
      thumbnail: thumbnail,
      format: format,
    ),
  );

  /// Use this method to set the thumbnail of a custom emoji sticker set.
  /// Returns True on success.
  Future<bool> setCustomEmojiStickerSetThumbnail({
    required String name,
    String? customEmojiId,
  }) => execute(
    SetCustomEmojiStickerSetThumbnail(name: name, customEmojiId: customEmojiId),
  );

  /// Use this method to delete a sticker set that was created by the bot.
  /// Returns True on success.
  Future<bool> deleteStickerSet({required String name}) =>
      execute(DeleteStickerSet(name: name));

  /// Use this method to send rich messages. If the message contains a block
  /// with a media element, then the bot must have the right to send the media
  /// to the chat. On success, the sent Message is returned.
  Future<Message> sendRichMessage({
    required InputRichMessage richMessage,
    String? businessConnectionId,
    Object? chatId,
    int? messageThreadId,
    int? directMessagesTopicId,
    EphemeralMessageParameters? ephemeralMessageParameters,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    ReplyMarkup? replyMarkup,
  }) => execute(
    SendRichMessage(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      ephemeralMessageParameters: ephemeralMessageParameters,
      richMessage: richMessage,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to stream a partial rich message to a user while the
  /// message is being generated. Note that the streamed draft is ephemeral and
  /// acts as a temporary 30-second preview - once the output is finalized, you
  /// must call sendRichMessage with the complete message to persist it in the
  /// user's chat. Returns True on success.
  Future<bool> sendRichMessageDraft({
    required int chatId,
    required int draftId,
    required InputRichMessage richMessage,
    int? messageThreadId,
    bool? canStop,
    bool? keepOnStop,
  }) => execute(
    SendRichMessageDraft(
      chatId: chatId,
      messageThreadId: messageThreadId,
      draftId: draftId,
      richMessage: richMessage,
      canStop: canStop,
      keepOnStop: keepOnStop,
    ),
  );

  /// Use this method to send answers to an inline query. On success, True is
  /// returned.No more than 50 results per query are allowed.
  Future<bool> answerInlineQuery({
    required String inlineQueryId,
    required List<InlineQueryResult> results,
    int? cacheTime,
    bool? isPersonal,
    String? nextOffset,
    InlineQueryResultsButton? button,
  }) => execute(
    AnswerInlineQuery(
      inlineQueryId: inlineQueryId,
      results: results,
      cacheTime: cacheTime,
      isPersonal: isPersonal,
      nextOffset: nextOffset,
      button: button,
    ),
  );

  /// Use this method to send invoices. On success, the sent Message is
  /// returned.
  Future<Message> sendInvoice({
    required Object chatId,
    required String title,
    required String description,
    required String payload,
    required String currency,
    required List<LabeledPrice> prices,
    int? messageThreadId,
    int? directMessagesTopicId,
    String? providerToken,
    int? maxTipAmount,
    List<int>? suggestedTipAmounts,
    String? startParameter,
    String? providerData,
    String? photoUrl,
    int? photoSize,
    int? photoWidth,
    int? photoHeight,
    bool? needName,
    bool? needPhoneNumber,
    bool? needEmail,
    bool? needShippingAddress,
    bool? sendPhoneNumberToProvider,
    bool? sendEmailToProvider,
    bool? isFlexible,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    SuggestedPostParameters? suggestedPostParameters,
    ReplyParameters? replyParameters,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    SendInvoice(
      chatId: chatId,
      messageThreadId: messageThreadId,
      directMessagesTopicId: directMessagesTopicId,
      title: title,
      description: description,
      payload: payload,
      providerToken: providerToken,
      currency: currency,
      prices: prices,
      maxTipAmount: maxTipAmount,
      suggestedTipAmounts: suggestedTipAmounts,
      startParameter: startParameter,
      providerData: providerData,
      photoUrl: photoUrl,
      photoSize: photoSize,
      photoWidth: photoWidth,
      photoHeight: photoHeight,
      needName: needName,
      needPhoneNumber: needPhoneNumber,
      needEmail: needEmail,
      needShippingAddress: needShippingAddress,
      sendPhoneNumberToProvider: sendPhoneNumberToProvider,
      sendEmailToProvider: sendEmailToProvider,
      isFlexible: isFlexible,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      suggestedPostParameters: suggestedPostParameters,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to create a link for an invoice. Returns the created
  /// invoice link as String on success.
  Future<String> createInvoiceLink({
    required String title,
    required String description,
    required String payload,
    required String currency,
    required List<LabeledPrice> prices,
    String? businessConnectionId,
    String? providerToken,
    int? subscriptionPeriod,
    int? maxTipAmount,
    List<int>? suggestedTipAmounts,
    String? providerData,
    String? photoUrl,
    int? photoSize,
    int? photoWidth,
    int? photoHeight,
    bool? needName,
    bool? needPhoneNumber,
    bool? needEmail,
    bool? needShippingAddress,
    bool? sendPhoneNumberToProvider,
    bool? sendEmailToProvider,
    bool? isFlexible,
  }) => execute(
    CreateInvoiceLink(
      businessConnectionId: businessConnectionId,
      title: title,
      description: description,
      payload: payload,
      providerToken: providerToken,
      currency: currency,
      prices: prices,
      subscriptionPeriod: subscriptionPeriod,
      maxTipAmount: maxTipAmount,
      suggestedTipAmounts: suggestedTipAmounts,
      providerData: providerData,
      photoUrl: photoUrl,
      photoSize: photoSize,
      photoWidth: photoWidth,
      photoHeight: photoHeight,
      needName: needName,
      needPhoneNumber: needPhoneNumber,
      needEmail: needEmail,
      needShippingAddress: needShippingAddress,
      sendPhoneNumberToProvider: sendPhoneNumberToProvider,
      sendEmailToProvider: sendEmailToProvider,
      isFlexible: isFlexible,
    ),
  );

  /// If you sent an invoice requesting a shipping address and the parameter
  /// is_flexible was specified, the Bot API will send an Update with a
  /// shipping_query field to the bot. Use this method to reply to shipping
  /// queries. On success, True is returned.
  Future<bool> answerShippingQuery({
    required String shippingQueryId,
    required bool ok,
    List<ShippingOption>? shippingOptions,
    String? errorMessage,
  }) => execute(
    AnswerShippingQuery(
      shippingQueryId: shippingQueryId,
      ok: ok,
      shippingOptions: shippingOptions,
      errorMessage: errorMessage,
    ),
  );

  /// Once the user has confirmed their payment and shipping details, the Bot
  /// API sends the final confirmation in the form of an Update with the field
  /// pre_checkout_query. Use this method to respond to such pre-checkout
  /// queries. On success, True is returned. Note: The Bot API must receive an
  /// answer within 10 seconds after the pre-checkout query was sent.
  Future<bool> answerPreCheckoutQuery({
    required String preCheckoutQueryId,
    required bool ok,
    String? errorMessage,
  }) => execute(
    AnswerPreCheckoutQuery(
      preCheckoutQueryId: preCheckoutQueryId,
      ok: ok,
      errorMessage: errorMessage,
    ),
  );

  /// A method to get the current Telegram Stars balance of the bot. Requires no
  /// parameters. On success, returns a StarAmount object.
  Future<StarAmount> getMyStarBalance() => execute(const GetMyStarBalance());

  /// Returns the bot's Telegram Star transactions in chronological order. On
  /// success, returns a StarTransactions object.
  Future<StarTransactions> getStarTransactions({int? offset, int? limit}) =>
      execute(GetStarTransactions(offset: offset, limit: limit));

  /// Refunds a successful payment in Telegram Stars. Returns True on success.
  Future<bool> refundStarPayment({
    required int userId,
    required String telegramPaymentChargeId,
  }) => execute(
    RefundStarPayment(
      userId: userId,
      telegramPaymentChargeId: telegramPaymentChargeId,
    ),
  );

  /// Allows the bot to cancel or re-enable extension of a subscription paid in
  /// Telegram Stars. Returns True on success.
  Future<bool> editUserStarSubscription({
    required int userId,
    required String telegramPaymentChargeId,
    required bool isCanceled,
  }) => execute(
    EditUserStarSubscription(
      userId: userId,
      telegramPaymentChargeId: telegramPaymentChargeId,
      isCanceled: isCanceled,
    ),
  );

  /// Informs a user that some of the Telegram Passport elements they provided
  /// contain errors. The user will not be able to re-submit their Passport to
  /// you until the errors are fixed (the contents of the field for which you
  /// returned the error must change). Returns True on success.
  ///
  /// Use this if the data submitted by the user doesn't satisfy the standards
  /// your service requires for any reason. For example, if a birthday date
  /// seems invalid, a submitted document is blurry, a scan shows evidence of
  /// tampering, etc. Supply some details in the error message to make sure the
  /// user knows how to correct the issues.
  Future<bool> setPassportDataErrors({
    required int userId,
    required List<PassportElementError> errors,
  }) => execute(SetPassportDataErrors(userId: userId, errors: errors));

  /// Use this method to send a game. On success, the sent Message is returned.
  Future<Message> sendGame({
    required Object chatId,
    required String gameShortName,
    String? businessConnectionId,
    int? messageThreadId,
    bool? disableNotification,
    bool? protectContent,
    bool? allowPaidBroadcast,
    String? messageEffectId,
    ReplyParameters? replyParameters,
    InlineKeyboardMarkup? replyMarkup,
  }) => execute(
    SendGame(
      businessConnectionId: businessConnectionId,
      chatId: chatId,
      messageThreadId: messageThreadId,
      gameShortName: gameShortName,
      disableNotification: disableNotification,
      protectContent: protectContent,
      allowPaidBroadcast: allowPaidBroadcast,
      messageEffectId: messageEffectId,
      replyParameters: replyParameters,
      replyMarkup: replyMarkup,
    ),
  );

  /// Use this method to set the score of the specified user in a game message.
  /// On success, if the message is not an inline message, the Message is
  /// returned; otherwise, True is returned. Returns an error if the new score
  /// is not greater than the user's current score in the chat and force is
  /// False.
  Future<Message?> setGameScore({
    required int userId,
    required int score,
    bool? force,
    bool? disableEditMessage,
    int? chatId,
    int? messageId,
    String? inlineMessageId,
  }) => execute(
    SetGameScore(
      userId: userId,
      score: score,
      force: force,
      disableEditMessage: disableEditMessage,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
    ),
  );

  /// Use this method to get data for high score tables. Will return the score
  /// of the specified user and several of their neighbors in a game. Returns an
  /// Array of GameHighScore objects.
  ///
  /// This method will currently return scores for the target user, plus two of
  /// their closest neighbors on each side. Will also return the top three users
  /// if the user and their neighbors are not among them. Please note that this
  /// behavior is subject to change.
  Future<List<GameHighScore>> getGameHighScores({
    required int userId,
    int? chatId,
    int? messageId,
    String? inlineMessageId,
  }) => execute(
    GetGameHighScores(
      userId: userId,
      chatId: chatId,
      messageId: messageId,
      inlineMessageId: inlineMessageId,
    ),
  );
}
