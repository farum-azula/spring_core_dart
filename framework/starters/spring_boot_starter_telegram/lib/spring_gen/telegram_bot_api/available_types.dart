// Written by tool/telegram_bot_api.dart: do not edit.
// ignore_for_file: lines_longer_than_80_chars

part of 'telegram_bot_api.dart';

/// This object contains full information about the bot itself.
final class BotFullInfo {
  /// A BotFullInfo of its fields.
  const BotFullInfo({
    required this.id,
    required this.isBot,
    required this.firstName,
    required this.canJoinGroups,
    required this.canReadAllGroupMessages,
    required this.supportsGuestQueries,
    required this.supportsInlineQueries,
    required this.needsInlineQueryLocation,
    required this.canConnectToBusiness,
    required this.hasMainWebApp,
    required this.hasTopicsEnabled,
    required this.allowsUsersToCreateTopics,
    required this.hasTopicSidebar,
    required this.canManageBots,
    required this.supportsJoinRequestQueries,
    this.username,
    this.activeUsernames,
    this.inlineQueryPlaceholder,
  });

  /// Reads a BotFullInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BotFullInfo.fromJson(Map<String, Object?> json) => BotFullInfo(
    id: (json['id']! as num).toInt(),
    isBot: json['is_bot']! as bool,
    firstName: json['first_name']! as String,
    username: json['username'] == null ? null : json['username']! as String,
    activeUsernames: json['active_usernames'] == null
        ? null
        : [
            for (final e in json['active_usernames']! as List<Object?>)
              e! as String,
          ],
    canJoinGroups: json['can_join_groups']! as bool,
    canReadAllGroupMessages: json['can_read_all_group_messages']! as bool,
    supportsGuestQueries: json['supports_guest_queries']! as bool,
    supportsInlineQueries: json['supports_inline_queries']! as bool,
    inlineQueryPlaceholder: json['inline_query_placeholder'] == null
        ? null
        : json['inline_query_placeholder']! as String,
    needsInlineQueryLocation: json['needs_inline_query_location']! as bool,
    canConnectToBusiness: json['can_connect_to_business']! as bool,
    hasMainWebApp: json['has_main_web_app']! as bool,
    hasTopicsEnabled: json['has_topics_enabled']! as bool,
    allowsUsersToCreateTopics: json['allows_users_to_create_topics']! as bool,
    hasTopicSidebar: json['has_topic_sidebar']! as bool,
    canManageBots: json['can_manage_bots']! as bool,
    supportsJoinRequestQueries: json['supports_join_request_queries']! as bool,
  );

  /// Unique identifier for this bot. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// 64-bit integer or double-precision float type is safe for storing this
  /// identifier.
  final int id;

  /// Always True
  final bool isBot;

  /// Bot's first name
  final String firstName;

  /// Optional. Bot's username
  final String? username;

  /// Optional. If non-empty, the list of all active usernames of the bot
  final List<String>? activeUsernames;

  /// True, if the bot can be added to groups
  final bool canJoinGroups;

  /// True, if privacy mode is disabled for the bot
  final bool canReadAllGroupMessages;

  /// True, if the bot supports guest queries from chats it is not a member of
  final bool supportsGuestQueries;

  /// True, if the bot supports inline queries
  final bool supportsInlineQueries;

  /// Optional. Placeholder for inline queries, which is shown in the input
  /// field after the bot's username; omitted if the default placeholder is used
  final String? inlineQueryPlaceholder;

  /// True, if the bot requests the location of the user with every inline query
  final bool needsInlineQueryLocation;

  /// True, if the bot can be connected to a user account to manage it
  final bool canConnectToBusiness;

  /// True, if the bot has a main Web App
  final bool hasMainWebApp;

  /// True, if the bot has forum topic mode enabled in private chats
  final bool hasTopicsEnabled;

  /// True, if the bot allows users to create and delete topics in private chats
  final bool allowsUsersToCreateTopics;

  /// True, if topics in private chats with the bot are shown in a sidebar
  final bool hasTopicSidebar;

  /// True, if other bots can be created to be controlled by the bot
  final bool canManageBots;

  /// True, if the bot supports join request queries and can be assigned to
  /// process them
  final bool supportsJoinRequestQueries;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'is_bot': isBot,
    'first_name': firstName,
    'username': ?username,
    'active_usernames': ?activeUsernames,
    'can_join_groups': canJoinGroups,
    'can_read_all_group_messages': canReadAllGroupMessages,
    'supports_guest_queries': supportsGuestQueries,
    'supports_inline_queries': supportsInlineQueries,
    'inline_query_placeholder': ?inlineQueryPlaceholder,
    'needs_inline_query_location': needsInlineQueryLocation,
    'can_connect_to_business': canConnectToBusiness,
    'has_main_web_app': hasMainWebApp,
    'has_topics_enabled': hasTopicsEnabled,
    'allows_users_to_create_topics': allowsUsersToCreateTopics,
    'has_topic_sidebar': hasTopicSidebar,
    'can_manage_bots': canManageBots,
    'supports_join_request_queries': supportsJoinRequestQueries,
  };
}

/// This object represents a Telegram user or bot.
final class User {
  /// An User of its fields.
  const User({
    required this.id,
    required this.isBot,
    required this.firstName,
    this.lastName,
    this.username,
    this.languageCode,
    this.isPremium,
    this.addedToAttachmentMenu,
  });

  /// Reads an User from the JSON of the Bot API; unknown fields are ignored.
  factory User.fromJson(Map<String, Object?> json) => User(
    id: (json['id']! as num).toInt(),
    isBot: json['is_bot']! as bool,
    firstName: json['first_name']! as String,
    lastName: json['last_name'] == null ? null : json['last_name']! as String,
    username: json['username'] == null ? null : json['username']! as String,
    languageCode: json['language_code'] == null
        ? null
        : json['language_code']! as String,
    isPremium: json['is_premium'] == null ? null : json['is_premium']! as bool,
    addedToAttachmentMenu: json['added_to_attachment_menu'] == null
        ? null
        : json['added_to_attachment_menu']! as bool,
  );

  /// Unique identifier for this user or bot. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// 64-bit integer or double-precision float type is safe for storing this
  /// identifier.
  final int id;

  /// True, if this user is a bot
  final bool isBot;

  /// User's or bot's first name
  final String firstName;

  /// Optional. User's or bot's last name
  final String? lastName;

  /// Optional. User's or bot's username
  final String? username;

  /// Optional. IETF language tag of the user's language
  final String? languageCode;

  /// Optional. True, if this user is a Telegram Premium user
  final bool? isPremium;

  /// Optional. True, if this user added the bot to the attachment menu
  final bool? addedToAttachmentMenu;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'is_bot': isBot,
    'first_name': firstName,
    'last_name': ?lastName,
    'username': ?username,
    'language_code': ?languageCode,
    'is_premium': ?isPremium,
    'added_to_attachment_menu': ?addedToAttachmentMenu,
  };
}

/// This object represents a chat.
final class Chat {
  /// A Chat of its fields.
  const Chat({
    required this.id,
    required this.type,
    this.title,
    this.username,
    this.firstName,
    this.lastName,
    this.isForum,
    this.isDirectMessages,
  });

  /// Reads a Chat from the JSON of the Bot API; unknown fields are ignored.
  factory Chat.fromJson(Map<String, Object?> json) => Chat(
    id: (json['id']! as num).toInt(),
    type: json['type']! as String,
    title: json['title'] == null ? null : json['title']! as String,
    username: json['username'] == null ? null : json['username']! as String,
    firstName: json['first_name'] == null
        ? null
        : json['first_name']! as String,
    lastName: json['last_name'] == null ? null : json['last_name']! as String,
    isForum: json['is_forum'] == null ? null : json['is_forum']! as bool,
    isDirectMessages: json['is_direct_messages'] == null
        ? null
        : json['is_direct_messages']! as bool,
  );

  /// Unique identifier for this chat. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// signed 64-bit integer or double-precision float type is safe for storing
  /// this identifier.
  final int id;

  /// Type of the chat, can be either “private”, “group”, “supergroup” or
  /// “channel”
  final String type;

  /// Optional. Title, for supergroups, channels and group chats
  final String? title;

  /// Optional. Username, for private chats, supergroups and channels if
  /// available
  final String? username;

  /// Optional. First name of the other party in a private chat
  final String? firstName;

  /// Optional. Last name of the other party in a private chat
  final String? lastName;

  /// Optional. True, if the supergroup chat is a forum (has topics enabled)
  final bool? isForum;

  /// Optional. True, if the chat is the direct messages chat of a channel
  final bool? isDirectMessages;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'title': ?title,
    'username': ?username,
    'first_name': ?firstName,
    'last_name': ?lastName,
    'is_forum': ?isForum,
    'is_direct_messages': ?isDirectMessages,
  };
}

/// This object contains full information about a chat.
final class ChatFullInfo {
  /// A ChatFullInfo of its fields.
  const ChatFullInfo({
    required this.id,
    required this.type,
    required this.accentColorId,
    required this.maxReactionCount,
    required this.acceptedGiftTypes,
    this.title,
    this.username,
    this.firstName,
    this.lastName,
    this.isForum,
    this.isDirectMessages,
    this.photo,
    this.activeUsernames,
    this.birthdate,
    this.businessIntro,
    this.businessLocation,
    this.businessOpeningHours,
    this.personalChat,
    this.parentChat,
    this.availableReactions,
    this.backgroundCustomEmojiId,
    this.profileAccentColorId,
    this.profileBackgroundCustomEmojiId,
    this.emojiStatusCustomEmojiId,
    this.emojiStatusExpirationDate,
    this.bio,
    this.hasPrivateForwards,
    this.hasRestrictedVoiceAndVideoMessages,
    this.joinToSendMessages,
    this.joinByRequest,
    this.description,
    this.inviteLink,
    this.pinnedMessage,
    this.permissions,
    this.canSendPaidMedia,
    this.slowModeDelay,
    this.unrestrictBoostCount,
    this.messageAutoDeleteTime,
    this.hasAggressiveAntiSpamEnabled,
    this.hasHiddenMembers,
    this.hasProtectedContent,
    this.hasVisibleHistory,
    this.stickerSetName,
    this.canSetStickerSet,
    this.customEmojiStickerSetName,
    this.linkedChatId,
    this.location,
    this.rating,
    this.firstProfileAudio,
    this.uniqueGiftColors,
    this.paidMessageStarCount,
    this.guardBot,
    this.community,
    this.tonWalletCard,
    this.shareTheme,
  });

  /// Reads a ChatFullInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatFullInfo.fromJson(Map<String, Object?> json) => ChatFullInfo(
    id: (json['id']! as num).toInt(),
    type: json['type']! as String,
    title: json['title'] == null ? null : json['title']! as String,
    username: json['username'] == null ? null : json['username']! as String,
    firstName: json['first_name'] == null
        ? null
        : json['first_name']! as String,
    lastName: json['last_name'] == null ? null : json['last_name']! as String,
    isForum: json['is_forum'] == null ? null : json['is_forum']! as bool,
    isDirectMessages: json['is_direct_messages'] == null
        ? null
        : json['is_direct_messages']! as bool,
    accentColorId: (json['accent_color_id']! as num).toInt(),
    maxReactionCount: (json['max_reaction_count']! as num).toInt(),
    photo: json['photo'] == null
        ? null
        : ChatPhoto.fromJson(json['photo']! as Map<String, Object?>),
    activeUsernames: json['active_usernames'] == null
        ? null
        : [
            for (final e in json['active_usernames']! as List<Object?>)
              e! as String,
          ],
    birthdate: json['birthdate'] == null
        ? null
        : Birthdate.fromJson(json['birthdate']! as Map<String, Object?>),
    businessIntro: json['business_intro'] == null
        ? null
        : BusinessIntro.fromJson(
            json['business_intro']! as Map<String, Object?>,
          ),
    businessLocation: json['business_location'] == null
        ? null
        : BusinessLocation.fromJson(
            json['business_location']! as Map<String, Object?>,
          ),
    businessOpeningHours: json['business_opening_hours'] == null
        ? null
        : BusinessOpeningHours.fromJson(
            json['business_opening_hours']! as Map<String, Object?>,
          ),
    personalChat: json['personal_chat'] == null
        ? null
        : Chat.fromJson(json['personal_chat']! as Map<String, Object?>),
    parentChat: json['parent_chat'] == null
        ? null
        : Chat.fromJson(json['parent_chat']! as Map<String, Object?>),
    availableReactions: json['available_reactions'] == null
        ? null
        : [
            for (final e in json['available_reactions']! as List<Object?>)
              ReactionType.fromJson(e! as Map<String, Object?>),
          ],
    backgroundCustomEmojiId: json['background_custom_emoji_id'] == null
        ? null
        : json['background_custom_emoji_id']! as String,
    profileAccentColorId: json['profile_accent_color_id'] == null
        ? null
        : (json['profile_accent_color_id']! as num).toInt(),
    profileBackgroundCustomEmojiId:
        json['profile_background_custom_emoji_id'] == null
        ? null
        : json['profile_background_custom_emoji_id']! as String,
    emojiStatusCustomEmojiId: json['emoji_status_custom_emoji_id'] == null
        ? null
        : json['emoji_status_custom_emoji_id']! as String,
    emojiStatusExpirationDate: json['emoji_status_expiration_date'] == null
        ? null
        : (json['emoji_status_expiration_date']! as num).toInt(),
    bio: json['bio'] == null ? null : json['bio']! as String,
    hasPrivateForwards: json['has_private_forwards'] == null
        ? null
        : json['has_private_forwards']! as bool,
    hasRestrictedVoiceAndVideoMessages:
        json['has_restricted_voice_and_video_messages'] == null
        ? null
        : json['has_restricted_voice_and_video_messages']! as bool,
    joinToSendMessages: json['join_to_send_messages'] == null
        ? null
        : json['join_to_send_messages']! as bool,
    joinByRequest: json['join_by_request'] == null
        ? null
        : json['join_by_request']! as bool,
    description: json['description'] == null
        ? null
        : json['description']! as String,
    inviteLink: json['invite_link'] == null
        ? null
        : json['invite_link']! as String,
    pinnedMessage: json['pinned_message'] == null
        ? null
        : Message.fromJson(json['pinned_message']! as Map<String, Object?>),
    permissions: json['permissions'] == null
        ? null
        : ChatPermissions.fromJson(
            json['permissions']! as Map<String, Object?>,
          ),
    acceptedGiftTypes: AcceptedGiftTypes.fromJson(
      json['accepted_gift_types']! as Map<String, Object?>,
    ),
    canSendPaidMedia: json['can_send_paid_media'] == null
        ? null
        : json['can_send_paid_media']! as bool,
    slowModeDelay: json['slow_mode_delay'] == null
        ? null
        : (json['slow_mode_delay']! as num).toInt(),
    unrestrictBoostCount: json['unrestrict_boost_count'] == null
        ? null
        : (json['unrestrict_boost_count']! as num).toInt(),
    messageAutoDeleteTime: json['message_auto_delete_time'] == null
        ? null
        : (json['message_auto_delete_time']! as num).toInt(),
    hasAggressiveAntiSpamEnabled:
        json['has_aggressive_anti_spam_enabled'] == null
        ? null
        : json['has_aggressive_anti_spam_enabled']! as bool,
    hasHiddenMembers: json['has_hidden_members'] == null
        ? null
        : json['has_hidden_members']! as bool,
    hasProtectedContent: json['has_protected_content'] == null
        ? null
        : json['has_protected_content']! as bool,
    hasVisibleHistory: json['has_visible_history'] == null
        ? null
        : json['has_visible_history']! as bool,
    stickerSetName: json['sticker_set_name'] == null
        ? null
        : json['sticker_set_name']! as String,
    canSetStickerSet: json['can_set_sticker_set'] == null
        ? null
        : json['can_set_sticker_set']! as bool,
    customEmojiStickerSetName: json['custom_emoji_sticker_set_name'] == null
        ? null
        : json['custom_emoji_sticker_set_name']! as String,
    linkedChatId: json['linked_chat_id'] == null
        ? null
        : (json['linked_chat_id']! as num).toInt(),
    location: json['location'] == null
        ? null
        : ChatLocation.fromJson(json['location']! as Map<String, Object?>),
    rating: json['rating'] == null
        ? null
        : UserRating.fromJson(json['rating']! as Map<String, Object?>),
    firstProfileAudio: json['first_profile_audio'] == null
        ? null
        : Audio.fromJson(json['first_profile_audio']! as Map<String, Object?>),
    uniqueGiftColors: json['unique_gift_colors'] == null
        ? null
        : UniqueGiftColors.fromJson(
            json['unique_gift_colors']! as Map<String, Object?>,
          ),
    paidMessageStarCount: json['paid_message_star_count'] == null
        ? null
        : (json['paid_message_star_count']! as num).toInt(),
    guardBot: json['guard_bot'] == null
        ? null
        : User.fromJson(json['guard_bot']! as Map<String, Object?>),
    community: json['community'] == null
        ? null
        : Community.fromJson(json['community']! as Map<String, Object?>),
    tonWalletCard: json['ton_wallet_card'] == null
        ? null
        : TonWalletCard.fromJson(
            json['ton_wallet_card']! as Map<String, Object?>,
          ),
    shareTheme: json['share_theme'] == null
        ? null
        : ChatShareTheme.fromJson(json['share_theme']! as Map<String, Object?>),
  );

  /// Unique identifier for this chat. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// signed 64-bit integer or double-precision float type is safe for storing
  /// this identifier.
  final int id;

  /// Type of the chat, can be either “private”, “group”, “supergroup” or
  /// “channel”
  final String type;

  /// Optional. Title, for supergroups, channels and group chats
  final String? title;

  /// Optional. Username, for private chats, supergroups and channels if
  /// available
  final String? username;

  /// Optional. First name of the other party in a private chat
  final String? firstName;

  /// Optional. Last name of the other party in a private chat
  final String? lastName;

  /// Optional. True, if the supergroup chat is a forum (has topics enabled)
  final bool? isForum;

  /// Optional. True, if the chat is the direct messages chat of a channel
  final bool? isDirectMessages;

  /// Identifier of the accent color for the chat name and backgrounds of the
  /// chat photo, reply header, and link preview. See accent colors for more
  /// details.
  final int accentColorId;

  /// The maximum number of reactions that can be set on a message in the chat
  final int maxReactionCount;

  /// Optional. Chat photo
  final ChatPhoto? photo;

  /// Optional. If non-empty, the list of all active chat usernames; for private
  /// chats, supergroups and channels
  final List<String>? activeUsernames;

  /// Optional. For private chats, the date of birth of the user
  final Birthdate? birthdate;

  /// Optional. For private chats with business accounts, the intro of the
  /// business
  final BusinessIntro? businessIntro;

  /// Optional. For private chats with business accounts, the location of the
  /// business
  final BusinessLocation? businessLocation;

  /// Optional. For private chats with business accounts, the opening hours of
  /// the business
  final BusinessOpeningHours? businessOpeningHours;

  /// Optional. For private chats, the personal channel of the user
  final Chat? personalChat;

  /// Optional. Information about the corresponding channel chat; for direct
  /// messages chats only
  final Chat? parentChat;

  /// Optional. List of available reactions allowed in the chat. If omitted,
  /// then all emoji reactions are allowed.
  final List<ReactionType>? availableReactions;

  /// Optional. Custom emoji identifier of the emoji chosen by the chat for the
  /// reply header and link preview background
  final String? backgroundCustomEmojiId;

  /// Optional. Identifier of the accent color for the chat's profile
  /// background. See profile accent colors for more details.
  final int? profileAccentColorId;

  /// Optional. Custom emoji identifier of the emoji chosen by the chat for its
  /// profile background
  final String? profileBackgroundCustomEmojiId;

  /// Optional. Custom emoji identifier of the emoji status of the chat or the
  /// other party in a private chat
  final String? emojiStatusCustomEmojiId;

  /// Optional. Expiration date of the emoji status of the chat or the other
  /// party in a private chat, in Unix time, if any
  final int? emojiStatusExpirationDate;

  /// Optional. Bio of the other party in a private chat
  final String? bio;

  /// Optional. True, if the privacy settings of the other party in the private
  /// chat allow using tg://user?id=&lt;user_id&gt; links only in chats with the
  /// user
  final bool? hasPrivateForwards;

  /// Optional. True, if the privacy settings of the other party restrict
  /// sending voice and video note messages in the private chat
  final bool? hasRestrictedVoiceAndVideoMessages;

  /// Optional. True, if users need to join the supergroup before they can send
  /// messages
  final bool? joinToSendMessages;

  /// Optional. True, if all users directly joining the supergroup without using
  /// an invite link need to be approved by supergroup administrators
  final bool? joinByRequest;

  /// Optional. Description, for groups, supergroups and channel chats
  final String? description;

  /// Optional. Primary invite link, for groups, supergroups and channel chats
  final String? inviteLink;

  /// Optional. The most recent pinned message (by sending date)
  final Message? pinnedMessage;

  /// Optional. Default chat member permissions, for groups and supergroups
  final ChatPermissions? permissions;

  /// Information about types of gifts that are accepted by the chat or by the
  /// corresponding user for private chats
  final AcceptedGiftTypes acceptedGiftTypes;

  /// Optional. True, if paid media messages can be sent or forwarded to the
  /// channel chat. The field is available only for channel chats.
  final bool? canSendPaidMedia;

  /// Optional. For supergroups, the minimum allowed delay between consecutive
  /// messages sent by each unprivileged user; in seconds
  final int? slowModeDelay;

  /// Optional. For supergroups, the minimum number of boosts that a
  /// non-administrator user needs to add in order to ignore slow mode and chat
  /// permissions
  final int? unrestrictBoostCount;

  /// Optional. The time after which all messages sent to the chat will be
  /// automatically deleted; in seconds
  final int? messageAutoDeleteTime;

  /// Optional. True, if aggressive anti-spam checks are enabled in the
  /// supergroup. The field is only available to chat administrators.
  final bool? hasAggressiveAntiSpamEnabled;

  /// Optional. True, if non-administrators can only get the list of bots and
  /// administrators in the chat
  final bool? hasHiddenMembers;

  /// Optional. True, if messages from the chat can't be forwarded to other
  /// chats
  final bool? hasProtectedContent;

  /// Optional. True, if new chat members will have access to old messages;
  /// available only to chat administrators
  final bool? hasVisibleHistory;

  /// Optional. For supergroups, name of the group sticker set
  final String? stickerSetName;

  /// Optional. True, if the bot can change the group sticker set
  final bool? canSetStickerSet;

  /// Optional. For supergroups, the name of the group's custom emoji sticker
  /// set. Custom emoji from this set can be used by all users and bots in the
  /// group.
  final String? customEmojiStickerSetName;

  /// Optional. Unique identifier for the linked chat, i.e. the discussion group
  /// identifier for a channel and vice versa; for supergroups and channel
  /// chats. This identifier may be greater than 32 bits and some programming
  /// languages may have difficulty/silent defects in interpreting it. But it is
  /// smaller than 52 bits, so a signed 64-bit integer or double-precision float
  /// type is safe for storing this identifier.
  final int? linkedChatId;

  /// Optional. For supergroups, the location to which the supergroup is
  /// connected
  final ChatLocation? location;

  /// Optional. For private chats, the rating of the user if any
  final UserRating? rating;

  /// Optional. For private chats, the first audio added to the profile of the
  /// user
  final Audio? firstProfileAudio;

  /// Optional. The color scheme based on a unique gift that must be used for
  /// the chat's name, message replies and link previews
  final UniqueGiftColors? uniqueGiftColors;

  /// Optional. The number of Telegram Stars a general user has to pay to send a
  /// message to the chat
  final int? paidMessageStarCount;

  /// Optional. The bot that processes join request queries in the chat. The
  /// field is only available to chat administrators.
  final User? guardBot;

  /// Optional. The Community to which the chat belongs
  final Community? community;

  /// Optional. For private chats, the TON wallet card of the user, which is
  /// shown on their profile page
  final TonWalletCard? tonWalletCard;

  /// Optional. For private chats, supergroups and channels, the theme of the
  /// screen for sharing a link to the user or the chat; omitted if the default
  /// theme is used
  final ChatShareTheme? shareTheme;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'title': ?title,
    'username': ?username,
    'first_name': ?firstName,
    'last_name': ?lastName,
    'is_forum': ?isForum,
    'is_direct_messages': ?isDirectMessages,
    'accent_color_id': accentColorId,
    'max_reaction_count': maxReactionCount,
    'photo': ?photo?.toJson(),
    'active_usernames': ?activeUsernames,
    'birthdate': ?birthdate?.toJson(),
    'business_intro': ?businessIntro?.toJson(),
    'business_location': ?businessLocation?.toJson(),
    'business_opening_hours': ?businessOpeningHours?.toJson(),
    'personal_chat': ?personalChat?.toJson(),
    'parent_chat': ?parentChat?.toJson(),
    if (availableReactions case final availableReactions?)
      'available_reactions': [for (final e in availableReactions) e.toJson()],
    'background_custom_emoji_id': ?backgroundCustomEmojiId,
    'profile_accent_color_id': ?profileAccentColorId,
    'profile_background_custom_emoji_id': ?profileBackgroundCustomEmojiId,
    'emoji_status_custom_emoji_id': ?emojiStatusCustomEmojiId,
    'emoji_status_expiration_date': ?emojiStatusExpirationDate,
    'bio': ?bio,
    'has_private_forwards': ?hasPrivateForwards,
    'has_restricted_voice_and_video_messages':
        ?hasRestrictedVoiceAndVideoMessages,
    'join_to_send_messages': ?joinToSendMessages,
    'join_by_request': ?joinByRequest,
    'description': ?description,
    'invite_link': ?inviteLink,
    'pinned_message': ?pinnedMessage?.toJson(),
    'permissions': ?permissions?.toJson(),
    'accepted_gift_types': acceptedGiftTypes.toJson(),
    'can_send_paid_media': ?canSendPaidMedia,
    'slow_mode_delay': ?slowModeDelay,
    'unrestrict_boost_count': ?unrestrictBoostCount,
    'message_auto_delete_time': ?messageAutoDeleteTime,
    'has_aggressive_anti_spam_enabled': ?hasAggressiveAntiSpamEnabled,
    'has_hidden_members': ?hasHiddenMembers,
    'has_protected_content': ?hasProtectedContent,
    'has_visible_history': ?hasVisibleHistory,
    'sticker_set_name': ?stickerSetName,
    'can_set_sticker_set': ?canSetStickerSet,
    'custom_emoji_sticker_set_name': ?customEmojiStickerSetName,
    'linked_chat_id': ?linkedChatId,
    'location': ?location?.toJson(),
    'rating': ?rating?.toJson(),
    'first_profile_audio': ?firstProfileAudio?.toJson(),
    'unique_gift_colors': ?uniqueGiftColors?.toJson(),
    'paid_message_star_count': ?paidMessageStarCount,
    'guard_bot': ?guardBot?.toJson(),
    'community': ?community?.toJson(),
    'ton_wallet_card': ?tonWalletCard?.toJson(),
    'share_theme': ?shareTheme?.toJson(),
  };
}

/// This object represents a message.
final class Message implements MaybeInaccessibleMessage {
  /// A Message of its fields.
  const Message({
    required this.messageId,
    required this.date,
    required this.chat,
    this.messageThreadId,
    this.directMessagesTopic,
    this.from,
    this.senderChat,
    this.senderBoostCount,
    this.senderBusinessBot,
    this.senderTag,
    this.receiverUser,
    this.ephemeralMessageId,
    this.guestQueryId,
    this.businessConnectionId,
    this.forwardOrigin,
    this.isTopicMessage,
    this.isAutomaticForward,
    this.replyToMessage,
    this.externalReply,
    this.quote,
    this.replyToStory,
    this.replyToChecklistTaskId,
    this.replyToPollOptionId,
    this.viaBot,
    this.guestBotCallerUser,
    this.guestBotCallerChat,
    this.editDate,
    this.hasProtectedContent,
    this.isFromOffline,
    this.isPaidPost,
    this.mediaGroupId,
    this.authorSignature,
    this.paidStarCount,
    this.text,
    this.entities,
    this.linkPreviewOptions,
    this.suggestedPostInfo,
    this.effectId,
    this.richMessage,
    this.animation,
    this.audio,
    this.document,
    this.livePhoto,
    this.paidMedia,
    this.photo,
    this.sticker,
    this.story,
    this.video,
    this.videoNote,
    this.voice,
    this.widget,
    this.caption,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasMediaSpoiler,
    this.checklist,
    this.contact,
    this.dice,
    this.game,
    this.poll,
    this.venue,
    this.location,
    this.newChatMembers,
    this.leftChatMember,
    this.chatOwnerLeft,
    this.chatOwnerChanged,
    this.newChatTitle,
    this.newChatPhoto,
    this.deleteChatPhoto,
    this.groupChatCreated,
    this.supergroupChatCreated,
    this.channelChatCreated,
    this.messageAutoDeleteTimerChanged,
    this.migrateToChatId,
    this.migrateFromChatId,
    this.pinnedMessage,
    this.invoice,
    this.successfulPayment,
    this.refundedPayment,
    this.usersShared,
    this.chatShared,
    this.gift,
    this.uniqueGift,
    this.giftUpgradeSent,
    this.connectedWebsite,
    this.writeAccessAllowed,
    this.passportData,
    this.proximityAlertTriggered,
    this.boostAdded,
    this.chatBackgroundSet,
    this.checklistTasksDone,
    this.checklistTasksAdded,
    this.communityChatAdded,
    this.communityChatJoined,
    this.communityChatRemoved,
    this.directMessagePriceChanged,
    this.forumTopicCreated,
    this.forumTopicEdited,
    this.forumTopicClosed,
    this.forumTopicReopened,
    this.generalForumTopicHidden,
    this.generalForumTopicUnhidden,
    this.giveawayCreated,
    this.giveaway,
    this.giveawayWinners,
    this.giveawayCompleted,
    this.managedBotCreated,
    this.paidMessagePriceChanged,
    this.paidMessagesWaived,
    this.pollOptionAdded,
    this.pollOptionDeleted,
    this.suggestedPostApproved,
    this.suggestedPostApprovalFailed,
    this.suggestedPostDeclined,
    this.suggestedPostPaid,
    this.suggestedPostRefunded,
    this.tonWalletTransfer,
    this.videoChatScheduled,
    this.videoChatStarted,
    this.videoChatEnded,
    this.videoChatParticipantsInvited,
    this.webAppData,
    this.replyMarkup,
  });

  /// Reads a Message from the JSON of the Bot API; unknown fields are ignored.
  factory Message.fromJson(Map<String, Object?> json) => Message(
    messageId: (json['message_id']! as num).toInt(),
    messageThreadId: json['message_thread_id'] == null
        ? null
        : (json['message_thread_id']! as num).toInt(),
    directMessagesTopic: json['direct_messages_topic'] == null
        ? null
        : DirectMessagesTopic.fromJson(
            json['direct_messages_topic']! as Map<String, Object?>,
          ),
    from: json['from'] == null
        ? null
        : User.fromJson(json['from']! as Map<String, Object?>),
    senderChat: json['sender_chat'] == null
        ? null
        : Chat.fromJson(json['sender_chat']! as Map<String, Object?>),
    senderBoostCount: json['sender_boost_count'] == null
        ? null
        : (json['sender_boost_count']! as num).toInt(),
    senderBusinessBot: json['sender_business_bot'] == null
        ? null
        : User.fromJson(json['sender_business_bot']! as Map<String, Object?>),
    senderTag: json['sender_tag'] == null
        ? null
        : json['sender_tag']! as String,
    receiverUser: json['receiver_user'] == null
        ? null
        : User.fromJson(json['receiver_user']! as Map<String, Object?>),
    ephemeralMessageId: json['ephemeral_message_id'] == null
        ? null
        : (json['ephemeral_message_id']! as num).toInt(),
    date: (json['date']! as num).toInt(),
    guestQueryId: json['guest_query_id'] == null
        ? null
        : json['guest_query_id']! as String,
    businessConnectionId: json['business_connection_id'] == null
        ? null
        : json['business_connection_id']! as String,
    chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
    forwardOrigin: json['forward_origin'] == null
        ? null
        : MessageOrigin.fromJson(
            json['forward_origin']! as Map<String, Object?>,
          ),
    isTopicMessage: json['is_topic_message'] == null
        ? null
        : json['is_topic_message']! as bool,
    isAutomaticForward: json['is_automatic_forward'] == null
        ? null
        : json['is_automatic_forward']! as bool,
    replyToMessage: json['reply_to_message'] == null
        ? null
        : Message.fromJson(json['reply_to_message']! as Map<String, Object?>),
    externalReply: json['external_reply'] == null
        ? null
        : ExternalReplyInfo.fromJson(
            json['external_reply']! as Map<String, Object?>,
          ),
    quote: json['quote'] == null
        ? null
        : TextQuote.fromJson(json['quote']! as Map<String, Object?>),
    replyToStory: json['reply_to_story'] == null
        ? null
        : Story.fromJson(json['reply_to_story']! as Map<String, Object?>),
    replyToChecklistTaskId: json['reply_to_checklist_task_id'] == null
        ? null
        : (json['reply_to_checklist_task_id']! as num).toInt(),
    replyToPollOptionId: json['reply_to_poll_option_id'] == null
        ? null
        : json['reply_to_poll_option_id']! as String,
    viaBot: json['via_bot'] == null
        ? null
        : User.fromJson(json['via_bot']! as Map<String, Object?>),
    guestBotCallerUser: json['guest_bot_caller_user'] == null
        ? null
        : User.fromJson(json['guest_bot_caller_user']! as Map<String, Object?>),
    guestBotCallerChat: json['guest_bot_caller_chat'] == null
        ? null
        : Chat.fromJson(json['guest_bot_caller_chat']! as Map<String, Object?>),
    editDate: json['edit_date'] == null
        ? null
        : (json['edit_date']! as num).toInt(),
    hasProtectedContent: json['has_protected_content'] == null
        ? null
        : json['has_protected_content']! as bool,
    isFromOffline: json['is_from_offline'] == null
        ? null
        : json['is_from_offline']! as bool,
    isPaidPost: json['is_paid_post'] == null
        ? null
        : json['is_paid_post']! as bool,
    mediaGroupId: json['media_group_id'] == null
        ? null
        : json['media_group_id']! as String,
    authorSignature: json['author_signature'] == null
        ? null
        : json['author_signature']! as String,
    paidStarCount: json['paid_star_count'] == null
        ? null
        : (json['paid_star_count']! as num).toInt(),
    text: json['text'] == null ? null : json['text']! as String,
    entities: json['entities'] == null
        ? null
        : [
            for (final e in json['entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    linkPreviewOptions: json['link_preview_options'] == null
        ? null
        : LinkPreviewOptions.fromJson(
            json['link_preview_options']! as Map<String, Object?>,
          ),
    suggestedPostInfo: json['suggested_post_info'] == null
        ? null
        : SuggestedPostInfo.fromJson(
            json['suggested_post_info']! as Map<String, Object?>,
          ),
    effectId: json['effect_id'] == null ? null : json['effect_id']! as String,
    richMessage: json['rich_message'] == null
        ? null
        : RichMessage.fromJson(json['rich_message']! as Map<String, Object?>),
    animation: json['animation'] == null
        ? null
        : Animation.fromJson(json['animation']! as Map<String, Object?>),
    audio: json['audio'] == null
        ? null
        : Audio.fromJson(json['audio']! as Map<String, Object?>),
    document: json['document'] == null
        ? null
        : Document.fromJson(json['document']! as Map<String, Object?>),
    livePhoto: json['live_photo'] == null
        ? null
        : LivePhoto.fromJson(json['live_photo']! as Map<String, Object?>),
    paidMedia: json['paid_media'] == null
        ? null
        : PaidMediaInfo.fromJson(json['paid_media']! as Map<String, Object?>),
    photo: json['photo'] == null
        ? null
        : [
            for (final e in json['photo']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
    sticker: json['sticker'] == null
        ? null
        : Sticker.fromJson(json['sticker']! as Map<String, Object?>),
    story: json['story'] == null
        ? null
        : Story.fromJson(json['story']! as Map<String, Object?>),
    video: json['video'] == null
        ? null
        : Video.fromJson(json['video']! as Map<String, Object?>),
    videoNote: json['video_note'] == null
        ? null
        : VideoNote.fromJson(json['video_note']! as Map<String, Object?>),
    voice: json['voice'] == null
        ? null
        : Voice.fromJson(json['voice']! as Map<String, Object?>),
    widget: json['widget'] == null
        ? null
        : Widget.fromJson(json['widget']! as Map<String, Object?>),
    caption: json['caption'] == null ? null : json['caption']! as String,
    captionEntities: json['caption_entities'] == null
        ? null
        : [
            for (final e in json['caption_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    showCaptionAboveMedia: json['show_caption_above_media'] == null
        ? null
        : json['show_caption_above_media']! as bool,
    hasMediaSpoiler: json['has_media_spoiler'] == null
        ? null
        : json['has_media_spoiler']! as bool,
    checklist: json['checklist'] == null
        ? null
        : Checklist.fromJson(json['checklist']! as Map<String, Object?>),
    contact: json['contact'] == null
        ? null
        : Contact.fromJson(json['contact']! as Map<String, Object?>),
    dice: json['dice'] == null
        ? null
        : Dice.fromJson(json['dice']! as Map<String, Object?>),
    game: json['game'] == null
        ? null
        : Game.fromJson(json['game']! as Map<String, Object?>),
    poll: json['poll'] == null
        ? null
        : Poll.fromJson(json['poll']! as Map<String, Object?>),
    venue: json['venue'] == null
        ? null
        : Venue.fromJson(json['venue']! as Map<String, Object?>),
    location: json['location'] == null
        ? null
        : Location.fromJson(json['location']! as Map<String, Object?>),
    newChatMembers: json['new_chat_members'] == null
        ? null
        : [
            for (final e in json['new_chat_members']! as List<Object?>)
              User.fromJson(e! as Map<String, Object?>),
          ],
    leftChatMember: json['left_chat_member'] == null
        ? null
        : User.fromJson(json['left_chat_member']! as Map<String, Object?>),
    chatOwnerLeft: json['chat_owner_left'] == null
        ? null
        : ChatOwnerLeft.fromJson(
            json['chat_owner_left']! as Map<String, Object?>,
          ),
    chatOwnerChanged: json['chat_owner_changed'] == null
        ? null
        : ChatOwnerChanged.fromJson(
            json['chat_owner_changed']! as Map<String, Object?>,
          ),
    newChatTitle: json['new_chat_title'] == null
        ? null
        : json['new_chat_title']! as String,
    newChatPhoto: json['new_chat_photo'] == null
        ? null
        : [
            for (final e in json['new_chat_photo']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
    deleteChatPhoto: json['delete_chat_photo'] == null
        ? null
        : json['delete_chat_photo']! as bool,
    groupChatCreated: json['group_chat_created'] == null
        ? null
        : json['group_chat_created']! as bool,
    supergroupChatCreated: json['supergroup_chat_created'] == null
        ? null
        : json['supergroup_chat_created']! as bool,
    channelChatCreated: json['channel_chat_created'] == null
        ? null
        : json['channel_chat_created']! as bool,
    messageAutoDeleteTimerChanged:
        json['message_auto_delete_timer_changed'] == null
        ? null
        : MessageAutoDeleteTimerChanged.fromJson(
            json['message_auto_delete_timer_changed']! as Map<String, Object?>,
          ),
    migrateToChatId: json['migrate_to_chat_id'] == null
        ? null
        : (json['migrate_to_chat_id']! as num).toInt(),
    migrateFromChatId: json['migrate_from_chat_id'] == null
        ? null
        : (json['migrate_from_chat_id']! as num).toInt(),
    pinnedMessage: json['pinned_message'] == null
        ? null
        : MaybeInaccessibleMessage.fromJson(
            json['pinned_message']! as Map<String, Object?>,
          ),
    invoice: json['invoice'] == null
        ? null
        : Invoice.fromJson(json['invoice']! as Map<String, Object?>),
    successfulPayment: json['successful_payment'] == null
        ? null
        : SuccessfulPayment.fromJson(
            json['successful_payment']! as Map<String, Object?>,
          ),
    refundedPayment: json['refunded_payment'] == null
        ? null
        : RefundedPayment.fromJson(
            json['refunded_payment']! as Map<String, Object?>,
          ),
    usersShared: json['users_shared'] == null
        ? null
        : UsersShared.fromJson(json['users_shared']! as Map<String, Object?>),
    chatShared: json['chat_shared'] == null
        ? null
        : ChatShared.fromJson(json['chat_shared']! as Map<String, Object?>),
    gift: json['gift'] == null
        ? null
        : GiftInfo.fromJson(json['gift']! as Map<String, Object?>),
    uniqueGift: json['unique_gift'] == null
        ? null
        : UniqueGiftInfo.fromJson(json['unique_gift']! as Map<String, Object?>),
    giftUpgradeSent: json['gift_upgrade_sent'] == null
        ? null
        : GiftInfo.fromJson(json['gift_upgrade_sent']! as Map<String, Object?>),
    connectedWebsite: json['connected_website'] == null
        ? null
        : json['connected_website']! as String,
    writeAccessAllowed: json['write_access_allowed'] == null
        ? null
        : WriteAccessAllowed.fromJson(
            json['write_access_allowed']! as Map<String, Object?>,
          ),
    passportData: json['passport_data'] == null
        ? null
        : PassportData.fromJson(json['passport_data']! as Map<String, Object?>),
    proximityAlertTriggered: json['proximity_alert_triggered'] == null
        ? null
        : ProximityAlertTriggered.fromJson(
            json['proximity_alert_triggered']! as Map<String, Object?>,
          ),
    boostAdded: json['boost_added'] == null
        ? null
        : ChatBoostAdded.fromJson(json['boost_added']! as Map<String, Object?>),
    chatBackgroundSet: json['chat_background_set'] == null
        ? null
        : ChatBackground.fromJson(
            json['chat_background_set']! as Map<String, Object?>,
          ),
    checklistTasksDone: json['checklist_tasks_done'] == null
        ? null
        : ChecklistTasksDone.fromJson(
            json['checklist_tasks_done']! as Map<String, Object?>,
          ),
    checklistTasksAdded: json['checklist_tasks_added'] == null
        ? null
        : ChecklistTasksAdded.fromJson(
            json['checklist_tasks_added']! as Map<String, Object?>,
          ),
    communityChatAdded: json['community_chat_added'] == null
        ? null
        : CommunityChatAdded.fromJson(
            json['community_chat_added']! as Map<String, Object?>,
          ),
    communityChatJoined: json['community_chat_joined'] == null
        ? null
        : CommunityChatJoined.fromJson(
            json['community_chat_joined']! as Map<String, Object?>,
          ),
    communityChatRemoved: json['community_chat_removed'] == null
        ? null
        : CommunityChatRemoved.fromJson(
            json['community_chat_removed']! as Map<String, Object?>,
          ),
    directMessagePriceChanged: json['direct_message_price_changed'] == null
        ? null
        : DirectMessagePriceChanged.fromJson(
            json['direct_message_price_changed']! as Map<String, Object?>,
          ),
    forumTopicCreated: json['forum_topic_created'] == null
        ? null
        : ForumTopicCreated.fromJson(
            json['forum_topic_created']! as Map<String, Object?>,
          ),
    forumTopicEdited: json['forum_topic_edited'] == null
        ? null
        : ForumTopicEdited.fromJson(
            json['forum_topic_edited']! as Map<String, Object?>,
          ),
    forumTopicClosed: json['forum_topic_closed'] == null
        ? null
        : ForumTopicClosed.fromJson(
            json['forum_topic_closed']! as Map<String, Object?>,
          ),
    forumTopicReopened: json['forum_topic_reopened'] == null
        ? null
        : ForumTopicReopened.fromJson(
            json['forum_topic_reopened']! as Map<String, Object?>,
          ),
    generalForumTopicHidden: json['general_forum_topic_hidden'] == null
        ? null
        : GeneralForumTopicHidden.fromJson(
            json['general_forum_topic_hidden']! as Map<String, Object?>,
          ),
    generalForumTopicUnhidden: json['general_forum_topic_unhidden'] == null
        ? null
        : GeneralForumTopicUnhidden.fromJson(
            json['general_forum_topic_unhidden']! as Map<String, Object?>,
          ),
    giveawayCreated: json['giveaway_created'] == null
        ? null
        : GiveawayCreated.fromJson(
            json['giveaway_created']! as Map<String, Object?>,
          ),
    giveaway: json['giveaway'] == null
        ? null
        : Giveaway.fromJson(json['giveaway']! as Map<String, Object?>),
    giveawayWinners: json['giveaway_winners'] == null
        ? null
        : GiveawayWinners.fromJson(
            json['giveaway_winners']! as Map<String, Object?>,
          ),
    giveawayCompleted: json['giveaway_completed'] == null
        ? null
        : GiveawayCompleted.fromJson(
            json['giveaway_completed']! as Map<String, Object?>,
          ),
    managedBotCreated: json['managed_bot_created'] == null
        ? null
        : ManagedBotCreated.fromJson(
            json['managed_bot_created']! as Map<String, Object?>,
          ),
    paidMessagePriceChanged: json['paid_message_price_changed'] == null
        ? null
        : PaidMessagePriceChanged.fromJson(
            json['paid_message_price_changed']! as Map<String, Object?>,
          ),
    paidMessagesWaived: json['paid_messages_waived'] == null
        ? null
        : PaidMessagesWaived.fromJson(
            json['paid_messages_waived']! as Map<String, Object?>,
          ),
    pollOptionAdded: json['poll_option_added'] == null
        ? null
        : PollOptionAdded.fromJson(
            json['poll_option_added']! as Map<String, Object?>,
          ),
    pollOptionDeleted: json['poll_option_deleted'] == null
        ? null
        : PollOptionDeleted.fromJson(
            json['poll_option_deleted']! as Map<String, Object?>,
          ),
    suggestedPostApproved: json['suggested_post_approved'] == null
        ? null
        : SuggestedPostApproved.fromJson(
            json['suggested_post_approved']! as Map<String, Object?>,
          ),
    suggestedPostApprovalFailed: json['suggested_post_approval_failed'] == null
        ? null
        : SuggestedPostApprovalFailed.fromJson(
            json['suggested_post_approval_failed']! as Map<String, Object?>,
          ),
    suggestedPostDeclined: json['suggested_post_declined'] == null
        ? null
        : SuggestedPostDeclined.fromJson(
            json['suggested_post_declined']! as Map<String, Object?>,
          ),
    suggestedPostPaid: json['suggested_post_paid'] == null
        ? null
        : SuggestedPostPaid.fromJson(
            json['suggested_post_paid']! as Map<String, Object?>,
          ),
    suggestedPostRefunded: json['suggested_post_refunded'] == null
        ? null
        : SuggestedPostRefunded.fromJson(
            json['suggested_post_refunded']! as Map<String, Object?>,
          ),
    tonWalletTransfer: json['ton_wallet_transfer'] == null
        ? null
        : TonWalletTransfer.fromJson(
            json['ton_wallet_transfer']! as Map<String, Object?>,
          ),
    videoChatScheduled: json['video_chat_scheduled'] == null
        ? null
        : VideoChatScheduled.fromJson(
            json['video_chat_scheduled']! as Map<String, Object?>,
          ),
    videoChatStarted: json['video_chat_started'] == null
        ? null
        : VideoChatStarted.fromJson(
            json['video_chat_started']! as Map<String, Object?>,
          ),
    videoChatEnded: json['video_chat_ended'] == null
        ? null
        : VideoChatEnded.fromJson(
            json['video_chat_ended']! as Map<String, Object?>,
          ),
    videoChatParticipantsInvited:
        json['video_chat_participants_invited'] == null
        ? null
        : VideoChatParticipantsInvited.fromJson(
            json['video_chat_participants_invited']! as Map<String, Object?>,
          ),
    webAppData: json['web_app_data'] == null
        ? null
        : WebAppData.fromJson(json['web_app_data']! as Map<String, Object?>),
    replyMarkup: json['reply_markup'] == null
        ? null
        : InlineKeyboardMarkup.fromJson(
            json['reply_markup']! as Map<String, Object?>,
          ),
  );

  /// Unique message identifier inside this chat; 0 for ephemeral messages. In
  /// specific instances (e.g., a message containing a video sent to a big
  /// chat), the server might automatically schedule a message instead of
  /// sending it immediately. In such cases, this field will be 0 and the
  /// relevant message will be unusable until it is actually sent.
  final int messageId;

  /// Optional. Unique identifier of a message thread or forum topic to which
  /// the message belongs; for supergroups and private chats only
  final int? messageThreadId;

  /// Optional. Information about the direct messages chat topic that contains
  /// the message
  final DirectMessagesTopic? directMessagesTopic;

  /// Optional. Sender of the message; may be empty for messages sent to
  /// channels. For backward compatibility, if the message was sent on behalf of
  /// a chat, the field contains a fake sender user in non-channel chats.
  final User? from;

  /// Optional. Sender of the message when sent on behalf of a chat. For
  /// example, the supergroup itself for messages sent by its anonymous
  /// administrators or a linked channel for messages automatically forwarded to
  /// the channel's discussion group. For backward compatibility, if the message
  /// was sent on behalf of a chat, the field from contains a fake sender user
  /// in non-channel chats.
  final Chat? senderChat;

  /// Optional. If the sender of the message boosted the chat, the number of
  /// boosts added by the user
  final int? senderBoostCount;

  /// Optional. The bot that actually sent the message on behalf of the business
  /// account. Available only for outgoing messages sent on behalf of the
  /// connected business account.
  final User? senderBusinessBot;

  /// Optional. Tag or custom title of the sender of the message; for
  /// supergroups only
  final String? senderTag;

  /// Optional. For ephemeral messages, the user who received the message
  final User? receiverUser;

  /// Optional. For ephemeral messages, identifier of the ephemeral message
  /// inside this chat. The identifier may be reused for another ephemeral
  /// message after the message is deleted or expires.
  final int? ephemeralMessageId;

  /// Date the message was sent in Unix time. It is always a positive number,
  /// representing a valid date.
  final int date;

  /// Optional. The unique identifier for the guest query. Use this identifier
  /// with the method answerGuestQuery to send a response message. If non-empty,
  /// the message belongs to the chat where the guest bot was summoned, which
  /// may not coincide with other existing bot chats sharing the same
  /// identifier.
  final String? guestQueryId;

  /// Optional. Unique identifier of the business connection from which the
  /// message was received. If non-empty, the message belongs to a chat of the
  /// corresponding business account that is independent from any potential bot
  /// chat which might share the same identifier.
  final String? businessConnectionId;

  /// Chat the message belongs to
  final Chat chat;

  /// Optional. Information about the original message for forwarded messages
  final MessageOrigin? forwardOrigin;

  /// Optional. True, if the message is sent to a topic in a forum supergroup or
  /// a private chat with the bot
  final bool? isTopicMessage;

  /// Optional. True, if the message is a channel post that was automatically
  /// forwarded to the connected discussion group
  final bool? isAutomaticForward;

  /// Optional. For replies in the same chat and message thread, the original
  /// message. Note that the Message object in this field will not contain
  /// further reply_to_message fields even if it itself is a reply. If the
  /// message is a reply to an ephemeral message, then this field may be
  /// omitted.
  final Message? replyToMessage;

  /// Optional. Information about the message that is being replied to, which
  /// may come from another chat or forum topic
  final ExternalReplyInfo? externalReply;

  /// Optional. For replies that quote part of the original message, the quoted
  /// part of the message
  final TextQuote? quote;

  /// Optional. For replies to a story, the original story
  final Story? replyToStory;

  /// Optional. Identifier of the specific checklist task that is being replied
  /// to
  final int? replyToChecklistTaskId;

  /// Optional. Persistent identifier of the specific poll option that is being
  /// replied to
  final String? replyToPollOptionId;

  /// Optional. Bot through which the message was sent
  final User? viaBot;

  /// Optional. For a message sent by a guest bot, this is the user whose
  /// original message triggered the bot's response
  final User? guestBotCallerUser;

  /// Optional. For a message sent by a guest bot, this is the chat whose
  /// original message triggered the bot's response
  final Chat? guestBotCallerChat;

  /// Optional. Date the message was last edited in Unix time
  final int? editDate;

  /// Optional. True, if the message can't be forwarded
  final bool? hasProtectedContent;

  /// Optional. True, if the message was sent by an implicit action, for
  /// example, as an away or a greeting business message, or as a scheduled
  /// message
  final bool? isFromOffline;

  /// Optional. True, if the message is a paid post. Note that such posts must
  /// not be deleted for 24 hours to receive the payment and can't be edited.
  final bool? isPaidPost;

  /// Optional. The unique identifier inside this chat of a media message group
  /// this message belongs to
  final String? mediaGroupId;

  /// Optional. Signature of the post author for messages in channels, or the
  /// custom title of an anonymous group administrator
  final String? authorSignature;

  /// Optional. The number of Telegram Stars that were paid by the sender of the
  /// message to send it
  final int? paidStarCount;

  /// Optional. For text messages, the actual UTF-8 text of the message
  final String? text;

  /// Optional. For text messages, special entities like usernames, URLs, bot
  /// commands, etc. that appear in the text
  final List<MessageEntity>? entities;

  /// Optional. Options used for link preview generation for the message, if it
  /// is a text message and link preview options were changed
  final LinkPreviewOptions? linkPreviewOptions;

  /// Optional. Information about suggested post parameters if the message is a
  /// suggested post in a channel direct messages chat. If the message is an
  /// approved or declined suggested post, then it can't be edited.
  final SuggestedPostInfo? suggestedPostInfo;

  /// Optional. Unique identifier of the message effect added to the message
  final String? effectId;

  /// Optional. Message is a rich formatted message
  final RichMessage? richMessage;

  /// Optional. Message is an animation, information about the animation. For
  /// backward compatibility, when this field is set, the document field will
  /// also be set.
  final Animation? animation;

  /// Optional. Message is an audio file, information about the file
  final Audio? audio;

  /// Optional. Message is a general file, information about the file
  final Document? document;

  /// Optional. Message is a live photo, information about the live photo. For
  /// backward compatibility, when this field is set, the photo field will also
  /// be set.
  final LivePhoto? livePhoto;

  /// Optional. Message contains paid media; information about the paid media
  final PaidMediaInfo? paidMedia;

  /// Optional. Message is a photo, available sizes of the photo
  final List<PhotoSize>? photo;

  /// Optional. Message is a sticker, information about the sticker
  final Sticker? sticker;

  /// Optional. Message is a forwarded story
  final Story? story;

  /// Optional. Message is a video, information about the video
  final Video? video;

  /// Optional. Message is a video note, information about the video message
  final VideoNote? videoNote;

  /// Optional. Message is a voice message, information about the file
  final Voice? voice;

  /// Optional. Message is an HTML widget, information about the widget
  final Widget? widget;

  /// Optional. Caption for the animation, audio, document, live photo, paid
  /// media, photo, video, voice, or widget
  final String? caption;

  /// Optional. For messages with a caption, special entities like usernames,
  /// URLs, bot commands, etc. that appear in the caption
  final List<MessageEntity>? captionEntities;

  /// Optional. True, if the caption must be shown above the message media or
  /// the widget
  final bool? showCaptionAboveMedia;

  /// Optional. True, if the message media is covered by a spoiler animation
  final bool? hasMediaSpoiler;

  /// Optional. Message is a checklist
  final Checklist? checklist;

  /// Optional. Message is a shared contact, information about the contact
  final Contact? contact;

  /// Optional. Message is a dice with random value
  final Dice? dice;

  /// Optional. Message is a game, information about the game. More about games
  /// »
  final Game? game;

  /// Optional. Message is a native poll, information about the poll
  final Poll? poll;

  /// Optional. Message is a venue, information about the venue. For backward
  /// compatibility, when this field is set, the location field will also be
  /// set.
  final Venue? venue;

  /// Optional. Message is a shared location, information about the location
  final Location? location;

  /// Optional. New members that were added to the group or supergroup and
  /// information about them (the bot itself may be one of these members)
  final List<User>? newChatMembers;

  /// Optional. A member was removed from the group, information about them
  /// (this member may be the bot itself)
  final User? leftChatMember;

  /// Optional. Service message: chat owner has left
  final ChatOwnerLeft? chatOwnerLeft;

  /// Optional. Service message: chat owner has changed
  final ChatOwnerChanged? chatOwnerChanged;

  /// Optional. A chat title was changed to this value
  final String? newChatTitle;

  /// Optional. A chat photo was changed to this value
  final List<PhotoSize>? newChatPhoto;

  /// Optional. Service message: the chat photo was deleted
  final bool? deleteChatPhoto;

  /// Optional. Service message: the group has been created
  final bool? groupChatCreated;

  /// Optional. Service message: the supergroup has been created. This field
  /// can't be received in a message coming through updates, because a bot can't
  /// be a member of a supergroup when it is created. It can only be found in
  /// reply_to_message if someone replies to the very first message in a
  /// directly created supergroup.
  final bool? supergroupChatCreated;

  /// Optional. Service message: the channel has been created. This field can't
  /// be received in a message coming through updates, because a bot can't be a
  /// member of a channel when it is created. It can only be found in
  /// reply_to_message if someone replies to the very first message in a
  /// channel.
  final bool? channelChatCreated;

  /// Optional. Service message: auto-delete timer settings changed in the chat
  final MessageAutoDeleteTimerChanged? messageAutoDeleteTimerChanged;

  /// Optional. The group has been migrated to a supergroup with the specified
  /// identifier. This number may have more than 32 significant bits and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this identifier.
  final int? migrateToChatId;

  /// Optional. The supergroup has been migrated from a group with the specified
  /// identifier. This number may have more than 32 significant bits and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this identifier.
  final int? migrateFromChatId;

  /// Optional. Specified message was pinned. Note that the Message object in
  /// this field will not contain further reply_to_message fields even if it
  /// itself is a reply.
  final MaybeInaccessibleMessage? pinnedMessage;

  /// Optional. Message is an invoice for a payment, information about the
  /// invoice. More about payments »
  final Invoice? invoice;

  /// Optional. Message is a service message about a successful payment,
  /// information about the payment. More about payments »
  final SuccessfulPayment? successfulPayment;

  /// Optional. Message is a service message about a refunded payment,
  /// information about the payment. More about payments »
  final RefundedPayment? refundedPayment;

  /// Optional. Service message: users were shared with the bot
  final UsersShared? usersShared;

  /// Optional. Service message: a chat was shared with the bot
  final ChatShared? chatShared;

  /// Optional. Service message: a regular gift was sent or received
  final GiftInfo? gift;

  /// Optional. Service message: a unique gift was sent or received
  final UniqueGiftInfo? uniqueGift;

  /// Optional. Service message: upgrade of a gift was purchased after the gift
  /// was sent
  final GiftInfo? giftUpgradeSent;

  /// Optional. The domain name of the website on which the user has logged in.
  /// More about Telegram Login »
  final String? connectedWebsite;

  /// Optional. Service message: the user allowed the bot to write messages
  /// after adding it to the attachment or side menu, launching a Web App from a
  /// link, or accepting an explicit request from a Web App sent by the method
  /// requestWriteAccess, or the user was invited to the private chat with the
  /// bot by the owner of the bot
  final WriteAccessAllowed? writeAccessAllowed;

  /// Optional. Telegram Passport data
  final PassportData? passportData;

  /// Optional. Service message: a user in the chat triggered another user's
  /// proximity alert while sharing Live Location
  final ProximityAlertTriggered? proximityAlertTriggered;

  /// Optional. Service message: user boosted the chat
  final ChatBoostAdded? boostAdded;

  /// Optional. Service message: chat background set
  final ChatBackground? chatBackgroundSet;

  /// Optional. Service message: some tasks in a checklist were marked as done
  /// or not done
  final ChecklistTasksDone? checklistTasksDone;

  /// Optional. Service message: tasks were added to a checklist
  final ChecklistTasksAdded? checklistTasksAdded;

  /// Optional. Service message: chat or bot added to a Community
  final CommunityChatAdded? communityChatAdded;

  /// Optional. Service message: chat was joined by a user from a Community
  final CommunityChatJoined? communityChatJoined;

  /// Optional. Service message: chat or bot removed from a Community
  final CommunityChatRemoved? communityChatRemoved;

  /// Optional. Service message: the price for paid messages in the
  /// corresponding direct messages chat of a channel has changed
  final DirectMessagePriceChanged? directMessagePriceChanged;

  /// Optional. Service message: forum topic created
  final ForumTopicCreated? forumTopicCreated;

  /// Optional. Service message: forum topic edited
  final ForumTopicEdited? forumTopicEdited;

  /// Optional. Service message: forum topic closed
  final ForumTopicClosed? forumTopicClosed;

  /// Optional. Service message: forum topic reopened
  final ForumTopicReopened? forumTopicReopened;

  /// Optional. Service message: the 'General' forum topic hidden
  final GeneralForumTopicHidden? generalForumTopicHidden;

  /// Optional. Service message: the 'General' forum topic unhidden
  final GeneralForumTopicUnhidden? generalForumTopicUnhidden;

  /// Optional. Service message: a scheduled giveaway was created
  final GiveawayCreated? giveawayCreated;

  /// Optional. The message is a scheduled giveaway message
  final Giveaway? giveaway;

  /// Optional. A giveaway with public winners was completed
  final GiveawayWinners? giveawayWinners;

  /// Optional. Service message: a giveaway without public winners was completed
  final GiveawayCompleted? giveawayCompleted;

  /// Optional. Service message: user created a bot that will be managed by the
  /// current bot
  final ManagedBotCreated? managedBotCreated;

  /// Optional. Service message: the price for paid messages has changed in the
  /// chat
  final PaidMessagePriceChanged? paidMessagePriceChanged;

  /// Optional. Service message: the sender of the message used a link of the
  /// other user, which allows sending messages to the user without paying
  /// Telegram Stars
  final PaidMessagesWaived? paidMessagesWaived;

  /// Optional. Service message: answer option was added to a poll
  final PollOptionAdded? pollOptionAdded;

  /// Optional. Service message: answer option was deleted from a poll
  final PollOptionDeleted? pollOptionDeleted;

  /// Optional. Service message: a suggested post was approved
  final SuggestedPostApproved? suggestedPostApproved;

  /// Optional. Service message: approval of a suggested post has failed
  final SuggestedPostApprovalFailed? suggestedPostApprovalFailed;

  /// Optional. Service message: a suggested post was declined
  final SuggestedPostDeclined? suggestedPostDeclined;

  /// Optional. Service message: payment for a suggested post was received
  final SuggestedPostPaid? suggestedPostPaid;

  /// Optional. Service message: payment for a suggested post was refunded
  final SuggestedPostRefunded? suggestedPostRefunded;

  /// Optional. Service message: a transfer with a TON wallet
  final TonWalletTransfer? tonWalletTransfer;

  /// Optional. Service message: video chat scheduled
  final VideoChatScheduled? videoChatScheduled;

  /// Optional. Service message: video chat started
  final VideoChatStarted? videoChatStarted;

  /// Optional. Service message: video chat ended
  final VideoChatEnded? videoChatEnded;

  /// Optional. Service message: new participants invited to a video chat
  final VideoChatParticipantsInvited? videoChatParticipantsInvited;

  /// Optional. Service message: data sent by a Web App
  final WebAppData? webAppData;

  /// Optional. Inline keyboard attached to the message. login_url buttons are
  /// represented as ordinary url buttons.
  final InlineKeyboardMarkup? replyMarkup;

  @override
  Map<String, Object?> toJson() => {
    'message_id': messageId,
    'message_thread_id': ?messageThreadId,
    'direct_messages_topic': ?directMessagesTopic?.toJson(),
    'from': ?from?.toJson(),
    'sender_chat': ?senderChat?.toJson(),
    'sender_boost_count': ?senderBoostCount,
    'sender_business_bot': ?senderBusinessBot?.toJson(),
    'sender_tag': ?senderTag,
    'receiver_user': ?receiverUser?.toJson(),
    'ephemeral_message_id': ?ephemeralMessageId,
    'date': date,
    'guest_query_id': ?guestQueryId,
    'business_connection_id': ?businessConnectionId,
    'chat': chat.toJson(),
    'forward_origin': ?forwardOrigin?.toJson(),
    'is_topic_message': ?isTopicMessage,
    'is_automatic_forward': ?isAutomaticForward,
    'reply_to_message': ?replyToMessage?.toJson(),
    'external_reply': ?externalReply?.toJson(),
    'quote': ?quote?.toJson(),
    'reply_to_story': ?replyToStory?.toJson(),
    'reply_to_checklist_task_id': ?replyToChecklistTaskId,
    'reply_to_poll_option_id': ?replyToPollOptionId,
    'via_bot': ?viaBot?.toJson(),
    'guest_bot_caller_user': ?guestBotCallerUser?.toJson(),
    'guest_bot_caller_chat': ?guestBotCallerChat?.toJson(),
    'edit_date': ?editDate,
    'has_protected_content': ?hasProtectedContent,
    'is_from_offline': ?isFromOffline,
    'is_paid_post': ?isPaidPost,
    'media_group_id': ?mediaGroupId,
    'author_signature': ?authorSignature,
    'paid_star_count': ?paidStarCount,
    'text': ?text,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'link_preview_options': ?linkPreviewOptions?.toJson(),
    'suggested_post_info': ?suggestedPostInfo?.toJson(),
    'effect_id': ?effectId,
    'rich_message': ?richMessage?.toJson(),
    'animation': ?animation?.toJson(),
    'audio': ?audio?.toJson(),
    'document': ?document?.toJson(),
    'live_photo': ?livePhoto?.toJson(),
    'paid_media': ?paidMedia?.toJson(),
    if (photo case final photo?) 'photo': [for (final e in photo) e.toJson()],
    'sticker': ?sticker?.toJson(),
    'story': ?story?.toJson(),
    'video': ?video?.toJson(),
    'video_note': ?videoNote?.toJson(),
    'voice': ?voice?.toJson(),
    'widget': ?widget?.toJson(),
    'caption': ?caption,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_media_spoiler': ?hasMediaSpoiler,
    'checklist': ?checklist?.toJson(),
    'contact': ?contact?.toJson(),
    'dice': ?dice?.toJson(),
    'game': ?game?.toJson(),
    'poll': ?poll?.toJson(),
    'venue': ?venue?.toJson(),
    'location': ?location?.toJson(),
    if (newChatMembers case final newChatMembers?)
      'new_chat_members': [for (final e in newChatMembers) e.toJson()],
    'left_chat_member': ?leftChatMember?.toJson(),
    'chat_owner_left': ?chatOwnerLeft?.toJson(),
    'chat_owner_changed': ?chatOwnerChanged?.toJson(),
    'new_chat_title': ?newChatTitle,
    if (newChatPhoto case final newChatPhoto?)
      'new_chat_photo': [for (final e in newChatPhoto) e.toJson()],
    'delete_chat_photo': ?deleteChatPhoto,
    'group_chat_created': ?groupChatCreated,
    'supergroup_chat_created': ?supergroupChatCreated,
    'channel_chat_created': ?channelChatCreated,
    'message_auto_delete_timer_changed': ?messageAutoDeleteTimerChanged
        ?.toJson(),
    'migrate_to_chat_id': ?migrateToChatId,
    'migrate_from_chat_id': ?migrateFromChatId,
    'pinned_message': ?pinnedMessage?.toJson(),
    'invoice': ?invoice?.toJson(),
    'successful_payment': ?successfulPayment?.toJson(),
    'refunded_payment': ?refundedPayment?.toJson(),
    'users_shared': ?usersShared?.toJson(),
    'chat_shared': ?chatShared?.toJson(),
    'gift': ?gift?.toJson(),
    'unique_gift': ?uniqueGift?.toJson(),
    'gift_upgrade_sent': ?giftUpgradeSent?.toJson(),
    'connected_website': ?connectedWebsite,
    'write_access_allowed': ?writeAccessAllowed?.toJson(),
    'passport_data': ?passportData?.toJson(),
    'proximity_alert_triggered': ?proximityAlertTriggered?.toJson(),
    'boost_added': ?boostAdded?.toJson(),
    'chat_background_set': ?chatBackgroundSet?.toJson(),
    'checklist_tasks_done': ?checklistTasksDone?.toJson(),
    'checklist_tasks_added': ?checklistTasksAdded?.toJson(),
    'community_chat_added': ?communityChatAdded?.toJson(),
    'community_chat_joined': ?communityChatJoined?.toJson(),
    'community_chat_removed': ?communityChatRemoved?.toJson(),
    'direct_message_price_changed': ?directMessagePriceChanged?.toJson(),
    'forum_topic_created': ?forumTopicCreated?.toJson(),
    'forum_topic_edited': ?forumTopicEdited?.toJson(),
    'forum_topic_closed': ?forumTopicClosed?.toJson(),
    'forum_topic_reopened': ?forumTopicReopened?.toJson(),
    'general_forum_topic_hidden': ?generalForumTopicHidden?.toJson(),
    'general_forum_topic_unhidden': ?generalForumTopicUnhidden?.toJson(),
    'giveaway_created': ?giveawayCreated?.toJson(),
    'giveaway': ?giveaway?.toJson(),
    'giveaway_winners': ?giveawayWinners?.toJson(),
    'giveaway_completed': ?giveawayCompleted?.toJson(),
    'managed_bot_created': ?managedBotCreated?.toJson(),
    'paid_message_price_changed': ?paidMessagePriceChanged?.toJson(),
    'paid_messages_waived': ?paidMessagesWaived?.toJson(),
    'poll_option_added': ?pollOptionAdded?.toJson(),
    'poll_option_deleted': ?pollOptionDeleted?.toJson(),
    'suggested_post_approved': ?suggestedPostApproved?.toJson(),
    'suggested_post_approval_failed': ?suggestedPostApprovalFailed?.toJson(),
    'suggested_post_declined': ?suggestedPostDeclined?.toJson(),
    'suggested_post_paid': ?suggestedPostPaid?.toJson(),
    'suggested_post_refunded': ?suggestedPostRefunded?.toJson(),
    'ton_wallet_transfer': ?tonWalletTransfer?.toJson(),
    'video_chat_scheduled': ?videoChatScheduled?.toJson(),
    'video_chat_started': ?videoChatStarted?.toJson(),
    'video_chat_ended': ?videoChatEnded?.toJson(),
    'video_chat_participants_invited': ?videoChatParticipantsInvited?.toJson(),
    'web_app_data': ?webAppData?.toJson(),
    'reply_markup': ?replyMarkup?.toJson(),
  };
}

/// This object represents a unique message identifier.
final class MessageId {
  /// A MessageId of its fields.
  const MessageId({required this.messageId});

  /// Reads a MessageId from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MessageId.fromJson(Map<String, Object?> json) =>
      MessageId(messageId: (json['message_id']! as num).toInt());

  /// Unique message identifier. In specific instances (e.g., a message
  /// containing a video sent to a big chat), the server might automatically
  /// schedule a message instead of sending it immediately. In such cases, this
  /// field will be 0 and the relevant message will be unusable until it is
  /// actually sent.
  final int messageId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'message_id': messageId};
}

/// This object describes a message that was deleted or is otherwise
/// inaccessible to the bot.
final class InaccessibleMessage implements MaybeInaccessibleMessage {
  /// An InaccessibleMessage of its fields.
  const InaccessibleMessage({
    required this.chat,
    required this.messageId,
    required this.date,
  });

  /// Reads an InaccessibleMessage from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InaccessibleMessage.fromJson(Map<String, Object?> json) =>
      InaccessibleMessage(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageId: (json['message_id']! as num).toInt(),
        date: (json['date']! as num).toInt(),
      );

  /// Chat the message belonged to
  final Chat chat;

  /// Unique message identifier inside the chat
  final int messageId;

  /// Always 0. The field can be used to differentiate regular and inaccessible
  /// messages.
  final int date;

  @override
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'message_id': messageId,
    'date': date,
  };
}

/// This object describes a message that can be inaccessible to the bot. It can
/// be one of
sealed class MaybeInaccessibleMessage {
  const MaybeInaccessibleMessage();

  /// Reads the member the JSON describes; an unknown one is [UnknownMaybeInaccessibleMessage].
  factory MaybeInaccessibleMessage.fromJson(Map<String, Object?> json) {
    return json['date'] == 0
        ? InaccessibleMessage.fromJson(json)
        : Message.fromJson(json);
  }

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A MaybeInaccessibleMessage of a kind newer than the model, kept as Telegram sent it.
final class UnknownMaybeInaccessibleMessage extends MaybeInaccessibleMessage {
  /// The member [json].
  const UnknownMaybeInaccessibleMessage(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  Map<String, Object?> toJson() => json;
}

/// This object represents one special entity in a text message. For example,
/// hashtags, usernames, URLs, etc.
final class MessageEntity {
  /// A MessageEntity of its fields.
  const MessageEntity({
    required this.type,
    required this.offset,
    required this.length,
    this.url,
    this.user,
    this.language,
    this.customEmojiId,
    this.unixTime,
    this.dateTimeFormat,
  });

  /// Reads a MessageEntity from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MessageEntity.fromJson(Map<String, Object?> json) => MessageEntity(
    type: json['type']! as String,
    offset: (json['offset']! as num).toInt(),
    length: (json['length']! as num).toInt(),
    url: json['url'] == null ? null : json['url']! as String,
    user: json['user'] == null
        ? null
        : User.fromJson(json['user']! as Map<String, Object?>),
    language: json['language'] == null ? null : json['language']! as String,
    customEmojiId: json['custom_emoji_id'] == null
        ? null
        : json['custom_emoji_id']! as String,
    unixTime: json['unix_time'] == null
        ? null
        : (json['unix_time']! as num).toInt(),
    dateTimeFormat: json['date_time_format'] == null
        ? null
        : json['date_time_format']! as String,
  );

  /// Type of the entity. Currently, can be “mention” (@username), “hashtag”
  /// (#hashtag or #hashtag@chatusername), “cashtag” ($USD or
  /// $USD@chatusername), “bot_command” (/start@jobs_bot), “url”
  /// (https://telegram.org), “email” (do-not-reply@telegram.org),
  /// “phone_number” (+1-212-555-0123), “bank_card_number” (bank card number),
  /// “ton_address” (address in the TON blockchain), “bold” (bold text),
  /// “italic” (italic text), “underline” (underlined text), “strikethrough”
  /// (strikethrough text), “spoiler” (spoiler message), “blockquote” (block
  /// quotation), “expandable_blockquote” (collapsed-by-default block
  /// quotation), “code” (monowidth string), “pre” (monowidth block),
  /// “text_link” (for clickable text URLs), “text_mention” (for users without
  /// usernames), “custom_emoji” (for inline custom emoji stickers), or
  /// “date_time” (for formatted date and time).
  final String type;

  /// Offset in UTF-16 code units to the start of the entity
  final int offset;

  /// Length of the entity in UTF-16 code units
  final int length;

  /// Optional. For “text_link” only, URL that will be opened after the user
  /// taps on the text
  final String? url;

  /// Optional. For “text_mention” only, the mentioned user
  final User? user;

  /// Optional. For “pre” only, the programming language of the entity text
  final String? language;

  /// Optional. For “custom_emoji” only, unique identifier of the custom emoji.
  /// Use getCustomEmojiStickers to get full information about the sticker.
  final String? customEmojiId;

  /// Optional. For “date_time” only, the Unix time associated with the entity
  final int? unixTime;

  /// Optional. For “date_time” only, the string that defines the formatting of
  /// the date and time. See date-time entity formatting for more details.
  final String? dateTimeFormat;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'type': type,
    'offset': offset,
    'length': length,
    'url': ?url,
    'user': ?user?.toJson(),
    'language': ?language,
    'custom_emoji_id': ?customEmojiId,
    'unix_time': ?unixTime,
    'date_time_format': ?dateTimeFormat,
  };
}

/// This object contains information about the quoted part of a message that is
/// replied to by the given message.
final class TextQuote {
  /// A TextQuote of its fields.
  const TextQuote({
    required this.text,
    required this.position,
    this.entities,
    this.richTexts,
    this.isManual,
  });

  /// Reads a TextQuote from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory TextQuote.fromJson(Map<String, Object?> json) => TextQuote(
    text: json['text']! as String,
    entities: json['entities'] == null
        ? null
        : [
            for (final e in json['entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    richTexts: json['rich_texts'] == null
        ? null
        : [
            for (final e in json['rich_texts']! as List<Object?>)
              RichText.fromJson(e! as Map<String, Object?>),
          ],
    position: (json['position']! as num).toInt(),
    isManual: json['is_manual'] == null ? null : json['is_manual']! as bool,
  );

  /// Text of the quoted part of a message that is replied to by the given
  /// message; may be empty if the quote was chosen from a rich message
  final String text;

  /// Optional. Special entities that appear in the quote. Currently, only bold,
  /// italic, underline, strikethrough, spoiler, custom_emoji, and date_time
  /// entities are kept in quotes.
  final List<MessageEntity>? entities;

  /// Optional. Rich text of the quote if it was chosen from a rich message. May
  /// contain only plain text, RichTextBold, RichTextItalic, RichTextUnderline,
  /// RichTextStrikethrough, RichTextSpoiler, RichTextSubscript,
  /// RichTextSuperscript, RichTextDateTime, RichTextCustomEmoji,
  /// RichTextMathematicalExpression, and arrays of them.
  final List<RichText>? richTexts;

  /// Approximate quote position in the original message in UTF-16 code units as
  /// specified by the sender. For quotes from rich messages, it is the position
  /// in the text formed by joining plain texts of all quotable texts of the
  /// message, separated by line feeds.
  final int position;

  /// Optional. True, if the quote was chosen manually by the message sender.
  /// Otherwise, the quote was added automatically by the server.
  final bool? isManual;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    if (richTexts case final richTexts?)
      'rich_texts': [for (final e in richTexts) e.toJson()],
    'position': position,
    'is_manual': ?isManual,
  };
}

/// This object contains information about a message that is being replied to,
/// which may come from another chat or forum topic.
final class ExternalReplyInfo {
  /// An ExternalReplyInfo of its fields.
  const ExternalReplyInfo({
    required this.origin,
    this.chat,
    this.messageId,
    this.linkPreviewOptions,
    this.animation,
    this.audio,
    this.document,
    this.livePhoto,
    this.paidMedia,
    this.photo,
    this.sticker,
    this.story,
    this.video,
    this.videoNote,
    this.voice,
    this.widget,
    this.hasMediaSpoiler,
    this.checklist,
    this.contact,
    this.dice,
    this.game,
    this.giveaway,
    this.giveawayWinners,
    this.invoice,
    this.location,
    this.poll,
    this.venue,
  });

  /// Reads an ExternalReplyInfo from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ExternalReplyInfo.fromJson(Map<String, Object?> json) =>
      ExternalReplyInfo(
        origin: MessageOrigin.fromJson(json['origin']! as Map<String, Object?>),
        chat: json['chat'] == null
            ? null
            : Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageId: json['message_id'] == null
            ? null
            : (json['message_id']! as num).toInt(),
        linkPreviewOptions: json['link_preview_options'] == null
            ? null
            : LinkPreviewOptions.fromJson(
                json['link_preview_options']! as Map<String, Object?>,
              ),
        animation: json['animation'] == null
            ? null
            : Animation.fromJson(json['animation']! as Map<String, Object?>),
        audio: json['audio'] == null
            ? null
            : Audio.fromJson(json['audio']! as Map<String, Object?>),
        document: json['document'] == null
            ? null
            : Document.fromJson(json['document']! as Map<String, Object?>),
        livePhoto: json['live_photo'] == null
            ? null
            : LivePhoto.fromJson(json['live_photo']! as Map<String, Object?>),
        paidMedia: json['paid_media'] == null
            ? null
            : PaidMediaInfo.fromJson(
                json['paid_media']! as Map<String, Object?>,
              ),
        photo: json['photo'] == null
            ? null
            : [
                for (final e in json['photo']! as List<Object?>)
                  PhotoSize.fromJson(e! as Map<String, Object?>),
              ],
        sticker: json['sticker'] == null
            ? null
            : Sticker.fromJson(json['sticker']! as Map<String, Object?>),
        story: json['story'] == null
            ? null
            : Story.fromJson(json['story']! as Map<String, Object?>),
        video: json['video'] == null
            ? null
            : Video.fromJson(json['video']! as Map<String, Object?>),
        videoNote: json['video_note'] == null
            ? null
            : VideoNote.fromJson(json['video_note']! as Map<String, Object?>),
        voice: json['voice'] == null
            ? null
            : Voice.fromJson(json['voice']! as Map<String, Object?>),
        widget: json['widget'] == null
            ? null
            : Widget.fromJson(json['widget']! as Map<String, Object?>),
        hasMediaSpoiler: json['has_media_spoiler'] == null
            ? null
            : json['has_media_spoiler']! as bool,
        checklist: json['checklist'] == null
            ? null
            : Checklist.fromJson(json['checklist']! as Map<String, Object?>),
        contact: json['contact'] == null
            ? null
            : Contact.fromJson(json['contact']! as Map<String, Object?>),
        dice: json['dice'] == null
            ? null
            : Dice.fromJson(json['dice']! as Map<String, Object?>),
        game: json['game'] == null
            ? null
            : Game.fromJson(json['game']! as Map<String, Object?>),
        giveaway: json['giveaway'] == null
            ? null
            : Giveaway.fromJson(json['giveaway']! as Map<String, Object?>),
        giveawayWinners: json['giveaway_winners'] == null
            ? null
            : GiveawayWinners.fromJson(
                json['giveaway_winners']! as Map<String, Object?>,
              ),
        invoice: json['invoice'] == null
            ? null
            : Invoice.fromJson(json['invoice']! as Map<String, Object?>),
        location: json['location'] == null
            ? null
            : Location.fromJson(json['location']! as Map<String, Object?>),
        poll: json['poll'] == null
            ? null
            : Poll.fromJson(json['poll']! as Map<String, Object?>),
        venue: json['venue'] == null
            ? null
            : Venue.fromJson(json['venue']! as Map<String, Object?>),
      );

  /// Origin of the message replied to by the given message
  final MessageOrigin origin;

  /// Optional. Chat the original message belongs to. Available only if the chat
  /// is a supergroup or a channel.
  final Chat? chat;

  /// Optional. Unique message identifier inside the original chat. Available
  /// only if the original chat is a supergroup or a channel.
  final int? messageId;

  /// Optional. Options used for link preview generation for the original
  /// message, if it is a text message
  final LinkPreviewOptions? linkPreviewOptions;

  /// Optional. Message is an animation, information about the animation
  final Animation? animation;

  /// Optional. Message is an audio file, information about the file
  final Audio? audio;

  /// Optional. Message is a general file, information about the file
  final Document? document;

  /// Optional. Message is a live photo, information about the live photo
  final LivePhoto? livePhoto;

  /// Optional. Message contains paid media; information about the paid media
  final PaidMediaInfo? paidMedia;

  /// Optional. Message is a photo, available sizes of the photo
  final List<PhotoSize>? photo;

  /// Optional. Message is a sticker, information about the sticker
  final Sticker? sticker;

  /// Optional. Message is a forwarded story
  final Story? story;

  /// Optional. Message is a video, information about the video
  final Video? video;

  /// Optional. Message is a video note, information about the video message
  final VideoNote? videoNote;

  /// Optional. Message is a voice message, information about the file
  final Voice? voice;

  /// Optional. Message is an HTML widget, information about the widget
  final Widget? widget;

  /// Optional. True, if the message media is covered by a spoiler animation
  final bool? hasMediaSpoiler;

  /// Optional. Message is a checklist
  final Checklist? checklist;

  /// Optional. Message is a shared contact, information about the contact
  final Contact? contact;

  /// Optional. Message is a dice with random value
  final Dice? dice;

  /// Optional. Message is a game, information about the game. More about games
  /// »
  final Game? game;

  /// Optional. Message is a scheduled giveaway, information about the giveaway
  final Giveaway? giveaway;

  /// Optional. A giveaway with public winners was completed
  final GiveawayWinners? giveawayWinners;

  /// Optional. Message is an invoice for a payment, information about the
  /// invoice. More about payments »
  final Invoice? invoice;

  /// Optional. Message is a shared location, information about the location
  final Location? location;

  /// Optional. Message is a native poll, information about the poll
  final Poll? poll;

  /// Optional. Message is a venue, information about the venue
  final Venue? venue;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'origin': origin.toJson(),
    'chat': ?chat?.toJson(),
    'message_id': ?messageId,
    'link_preview_options': ?linkPreviewOptions?.toJson(),
    'animation': ?animation?.toJson(),
    'audio': ?audio?.toJson(),
    'document': ?document?.toJson(),
    'live_photo': ?livePhoto?.toJson(),
    'paid_media': ?paidMedia?.toJson(),
    if (photo case final photo?) 'photo': [for (final e in photo) e.toJson()],
    'sticker': ?sticker?.toJson(),
    'story': ?story?.toJson(),
    'video': ?video?.toJson(),
    'video_note': ?videoNote?.toJson(),
    'voice': ?voice?.toJson(),
    'widget': ?widget?.toJson(),
    'has_media_spoiler': ?hasMediaSpoiler,
    'checklist': ?checklist?.toJson(),
    'contact': ?contact?.toJson(),
    'dice': ?dice?.toJson(),
    'game': ?game?.toJson(),
    'giveaway': ?giveaway?.toJson(),
    'giveaway_winners': ?giveawayWinners?.toJson(),
    'invoice': ?invoice?.toJson(),
    'location': ?location?.toJson(),
    'poll': ?poll?.toJson(),
    'venue': ?venue?.toJson(),
  };
}

/// Describes reply parameters for the message that is being sent.
final class ReplyParameters {
  /// A ReplyParameters of its fields.
  const ReplyParameters({
    this.messageId,
    this.chatId,
    this.ephemeralMessageId,
    this.allowSendingWithoutReply,
    this.quote,
    this.quoteParseMode,
    this.quoteEntities,
    this.quoteRichTexts,
    this.quotePosition,
    this.checklistTaskId,
    this.pollOptionId,
  });

  /// Reads a ReplyParameters from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ReplyParameters.fromJson(Map<String, Object?> json) =>
      ReplyParameters(
        messageId: json['message_id'] == null
            ? null
            : (json['message_id']! as num).toInt(),
        chatId: json['chat_id'],
        ephemeralMessageId: json['ephemeral_message_id'] == null
            ? null
            : (json['ephemeral_message_id']! as num).toInt(),
        allowSendingWithoutReply: json['allow_sending_without_reply'] == null
            ? null
            : json['allow_sending_without_reply']! as bool,
        quote: json['quote'] == null ? null : json['quote']! as String,
        quoteParseMode: json['quote_parse_mode'] == null
            ? null
            : json['quote_parse_mode']! as String,
        quoteEntities: json['quote_entities'] == null
            ? null
            : [
                for (final e in json['quote_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        quoteRichTexts: json['quote_rich_texts'] == null
            ? null
            : [
                for (final e in json['quote_rich_texts']! as List<Object?>)
                  RichText.fromJson(e! as Map<String, Object?>),
              ],
        quotePosition: json['quote_position'] == null
            ? null
            : (json['quote_position']! as num).toInt(),
        checklistTaskId: json['checklist_task_id'] == null
            ? null
            : (json['checklist_task_id']! as num).toInt(),
        pollOptionId: json['poll_option_id'] == null
            ? null
            : json['poll_option_id']! as String,
      );

  /// Optional. Identifier of the message that will be replied to in the current
  /// chat, or in the chat chat_id if it is specified. Required if
  /// ephemeral_message_id isn't specified.
  final int? messageId;

  /// Optional. If the message to be replied to is from a different chat, unique
  /// identifier for the chat or username of the bot, supergroup, or channel in
  /// the format @username. Not supported for messages sent on behalf of a
  /// business account, messages from channel direct messages chats and
  /// ephemeral messages.
  final Object? chatId;

  /// Optional. Identifier of the incoming ephemeral message that will be
  /// replied to in the current chat. A reply to an ephemeral message must
  /// itself be an ephemeral message. An ephemeral message may only be replied
  /// to within 15 seconds of being sent. Required if message_id isn't
  /// specified.
  final int? ephemeralMessageId;

  /// Optional. Pass True if the message should be sent even if the specified
  /// message to be replied to is not found. Always False for replies in another
  /// chat or forum topic, and sent ephemeral messages. Always True for messages
  /// sent on behalf of a business account.
  final bool? allowSendingWithoutReply;

  /// Optional. Quoted part of the message to be replied to; 0-1024 characters
  /// after entities parsing. The quote must be an exact substring of the
  /// message to be replied to, including bold, italic, underline,
  /// strikethrough, spoiler, custom_emoji, and date_time entities. The message
  /// will fail to send if the quote isn't found in the original message.
  /// Ignored for ephemeral messages.
  final String? quote;

  /// Optional. Mode for parsing entities in the quote. See formatting options
  /// for more details.
  final String? quoteParseMode;

  /// Optional. A JSON-serialized list of special entities that appear in the
  /// quote. It can be specified instead of quote_parse_mode.
  final List<MessageEntity>? quoteEntities;

  /// Optional. A JSON-serialized list of quoted parts of the rich message to be
  /// replied to. Must contain one element for each quoted text of the message
  /// in the order of their appearance. Each of the following is a separate
  /// quoted text: the text of a paragraph, a heading, a preformatted block, a
  /// footer, or a mathematical expression; the text and the credit of a block
  /// quotation or a pull quotation; the summary of a details block; the caption
  /// and each cell of a table; the text and the credit of a caption of a media
  /// block, a collage, a slideshow, or a map. Texts of blocks nested in lists,
  /// block quotations, details, collages, and slideshows are separate quoted
  /// texts too. The first and the last elements can contain only a part of the
  /// corresponding text; all other elements must contain the whole text.
  /// Formatting of the quoted parts must be kept, and rich texts must be nested
  /// in the same way as in the message received from the server. Mathematical
  /// expressions must be quoted entirely. Buttons in RichBlockButtons, anchors
  /// and dividers can't be quoted. Up to 32 quoted texts with a total length of
  /// up to 1024 characters can be specified. Only plain text, RichTextBold,
  /// RichTextItalic, RichTextUnderline, RichTextStrikethrough, RichTextSpoiler,
  /// RichTextSubscript, RichTextSuperscript, RichTextDateTime,
  /// RichTextCustomEmoji, RichTextMathematicalExpression, and arrays of them
  /// are kept in the quote; other rich text types are replaced with their text.
  /// If non-empty, then quote, quote_parse_mode and quote_entities are ignored.
  final List<RichText>? quoteRichTexts;

  /// Optional. Position of the quote in the original message in UTF-16 code
  /// units. For quotes from rich messages, it is the position in the text
  /// formed by joining plain texts of all quotable texts of the message,
  /// separated by line feeds.
  final int? quotePosition;

  /// Optional. Identifier of the specific checklist task to be replied to
  final int? checklistTaskId;

  /// Optional. Persistent identifier of the specific poll option to be replied
  /// to
  final String? pollOptionId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'message_id': ?messageId,
    'chat_id': ?chatId,
    'ephemeral_message_id': ?ephemeralMessageId,
    'allow_sending_without_reply': ?allowSendingWithoutReply,
    'quote': ?quote,
    'quote_parse_mode': ?quoteParseMode,
    if (quoteEntities case final quoteEntities?)
      'quote_entities': [for (final e in quoteEntities) e.toJson()],
    if (quoteRichTexts case final quoteRichTexts?)
      'quote_rich_texts': [for (final e in quoteRichTexts) e.toJson()],
    'quote_position': ?quotePosition,
    'checklist_task_id': ?checklistTaskId,
    'poll_option_id': ?pollOptionId,
  };
}

/// Describes the parameters of an ephemeral message to be sent.
final class EphemeralMessageParameters {
  /// An EphemeralMessageParameters of its fields.
  const EphemeralMessageParameters({
    this.receiverUserId,
    this.callbackQueryId,
    this.replaceCallbackQueryMessage,
  });

  /// Reads an EphemeralMessageParameters from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory EphemeralMessageParameters.fromJson(Map<String, Object?> json) =>
      EphemeralMessageParameters(
        receiverUserId: json['receiver_user_id'] == null
            ? null
            : (json['receiver_user_id']! as num).toInt(),
        callbackQueryId: json['callback_query_id'] == null
            ? null
            : json['callback_query_id']! as String,
        replaceCallbackQueryMessage:
            json['replace_callback_query_message'] == null
            ? null
            : json['replace_callback_query_message']! as bool,
      );

  /// Optional. Identifier of the user who will receive the message; required
  /// unless the message is sent as an ephemeral reply to a callback query. If
  /// omitted, then the parameter chat_id of the method is ignored. If specified
  /// together with callback_query_id, then it must be the identifier of the
  /// user who pressed the button. Must be omitted for messages sent in chats
  /// where the bot isn't a member, unless the message is a reply to an
  /// ephemeral message. It is not guaranteed that the user will receive the
  /// message, especially if they are offline. See here for more details.
  final int? receiverUserId;

  /// Optional. Identifier of the callback query which triggered the message, if
  /// any. If specified and receiver_user_id is omitted, then the message is
  /// sent as an ephemeral reply to the callback query and will be shown only to
  /// the user who pressed the button. Ephemeral replies can't be sent to
  /// callback queries from messages in channel direct messages chats. The bot
  /// must still answer the callback query using answerCallbackQuery.
  final String? callbackQueryId;

  /// Optional. Pass True if the ephemeral message must be shown in place of the
  /// original message. Must be False for callback queries from ephemeral
  /// messages, which must be edited using regular editEphemeralMessage…
  /// methods.
  final bool? replaceCallbackQueryMessage;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'receiver_user_id': ?receiverUserId,
    'callback_query_id': ?callbackQueryId,
    'replace_callback_query_message': ?replaceCallbackQueryMessage,
  };
}

/// This object describes the origin of a message. It can be one of
sealed class MessageOrigin {
  const MessageOrigin();

  /// Reads the member the JSON describes; an unknown one is [UnknownMessageOrigin].
  factory MessageOrigin.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'user':
        return MessageOriginUser.fromJson(json);
      case 'hidden_user':
        return MessageOriginHiddenUser.fromJson(json);
      case 'chat':
        return MessageOriginChat.fromJson(json);
      case 'channel':
        return MessageOriginChannel.fromJson(json);
      default:
        return UnknownMessageOrigin(json);
    }
  }

  /// The kind of MessageOrigin.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A MessageOrigin of a kind newer than the model, kept as Telegram sent it.
final class UnknownMessageOrigin extends MessageOrigin {
  /// The member [json].
  const UnknownMessageOrigin(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The message was originally sent by a known user.
final class MessageOriginUser implements MessageOrigin {
  /// A MessageOriginUser of its fields.
  const MessageOriginUser({required this.date, required this.senderUser});

  /// Reads a MessageOriginUser from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MessageOriginUser.fromJson(Map<String, Object?> json) =>
      MessageOriginUser(
        date: (json['date']! as num).toInt(),
        senderUser: User.fromJson(json['sender_user']! as Map<String, Object?>),
      );

  /// Date the message was sent originally in Unix time
  final int date;

  /// User that sent the message originally
  final User senderUser;

  @override
  String get type => 'user';

  @override
  Map<String, Object?> toJson() => {
    'type': 'user',
    'date': date,
    'sender_user': senderUser.toJson(),
  };
}

/// The message was originally sent by an unknown user.
final class MessageOriginHiddenUser implements MessageOrigin {
  /// A MessageOriginHiddenUser of its fields.
  const MessageOriginHiddenUser({
    required this.date,
    required this.senderUserName,
  });

  /// Reads a MessageOriginHiddenUser from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory MessageOriginHiddenUser.fromJson(Map<String, Object?> json) =>
      MessageOriginHiddenUser(
        date: (json['date']! as num).toInt(),
        senderUserName: json['sender_user_name']! as String,
      );

  /// Date the message was sent originally in Unix time
  final int date;

  /// Name of the user that sent the message originally
  final String senderUserName;

  @override
  String get type => 'hidden_user';

  @override
  Map<String, Object?> toJson() => {
    'type': 'hidden_user',
    'date': date,
    'sender_user_name': senderUserName,
  };
}

/// The message was originally sent on behalf of a chat to a group chat.
final class MessageOriginChat implements MessageOrigin {
  /// A MessageOriginChat of its fields.
  const MessageOriginChat({
    required this.date,
    required this.senderChat,
    this.authorSignature,
  });

  /// Reads a MessageOriginChat from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MessageOriginChat.fromJson(Map<String, Object?> json) =>
      MessageOriginChat(
        date: (json['date']! as num).toInt(),
        senderChat: Chat.fromJson(json['sender_chat']! as Map<String, Object?>),
        authorSignature: json['author_signature'] == null
            ? null
            : json['author_signature']! as String,
      );

  /// Date the message was sent originally in Unix time
  final int date;

  /// Chat that sent the message originally
  final Chat senderChat;

  /// Optional. For messages originally sent by an anonymous chat administrator,
  /// original message author signature
  final String? authorSignature;

  @override
  String get type => 'chat';

  @override
  Map<String, Object?> toJson() => {
    'type': 'chat',
    'date': date,
    'sender_chat': senderChat.toJson(),
    'author_signature': ?authorSignature,
  };
}

/// The message was originally sent to a channel chat.
final class MessageOriginChannel implements MessageOrigin {
  /// A MessageOriginChannel of its fields.
  const MessageOriginChannel({
    required this.date,
    required this.chat,
    required this.messageId,
    this.authorSignature,
  });

  /// Reads a MessageOriginChannel from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory MessageOriginChannel.fromJson(Map<String, Object?> json) =>
      MessageOriginChannel(
        date: (json['date']! as num).toInt(),
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageId: (json['message_id']! as num).toInt(),
        authorSignature: json['author_signature'] == null
            ? null
            : json['author_signature']! as String,
      );

  /// Date the message was sent originally in Unix time
  final int date;

  /// Channel chat to which the message was originally sent
  final Chat chat;

  /// Unique message identifier inside the chat
  final int messageId;

  /// Optional. Signature of the original post author
  final String? authorSignature;

  @override
  String get type => 'channel';

  @override
  Map<String, Object?> toJson() => {
    'type': 'channel',
    'date': date,
    'chat': chat.toJson(),
    'message_id': messageId,
    'author_signature': ?authorSignature,
  };
}

/// This object represents one size of a photo or a file / sticker thumbnail.
final class PhotoSize {
  /// A PhotoSize of its fields.
  const PhotoSize({
    required this.fileId,
    required this.fileUniqueId,
    required this.width,
    required this.height,
    this.fileSize,
  });

  /// Reads a PhotoSize from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PhotoSize.fromJson(Map<String, Object?> json) => PhotoSize(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Photo width
  final int width;

  /// Photo height
  final int height;

  /// Optional. File size in bytes
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'width': width,
    'height': height,
    'file_size': ?fileSize,
  };
}

/// This object represents an animation file (GIF or H.264/MPEG-4 AVC video
/// without sound).
final class Animation {
  /// An Animation of its fields.
  const Animation({
    required this.fileId,
    required this.fileUniqueId,
    required this.width,
    required this.height,
    required this.duration,
    this.thumbnail,
    this.fileName,
    this.mimeType,
    this.fileSize,
  });

  /// Reads an Animation from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory Animation.fromJson(Map<String, Object?> json) => Animation(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    duration: (json['duration']! as num).toInt(),
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
    fileName: json['file_name'] == null ? null : json['file_name']! as String,
    mimeType: json['mime_type'] == null ? null : json['mime_type']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Video width as defined by the sender
  final int width;

  /// Video height as defined by the sender
  final int height;

  /// Duration of the video in seconds as defined by the sender
  final int duration;

  /// Optional. Animation thumbnail as defined by the sender
  final PhotoSize? thumbnail;

  /// Optional. Original animation filename as defined by the sender
  final String? fileName;

  /// Optional. MIME type of the file as defined by the sender
  final String? mimeType;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'width': width,
    'height': height,
    'duration': duration,
    'thumbnail': ?thumbnail?.toJson(),
    'file_name': ?fileName,
    'mime_type': ?mimeType,
    'file_size': ?fileSize,
  };
}

/// This object represents an audio file to be treated as music by the Telegram
/// clients.
final class Audio {
  /// An Audio of its fields.
  const Audio({
    required this.fileId,
    required this.fileUniqueId,
    required this.duration,
    this.performer,
    this.title,
    this.fileName,
    this.mimeType,
    this.fileSize,
    this.thumbnail,
  });

  /// Reads an Audio from the JSON of the Bot API; unknown fields are ignored.
  factory Audio.fromJson(Map<String, Object?> json) => Audio(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    duration: (json['duration']! as num).toInt(),
    performer: json['performer'] == null ? null : json['performer']! as String,
    title: json['title'] == null ? null : json['title']! as String,
    fileName: json['file_name'] == null ? null : json['file_name']! as String,
    mimeType: json['mime_type'] == null ? null : json['mime_type']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Duration of the audio in seconds as defined by the sender
  final int duration;

  /// Optional. Performer of the audio as defined by the sender or by audio tags
  final String? performer;

  /// Optional. Title of the audio as defined by the sender or by audio tags
  final String? title;

  /// Optional. Original filename as defined by the sender
  final String? fileName;

  /// Optional. MIME type of the file as defined by the sender
  final String? mimeType;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// Optional. Thumbnail of the album cover to which the music file belongs
  final PhotoSize? thumbnail;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'duration': duration,
    'performer': ?performer,
    'title': ?title,
    'file_name': ?fileName,
    'mime_type': ?mimeType,
    'file_size': ?fileSize,
    'thumbnail': ?thumbnail?.toJson(),
  };
}

/// This object represents a general file (as opposed to photos, voice messages
/// and audio files).
final class Document {
  /// A Document of its fields.
  const Document({
    required this.fileId,
    required this.fileUniqueId,
    this.thumbnail,
    this.fileName,
    this.mimeType,
    this.fileSize,
  });

  /// Reads a Document from the JSON of the Bot API; unknown fields are ignored.
  factory Document.fromJson(Map<String, Object?> json) => Document(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
    fileName: json['file_name'] == null ? null : json['file_name']! as String,
    mimeType: json['mime_type'] == null ? null : json['mime_type']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Optional. Document thumbnail as defined by the sender
  final PhotoSize? thumbnail;

  /// Optional. Original filename as defined by the sender
  final String? fileName;

  /// Optional. MIME type of the file as defined by the sender
  final String? mimeType;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'thumbnail': ?thumbnail?.toJson(),
    'file_name': ?fileName,
    'mime_type': ?mimeType,
    'file_size': ?fileSize,
  };
}

/// This object represents a live photo.
final class LivePhoto {
  /// A LivePhoto of its fields.
  const LivePhoto({
    required this.fileId,
    required this.fileUniqueId,
    required this.width,
    required this.height,
    required this.duration,
    this.photo,
    this.mimeType,
    this.fileSize,
  });

  /// Reads a LivePhoto from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory LivePhoto.fromJson(Map<String, Object?> json) => LivePhoto(
    photo: json['photo'] == null
        ? null
        : [
            for (final e in json['photo']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    duration: (json['duration']! as num).toInt(),
    mimeType: json['mime_type'] == null ? null : json['mime_type']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Optional. Available sizes of the corresponding static photo
  final List<PhotoSize>? photo;

  /// Identifier for the video file, which can be used to download or reuse the
  /// file
  final String fileId;

  /// Unique identifier for the video file, which is supposed to be the same
  /// over time and for different bots. Can't be used to download or reuse the
  /// file.
  final String fileUniqueId;

  /// Video width as defined by the sender
  final int width;

  /// Video height as defined by the sender
  final int height;

  /// Duration of the video in seconds as defined by the sender
  final int duration;

  /// Optional. MIME type of the file as defined by the sender
  final String? mimeType;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    if (photo case final photo?) 'photo': [for (final e in photo) e.toJson()],
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'width': width,
    'height': height,
    'duration': duration,
    'mime_type': ?mimeType,
    'file_size': ?fileSize,
  };
}

/// This object represents a story.
final class Story {
  /// A Story of its fields.
  const Story({required this.chat, required this.id});

  /// Reads a Story from the JSON of the Bot API; unknown fields are ignored.
  factory Story.fromJson(Map<String, Object?> json) => Story(
    chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
    id: (json['id']! as num).toInt(),
  );

  /// Chat that posted the story
  final Chat chat;

  /// Unique identifier for the story in the chat
  final int id;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'chat': chat.toJson(), 'id': id};
}

/// This object represents a video file of a specific quality.
final class VideoQuality {
  /// A VideoQuality of its fields.
  const VideoQuality({
    required this.fileId,
    required this.fileUniqueId,
    required this.width,
    required this.height,
    required this.codec,
    this.fileSize,
  });

  /// Reads a VideoQuality from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory VideoQuality.fromJson(Map<String, Object?> json) => VideoQuality(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    codec: json['codec']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Video width
  final int width;

  /// Video height
  final int height;

  /// Codec that was used to encode the video, for example, “h264”, “h265”, or
  /// “av01”
  final String codec;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'width': width,
    'height': height,
    'codec': codec,
    'file_size': ?fileSize,
  };
}

/// This object represents a video file.
final class Video {
  /// A Video of its fields.
  const Video({
    required this.fileId,
    required this.fileUniqueId,
    required this.width,
    required this.height,
    required this.duration,
    this.thumbnail,
    this.cover,
    this.startTimestamp,
    this.qualities,
    this.fileName,
    this.mimeType,
    this.fileSize,
  });

  /// Reads a Video from the JSON of the Bot API; unknown fields are ignored.
  factory Video.fromJson(Map<String, Object?> json) => Video(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    width: (json['width']! as num).toInt(),
    height: (json['height']! as num).toInt(),
    duration: (json['duration']! as num).toInt(),
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
    cover: json['cover'] == null
        ? null
        : [
            for (final e in json['cover']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
    startTimestamp: json['start_timestamp'] == null
        ? null
        : (json['start_timestamp']! as num).toInt(),
    qualities: json['qualities'] == null
        ? null
        : [
            for (final e in json['qualities']! as List<Object?>)
              VideoQuality.fromJson(e! as Map<String, Object?>),
          ],
    fileName: json['file_name'] == null ? null : json['file_name']! as String,
    mimeType: json['mime_type'] == null ? null : json['mime_type']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Video width as defined by the sender
  final int width;

  /// Video height as defined by the sender
  final int height;

  /// Duration of the video in seconds as defined by the sender
  final int duration;

  /// Optional. Video thumbnail
  final PhotoSize? thumbnail;

  /// Optional. Available sizes of the cover of the video in the message
  final List<PhotoSize>? cover;

  /// Optional. Timestamp in seconds from which the video will play in the
  /// message
  final int? startTimestamp;

  /// Optional. List of available qualities of the video
  final List<VideoQuality>? qualities;

  /// Optional. Original filename as defined by the sender
  final String? fileName;

  /// Optional. MIME type of the file as defined by the sender
  final String? mimeType;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'width': width,
    'height': height,
    'duration': duration,
    'thumbnail': ?thumbnail?.toJson(),
    if (cover case final cover?) 'cover': [for (final e in cover) e.toJson()],
    'start_timestamp': ?startTimestamp,
    if (qualities case final qualities?)
      'qualities': [for (final e in qualities) e.toJson()],
    'file_name': ?fileName,
    'mime_type': ?mimeType,
    'file_size': ?fileSize,
  };
}

/// This object represents a video message.
final class VideoNote {
  /// A VideoNote of its fields.
  const VideoNote({
    required this.fileId,
    required this.fileUniqueId,
    required this.length,
    required this.duration,
    this.thumbnail,
    this.fileSize,
  });

  /// Reads a VideoNote from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory VideoNote.fromJson(Map<String, Object?> json) => VideoNote(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    length: (json['length']! as num).toInt(),
    duration: (json['duration']! as num).toInt(),
    thumbnail: json['thumbnail'] == null
        ? null
        : PhotoSize.fromJson(json['thumbnail']! as Map<String, Object?>),
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Video width and height (diameter of the video message) as defined by the
  /// sender
  final int length;

  /// Duration of the video in seconds as defined by the sender
  final int duration;

  /// Optional. Video thumbnail
  final PhotoSize? thumbnail;

  /// Optional. File size in bytes
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'length': length,
    'duration': duration,
    'thumbnail': ?thumbnail?.toJson(),
    'file_size': ?fileSize,
  };
}

/// This object represents a voice note.
final class Voice {
  /// A Voice of its fields.
  const Voice({
    required this.fileId,
    required this.fileUniqueId,
    required this.duration,
    this.mimeType,
    this.fileSize,
  });

  /// Reads a Voice from the JSON of the Bot API; unknown fields are ignored.
  factory Voice.fromJson(Map<String, Object?> json) => Voice(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    duration: (json['duration']! as num).toInt(),
    mimeType: json['mime_type'] == null ? null : json['mime_type']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Duration of the audio in seconds as defined by the sender
  final int duration;

  /// Optional. MIME type of the file as defined by the sender
  final String? mimeType;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'duration': duration,
    'mime_type': ?mimeType,
    'file_size': ?fileSize,
  };
}

/// This object describes an HTML widget.
final class Widget {
  /// A Widget of its fields.
  const Widget({
    required this.html,
    this.id,
    this.width,
    this.height,
    this.publicData,
    this.chatData,
  });

  /// Reads a Widget from the JSON of the Bot API; unknown fields are ignored.
  factory Widget.fromJson(Map<String, Object?> json) => Widget(
    id: json['id'] == null ? null : json['id']! as String,
    width: json['width'] == null ? null : (json['width']! as num).toInt(),
    height: json['height'] == null ? null : (json['height']! as num).toInt(),
    html: json['html']! as String,
    publicData: json['public_data'] == null
        ? null
        : json['public_data']! as String,
    chatData: json['chat_data'] == null ? null : json['chat_data']! as String,
  );

  /// Optional. Unique identifier of the shared widget, which can be used to
  /// send the widget again using the method sendSharedWidget; omitted if the
  /// widget isn't shared
  final String? id;

  /// Optional. Width of the widget in logical pixels; omitted if the widget
  /// must occupy the whole width of the message bubble
  final int? width;

  /// Optional. Height of the widget in logical pixels; omitted if the height of
  /// the widget isn't fixed
  final int? height;

  /// HTML code of the widget
  final String html;

  /// Optional. Public data of the widget, which is available wherever the
  /// widget is shown. All messages with a shared widget have the same public
  /// data.
  final String? publicData;

  /// Optional. Data of the widget, which is specific to the message
  final String? chatData;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': ?id,
    'width': ?width,
    'height': ?height,
    'html': html,
    'public_data': ?publicData,
    'chat_data': ?chatData,
  };
}

/// Describes the paid media added to a message.
final class PaidMediaInfo {
  /// A PaidMediaInfo of its fields.
  const PaidMediaInfo({required this.starCount, required this.paidMedia});

  /// Reads a PaidMediaInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PaidMediaInfo.fromJson(Map<String, Object?> json) => PaidMediaInfo(
    starCount: (json['star_count']! as num).toInt(),
    paidMedia: [
      for (final e in json['paid_media']! as List<Object?>)
        PaidMedia.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// The number of Telegram Stars that must be paid to buy access to the media
  final int starCount;

  /// Information about the paid media
  final List<PaidMedia> paidMedia;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'star_count': starCount,
    'paid_media': [for (final e in paidMedia) e.toJson()],
  };
}

/// This object describes paid media. Currently, it can be one of
sealed class PaidMedia {
  const PaidMedia();

  /// Reads the member the JSON describes; an unknown one is [UnknownPaidMedia].
  factory PaidMedia.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'live_photo':
        return PaidMediaLivePhoto.fromJson(json);
      case 'photo':
        return PaidMediaPhoto.fromJson(json);
      case 'preview':
        return PaidMediaPreview.fromJson(json);
      case 'video':
        return PaidMediaVideo.fromJson(json);
      default:
        return UnknownPaidMedia(json);
    }
  }

  /// The kind of PaidMedia.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A PaidMedia of a kind newer than the model, kept as Telegram sent it.
final class UnknownPaidMedia extends PaidMedia {
  /// The member [json].
  const UnknownPaidMedia(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The paid media is a live photo.
final class PaidMediaLivePhoto implements PaidMedia {
  /// A PaidMediaLivePhoto of its fields.
  const PaidMediaLivePhoto({required this.livePhoto});

  /// Reads a PaidMediaLivePhoto from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory PaidMediaLivePhoto.fromJson(Map<String, Object?> json) =>
      PaidMediaLivePhoto(
        livePhoto: LivePhoto.fromJson(
          json['live_photo']! as Map<String, Object?>,
        ),
      );

  /// The photo
  final LivePhoto livePhoto;

  @override
  String get type => 'live_photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'live_photo',
    'live_photo': livePhoto.toJson(),
  };
}

/// The paid media is a photo.
final class PaidMediaPhoto implements PaidMedia {
  /// A PaidMediaPhoto of its fields.
  const PaidMediaPhoto({required this.photo});

  /// Reads a PaidMediaPhoto from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PaidMediaPhoto.fromJson(Map<String, Object?> json) => PaidMediaPhoto(
    photo: [
      for (final e in json['photo']! as List<Object?>)
        PhotoSize.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// The photo
  final List<PhotoSize> photo;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'photo',
    'photo': [for (final e in photo) e.toJson()],
  };
}

/// The paid media isn't available before the payment.
final class PaidMediaPreview implements PaidMedia {
  /// A PaidMediaPreview of its fields.
  const PaidMediaPreview({this.width, this.height, this.duration});

  /// Reads a PaidMediaPreview from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PaidMediaPreview.fromJson(Map<String, Object?> json) =>
      PaidMediaPreview(
        width: json['width'] == null ? null : (json['width']! as num).toInt(),
        height: json['height'] == null
            ? null
            : (json['height']! as num).toInt(),
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toInt(),
      );

  /// Optional. Media width as defined by the sender
  final int? width;

  /// Optional. Media height as defined by the sender
  final int? height;

  /// Optional. Duration of the media in seconds as defined by the sender
  final int? duration;

  @override
  String get type => 'preview';

  @override
  Map<String, Object?> toJson() => {
    'type': 'preview',
    'width': ?width,
    'height': ?height,
    'duration': ?duration,
  };
}

/// The paid media is a video.
final class PaidMediaVideo implements PaidMedia {
  /// A PaidMediaVideo of its fields.
  const PaidMediaVideo({required this.video});

  /// Reads a PaidMediaVideo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PaidMediaVideo.fromJson(Map<String, Object?> json) => PaidMediaVideo(
    video: Video.fromJson(json['video']! as Map<String, Object?>),
  );

  /// The video
  final Video video;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {'type': 'video', 'video': video.toJson()};
}

/// This object represents a phone contact.
final class Contact {
  /// A Contact of its fields.
  const Contact({
    required this.phoneNumber,
    required this.firstName,
    this.lastName,
    this.userId,
    this.vcard,
  });

  /// Reads a Contact from the JSON of the Bot API; unknown fields are ignored.
  factory Contact.fromJson(Map<String, Object?> json) => Contact(
    phoneNumber: json['phone_number']! as String,
    firstName: json['first_name']! as String,
    lastName: json['last_name'] == null ? null : json['last_name']! as String,
    userId: json['user_id'] == null ? null : (json['user_id']! as num).toInt(),
    vcard: json['vcard'] == null ? null : json['vcard']! as String,
  );

  /// Contact's phone number
  final String phoneNumber;

  /// Contact's first name
  final String firstName;

  /// Optional. Contact's last name
  final String? lastName;

  /// Optional. Contact's user identifier in Telegram. This number may have more
  /// than 32 significant bits and some programming languages may have
  /// difficulty/silent defects in interpreting it. But it has at most 52
  /// significant bits, so a 64-bit integer or double-precision float type is
  /// safe for storing this identifier.
  final int? userId;

  /// Optional. Additional data about the contact in the form of a vCard
  final String? vcard;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'phone_number': phoneNumber,
    'first_name': firstName,
    'last_name': ?lastName,
    'user_id': ?userId,
    'vcard': ?vcard,
  };
}

/// This object represents an animated emoji that displays a random value.
final class Dice {
  /// A Dice of its fields.
  const Dice({required this.emoji, required this.value});

  /// Reads a Dice from the JSON of the Bot API; unknown fields are ignored.
  factory Dice.fromJson(Map<String, Object?> json) => Dice(
    emoji: json['emoji']! as String,
    value: (json['value']! as num).toInt(),
  );

  /// Emoji on which the dice throw animation is based
  final String emoji;

  /// Value of the dice, 1-6 for “”, “” and “” base emoji, 1-5 for “” and “”
  /// base emoji, 1-64 for “” base emoji
  final int value;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'emoji': emoji, 'value': value};
}

/// Represents an HTTP link.
final class Link {
  /// A Link of its fields.
  const Link({required this.url});

  /// Reads a Link from the JSON of the Bot API; unknown fields are ignored.
  factory Link.fromJson(Map<String, Object?> json) =>
      Link(url: json['url']! as String);

  /// URL of the link
  final String url;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'url': url};
}

/// At most one of the optional fields can be present in any given object.
final class PollMedia {
  /// A PollMedia of its fields.
  const PollMedia({
    this.animation,
    this.audio,
    this.document,
    this.link,
    this.livePhoto,
    this.location,
    this.photo,
    this.sticker,
    this.venue,
    this.video,
  });

  /// Reads a PollMedia from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PollMedia.fromJson(Map<String, Object?> json) => PollMedia(
    animation: json['animation'] == null
        ? null
        : Animation.fromJson(json['animation']! as Map<String, Object?>),
    audio: json['audio'] == null
        ? null
        : Audio.fromJson(json['audio']! as Map<String, Object?>),
    document: json['document'] == null
        ? null
        : Document.fromJson(json['document']! as Map<String, Object?>),
    link: json['link'] == null
        ? null
        : Link.fromJson(json['link']! as Map<String, Object?>),
    livePhoto: json['live_photo'] == null
        ? null
        : LivePhoto.fromJson(json['live_photo']! as Map<String, Object?>),
    location: json['location'] == null
        ? null
        : Location.fromJson(json['location']! as Map<String, Object?>),
    photo: json['photo'] == null
        ? null
        : [
            for (final e in json['photo']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
    sticker: json['sticker'] == null
        ? null
        : Sticker.fromJson(json['sticker']! as Map<String, Object?>),
    venue: json['venue'] == null
        ? null
        : Venue.fromJson(json['venue']! as Map<String, Object?>),
    video: json['video'] == null
        ? null
        : Video.fromJson(json['video']! as Map<String, Object?>),
  );

  /// Optional. Media is an animation, information about the animation
  final Animation? animation;

  /// Optional. Media is an audio file, information about the file; currently,
  /// can't be received in a poll option
  final Audio? audio;

  /// Optional. Media is a general file, information about the file; currently,
  /// can't be received in a poll option
  final Document? document;

  /// Optional. The HTTP link attached to the poll option
  final Link? link;

  /// Optional. Media is a live photo, information about the live photo
  final LivePhoto? livePhoto;

  /// Optional. Media is a shared location, information about the location
  final Location? location;

  /// Optional. Media is a photo, available sizes of the photo
  final List<PhotoSize>? photo;

  /// Optional. Media is a sticker, information about the sticker; currently,
  /// for poll options only
  final Sticker? sticker;

  /// Optional. Media is a venue, information about the venue
  final Venue? venue;

  /// Optional. Media is a video, information about the video
  final Video? video;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'animation': ?animation?.toJson(),
    'audio': ?audio?.toJson(),
    'document': ?document?.toJson(),
    'link': ?link?.toJson(),
    'live_photo': ?livePhoto?.toJson(),
    'location': ?location?.toJson(),
    if (photo case final photo?) 'photo': [for (final e in photo) e.toJson()],
    'sticker': ?sticker?.toJson(),
    'venue': ?venue?.toJson(),
    'video': ?video?.toJson(),
  };
}

/// This object represents the content of a poll description or a quiz
/// explanation to be sent. It should be one of
sealed class InputPollMedia {
  const InputPollMedia();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputPollMedia].
  factory InputPollMedia.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'animation':
        return InputMediaAnimation.fromJson(json);
      case 'audio':
        return InputMediaAudio.fromJson(json);
      case 'document':
        return InputMediaDocument.fromJson(json);
      case 'live_photo':
        return InputMediaLivePhoto.fromJson(json);
      case 'location':
        return InputMediaLocation.fromJson(json);
      case 'photo':
        return InputMediaPhoto.fromJson(json);
      case 'venue':
        return InputMediaVenue.fromJson(json);
      case 'video':
        return InputMediaVideo.fromJson(json);
      default:
        return UnknownInputPollMedia(json);
    }
  }

  /// The kind of InputPollMedia.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputPollMedia of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputPollMedia extends InputPollMedia {
  /// The member [json].
  const UnknownInputPollMedia(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// This object represents the content of a poll option to be sent. It should be
/// one of
sealed class InputPollOptionMedia {
  const InputPollOptionMedia();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputPollOptionMedia].
  factory InputPollOptionMedia.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'animation':
        return InputMediaAnimation.fromJson(json);
      case 'link':
        return InputMediaLink.fromJson(json);
      case 'live_photo':
        return InputMediaLivePhoto.fromJson(json);
      case 'location':
        return InputMediaLocation.fromJson(json);
      case 'photo':
        return InputMediaPhoto.fromJson(json);
      case 'sticker':
        return InputMediaSticker.fromJson(json);
      case 'venue':
        return InputMediaVenue.fromJson(json);
      case 'video':
        return InputMediaVideo.fromJson(json);
      default:
        return UnknownInputPollOptionMedia(json);
    }
  }

  /// The kind of InputPollOptionMedia.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputPollOptionMedia of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputPollOptionMedia extends InputPollOptionMedia {
  /// The member [json].
  const UnknownInputPollOptionMedia(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// This object contains information about one answer option in a poll.
final class PollOption {
  /// A PollOption of its fields.
  const PollOption({
    required this.persistentId,
    required this.text,
    required this.voterCount,
    this.textEntities,
    this.media,
    this.addedByUser,
    this.addedByChat,
    this.additionDate,
  });

  /// Reads a PollOption from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PollOption.fromJson(Map<String, Object?> json) => PollOption(
    persistentId: json['persistent_id']! as String,
    text: json['text']! as String,
    textEntities: json['text_entities'] == null
        ? null
        : [
            for (final e in json['text_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    media: json['media'] == null
        ? null
        : PollMedia.fromJson(json['media']! as Map<String, Object?>),
    voterCount: (json['voter_count']! as num).toInt(),
    addedByUser: json['added_by_user'] == null
        ? null
        : User.fromJson(json['added_by_user']! as Map<String, Object?>),
    addedByChat: json['added_by_chat'] == null
        ? null
        : Chat.fromJson(json['added_by_chat']! as Map<String, Object?>),
    additionDate: json['addition_date'] == null
        ? null
        : (json['addition_date']! as num).toInt(),
  );

  /// Unique identifier of the option, persistent on option addition and
  /// deletion
  final String persistentId;

  /// Option text, 1-100 characters
  final String text;

  /// Optional. Special entities that appear in the option text. Currently, only
  /// custom emoji entities are allowed in poll option texts
  final List<MessageEntity>? textEntities;

  /// Optional. Media added to the poll option
  final PollMedia? media;

  /// Number of users who voted for this option; may be 0 if unknown
  final int voterCount;

  /// Optional. User who added the option; omitted if the option wasn't added by
  /// a user after poll creation
  final User? addedByUser;

  /// Optional. Chat that added the option; omitted if the option wasn't added
  /// by a chat after poll creation
  final Chat? addedByChat;

  /// Optional. Point in time (Unix timestamp) when the option was added;
  /// omitted if the option existed in the original poll
  final int? additionDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'persistent_id': persistentId,
    'text': text,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
    'media': ?media?.toJson(),
    'voter_count': voterCount,
    'added_by_user': ?addedByUser?.toJson(),
    'added_by_chat': ?addedByChat?.toJson(),
    'addition_date': ?additionDate,
  };
}

/// This object contains information about one answer option in a poll to be
/// sent.
final class InputPollOption {
  /// An InputPollOption of its fields.
  const InputPollOption({
    required this.text,
    this.textParseMode,
    this.textEntities,
    this.media,
  });

  /// Reads an InputPollOption from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputPollOption.fromJson(Map<String, Object?> json) =>
      InputPollOption(
        text: json['text']! as String,
        textParseMode: json['text_parse_mode'] == null
            ? null
            : json['text_parse_mode']! as String,
        textEntities: json['text_entities'] == null
            ? null
            : [
                for (final e in json['text_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        media: json['media'] == null
            ? null
            : InputPollOptionMedia.fromJson(
                json['media']! as Map<String, Object?>,
              ),
      );

  /// Option text, 1-100 characters
  final String text;

  /// Optional. Mode for parsing entities in the text. See formatting options
  /// for more details. Currently, only custom emoji entities are allowed.
  final String? textParseMode;

  /// Optional. A JSON-serialized list of special entities that appear in the
  /// poll option text. It can be specified instead of text_parse_mode.
  final List<MessageEntity>? textEntities;

  /// Optional. Media added to the poll option
  final InputPollOptionMedia? media;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text,
    'text_parse_mode': ?textParseMode,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
    'media': ?media?.toJson(),
  };
}

/// This object represents an answer of a user in a non-anonymous poll.
final class PollAnswer {
  /// A PollAnswer of its fields.
  const PollAnswer({
    required this.pollId,
    required this.optionIds,
    required this.optionPersistentIds,
    this.voterChat,
    this.user,
  });

  /// Reads a PollAnswer from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PollAnswer.fromJson(Map<String, Object?> json) => PollAnswer(
    pollId: json['poll_id']! as String,
    voterChat: json['voter_chat'] == null
        ? null
        : Chat.fromJson(json['voter_chat']! as Map<String, Object?>),
    user: json['user'] == null
        ? null
        : User.fromJson(json['user']! as Map<String, Object?>),
    optionIds: [
      for (final e in json['option_ids']! as List<Object?>) (e! as num).toInt(),
    ],
    optionPersistentIds: [
      for (final e in json['option_persistent_ids']! as List<Object?>)
        e! as String,
    ],
  );

  /// Unique poll identifier
  final String pollId;

  /// Optional. The chat that changed the answer to the poll, if the voter is
  /// anonymous
  final Chat? voterChat;

  /// Optional. The user that changed the answer to the poll, if the voter isn't
  /// anonymous
  final User? user;

  /// 0-based identifiers of chosen answer options. May be empty if the vote was
  /// retracted.
  final List<int> optionIds;

  /// Persistent identifiers of the chosen answer options. May be empty if the
  /// vote was retracted.
  final List<String> optionPersistentIds;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'poll_id': pollId,
    'voter_chat': ?voterChat?.toJson(),
    'user': ?user?.toJson(),
    'option_ids': optionIds,
    'option_persistent_ids': optionPersistentIds,
  };
}

/// This object contains information about a poll.
final class Poll {
  /// A Poll of its fields.
  const Poll({
    required this.id,
    required this.question,
    required this.options,
    required this.totalVoterCount,
    required this.isClosed,
    required this.isAnonymous,
    required this.type,
    required this.allowsMultipleAnswers,
    required this.allowsRevoting,
    required this.membersOnly,
    this.questionEntities,
    this.countryCodes,
    this.correctOptionIds,
    this.explanation,
    this.explanationEntities,
    this.explanationMedia,
    this.openPeriod,
    this.closeDate,
    this.description,
    this.descriptionEntities,
    this.media,
  });

  /// Reads a Poll from the JSON of the Bot API; unknown fields are ignored.
  factory Poll.fromJson(Map<String, Object?> json) => Poll(
    id: json['id']! as String,
    question: json['question']! as String,
    questionEntities: json['question_entities'] == null
        ? null
        : [
            for (final e in json['question_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    options: [
      for (final e in json['options']! as List<Object?>)
        PollOption.fromJson(e! as Map<String, Object?>),
    ],
    totalVoterCount: (json['total_voter_count']! as num).toInt(),
    isClosed: json['is_closed']! as bool,
    isAnonymous: json['is_anonymous']! as bool,
    type: json['type']! as String,
    allowsMultipleAnswers: json['allows_multiple_answers']! as bool,
    allowsRevoting: json['allows_revoting']! as bool,
    membersOnly: json['members_only']! as bool,
    countryCodes: json['country_codes'] == null
        ? null
        : [
            for (final e in json['country_codes']! as List<Object?>)
              e! as String,
          ],
    correctOptionIds: json['correct_option_ids'] == null
        ? null
        : [
            for (final e in json['correct_option_ids']! as List<Object?>)
              (e! as num).toInt(),
          ],
    explanation: json['explanation'] == null
        ? null
        : json['explanation']! as String,
    explanationEntities: json['explanation_entities'] == null
        ? null
        : [
            for (final e in json['explanation_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    explanationMedia: json['explanation_media'] == null
        ? null
        : PollMedia.fromJson(
            json['explanation_media']! as Map<String, Object?>,
          ),
    openPeriod: json['open_period'] == null
        ? null
        : (json['open_period']! as num).toInt(),
    closeDate: json['close_date'] == null
        ? null
        : (json['close_date']! as num).toInt(),
    description: json['description'] == null
        ? null
        : json['description']! as String,
    descriptionEntities: json['description_entities'] == null
        ? null
        : [
            for (final e in json['description_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    media: json['media'] == null
        ? null
        : PollMedia.fromJson(json['media']! as Map<String, Object?>),
  );

  /// Unique poll identifier
  final String id;

  /// Poll question, 1-300 characters
  final String question;

  /// Optional. Special entities that appear in the question. Currently, only
  /// custom emoji entities are allowed in poll questions
  final List<MessageEntity>? questionEntities;

  /// List of poll options
  final List<PollOption> options;

  /// Total number of users that voted in the poll
  final int totalVoterCount;

  /// True, if the poll is closed
  final bool isClosed;

  /// True, if the poll is anonymous
  final bool isAnonymous;

  /// Poll type, currently can be “regular” or “quiz”
  final String type;

  /// True, if the poll allows multiple answers
  final bool allowsMultipleAnswers;

  /// True, if the poll allows changing the chosen answer options
  final bool allowsRevoting;

  /// True, if voting is limited to users who have been members of the chat
  /// where the poll was originally sent for more than 24 hours
  final bool membersOnly;

  /// Optional. A list of two-letter ISO 3166-1 alpha-2 country codes indicating
  /// the countries from which users can vote in the poll. The country code “FT”
  /// is used for users with anonymous numbers. If omitted, then users from any
  /// country can participate in the poll.
  final List<String>? countryCodes;

  /// Optional. Array of 0-based identifiers of the correct answer options.
  /// Available only for polls in quiz mode which are closed or were sent (not
  /// forwarded) by the bot or to the private chat with the bot.
  final List<int>? correctOptionIds;

  /// Optional. Text that is shown when a user chooses an incorrect answer or
  /// taps on the lamp icon in a quiz-style poll, 0-200 characters
  final String? explanation;

  /// Optional. Special entities like usernames, URLs, bot commands, etc. that
  /// appear in the explanation
  final List<MessageEntity>? explanationEntities;

  /// Optional. Media added to the quiz explanation
  final PollMedia? explanationMedia;

  /// Optional. Amount of time in seconds the poll will be active after creation
  final int? openPeriod;

  /// Optional. Point in time (Unix timestamp) when the poll will be
  /// automatically closed
  final int? closeDate;

  /// Optional. Description of the poll; for polls inside the Message object
  /// only
  final String? description;

  /// Optional. Special entities like usernames, URLs, bot commands, etc. that
  /// appear in the description
  final List<MessageEntity>? descriptionEntities;

  /// Optional. Media added to the poll description; for polls inside the
  /// Message object only
  final PollMedia? media;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'question': question,
    if (questionEntities case final questionEntities?)
      'question_entities': [for (final e in questionEntities) e.toJson()],
    'options': [for (final e in options) e.toJson()],
    'total_voter_count': totalVoterCount,
    'is_closed': isClosed,
    'is_anonymous': isAnonymous,
    'type': type,
    'allows_multiple_answers': allowsMultipleAnswers,
    'allows_revoting': allowsRevoting,
    'members_only': membersOnly,
    'country_codes': ?countryCodes,
    'correct_option_ids': ?correctOptionIds,
    'explanation': ?explanation,
    if (explanationEntities case final explanationEntities?)
      'explanation_entities': [for (final e in explanationEntities) e.toJson()],
    'explanation_media': ?explanationMedia?.toJson(),
    'open_period': ?openPeriod,
    'close_date': ?closeDate,
    'description': ?description,
    if (descriptionEntities case final descriptionEntities?)
      'description_entities': [for (final e in descriptionEntities) e.toJson()],
    'media': ?media?.toJson(),
  };
}

/// Describes a task in a checklist.
final class ChecklistTask {
  /// A ChecklistTask of its fields.
  const ChecklistTask({
    required this.id,
    required this.text,
    this.textEntities,
    this.completedByUser,
    this.completedByChat,
    this.completionDate,
  });

  /// Reads a ChecklistTask from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChecklistTask.fromJson(Map<String, Object?> json) => ChecklistTask(
    id: (json['id']! as num).toInt(),
    text: json['text']! as String,
    textEntities: json['text_entities'] == null
        ? null
        : [
            for (final e in json['text_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    completedByUser: json['completed_by_user'] == null
        ? null
        : User.fromJson(json['completed_by_user']! as Map<String, Object?>),
    completedByChat: json['completed_by_chat'] == null
        ? null
        : Chat.fromJson(json['completed_by_chat']! as Map<String, Object?>),
    completionDate: json['completion_date'] == null
        ? null
        : (json['completion_date']! as num).toInt(),
  );

  /// Unique identifier of the task
  final int id;

  /// Text of the task
  final String text;

  /// Optional. Special entities that appear in the task text
  final List<MessageEntity>? textEntities;

  /// Optional. User that completed the task; omitted if the task wasn't
  /// completed by a user
  final User? completedByUser;

  /// Optional. Chat that completed the task; omitted if the task wasn't
  /// completed by a chat
  final Chat? completedByChat;

  /// Optional. Point in time (Unix timestamp) when the task was completed; 0 if
  /// the task wasn't completed
  final int? completionDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
    'completed_by_user': ?completedByUser?.toJson(),
    'completed_by_chat': ?completedByChat?.toJson(),
    'completion_date': ?completionDate,
  };
}

/// Describes a checklist.
final class Checklist {
  /// A Checklist of its fields.
  const Checklist({
    required this.title,
    required this.tasks,
    this.titleEntities,
    this.othersCanAddTasks,
    this.othersCanMarkTasksAsDone,
  });

  /// Reads a Checklist from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory Checklist.fromJson(Map<String, Object?> json) => Checklist(
    title: json['title']! as String,
    titleEntities: json['title_entities'] == null
        ? null
        : [
            for (final e in json['title_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    tasks: [
      for (final e in json['tasks']! as List<Object?>)
        ChecklistTask.fromJson(e! as Map<String, Object?>),
    ],
    othersCanAddTasks: json['others_can_add_tasks'] == null
        ? null
        : json['others_can_add_tasks']! as bool,
    othersCanMarkTasksAsDone: json['others_can_mark_tasks_as_done'] == null
        ? null
        : json['others_can_mark_tasks_as_done']! as bool,
  );

  /// Title of the checklist
  final String title;

  /// Optional. Special entities that appear in the checklist title
  final List<MessageEntity>? titleEntities;

  /// List of tasks in the checklist
  final List<ChecklistTask> tasks;

  /// Optional. True, if users other than the creator of the list can add tasks
  /// to the list
  final bool? othersCanAddTasks;

  /// Optional. True, if users other than the creator of the list can mark tasks
  /// as done or not done
  final bool? othersCanMarkTasksAsDone;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'title': title,
    if (titleEntities case final titleEntities?)
      'title_entities': [for (final e in titleEntities) e.toJson()],
    'tasks': [for (final e in tasks) e.toJson()],
    'others_can_add_tasks': ?othersCanAddTasks,
    'others_can_mark_tasks_as_done': ?othersCanMarkTasksAsDone,
  };
}

/// Describes a task to add to a checklist.
final class InputChecklistTask {
  /// An InputChecklistTask of its fields.
  const InputChecklistTask({
    required this.id,
    required this.text,
    this.parseMode,
    this.textEntities,
  });

  /// Reads an InputChecklistTask from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputChecklistTask.fromJson(Map<String, Object?> json) =>
      InputChecklistTask(
        id: (json['id']! as num).toInt(),
        text: json['text']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        textEntities: json['text_entities'] == null
            ? null
            : [
                for (final e in json['text_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
      );

  /// Unique identifier of the task; must be positive and unique among all task
  /// identifiers currently present in the checklist
  final int id;

  /// Text of the task; 1-100 characters after entities parsing
  final String text;

  /// Optional. Mode for parsing entities in the text. See formatting options
  /// for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the text, which can be
  /// specified instead of parse_mode. Currently, only bold, italic, underline,
  /// strikethrough, spoiler, custom_emoji, and date_time entities are allowed.
  final List<MessageEntity>? textEntities;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'parse_mode': ?parseMode,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
  };
}

/// Describes a checklist to create.
final class InputChecklist {
  /// An InputChecklist of its fields.
  const InputChecklist({
    required this.title,
    required this.tasks,
    this.parseMode,
    this.titleEntities,
    this.othersCanAddTasks,
    this.othersCanMarkTasksAsDone,
  });

  /// Reads an InputChecklist from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputChecklist.fromJson(Map<String, Object?> json) => InputChecklist(
    title: json['title']! as String,
    parseMode: json['parse_mode'] == null
        ? null
        : json['parse_mode']! as String,
    titleEntities: json['title_entities'] == null
        ? null
        : [
            for (final e in json['title_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    tasks: [
      for (final e in json['tasks']! as List<Object?>)
        InputChecklistTask.fromJson(e! as Map<String, Object?>),
    ],
    othersCanAddTasks: json['others_can_add_tasks'] == null
        ? null
        : json['others_can_add_tasks']! as bool,
    othersCanMarkTasksAsDone: json['others_can_mark_tasks_as_done'] == null
        ? null
        : json['others_can_mark_tasks_as_done']! as bool,
  );

  /// Title of the checklist; 1-255 characters after entities parsing
  final String title;

  /// Optional. Mode for parsing entities in the title. See formatting options
  /// for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the title, which can be
  /// specified instead of parse_mode. Currently, only bold, italic, underline,
  /// strikethrough, spoiler, custom_emoji, and date_time entities are allowed.
  final List<MessageEntity>? titleEntities;

  /// List of 1-30 tasks in the checklist
  final List<InputChecklistTask> tasks;

  /// Optional. Pass True if other users can add tasks to the checklist
  final bool? othersCanAddTasks;

  /// Optional. Pass True if other users can mark tasks as done or not done in
  /// the checklist
  final bool? othersCanMarkTasksAsDone;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'title': title,
    'parse_mode': ?parseMode,
    if (titleEntities case final titleEntities?)
      'title_entities': [for (final e in titleEntities) e.toJson()],
    'tasks': [for (final e in tasks) e.toJson()],
    'others_can_add_tasks': ?othersCanAddTasks,
    'others_can_mark_tasks_as_done': ?othersCanMarkTasksAsDone,
  };
}

/// This object represents a point on the map.
final class Location {
  /// A Location of its fields.
  const Location({
    required this.latitude,
    required this.longitude,
    this.horizontalAccuracy,
    this.livePeriod,
    this.heading,
    this.proximityAlertRadius,
  });

  /// Reads a Location from the JSON of the Bot API; unknown fields are ignored.
  factory Location.fromJson(Map<String, Object?> json) => Location(
    latitude: (json['latitude']! as num).toDouble(),
    longitude: (json['longitude']! as num).toDouble(),
    horizontalAccuracy: json['horizontal_accuracy'] == null
        ? null
        : (json['horizontal_accuracy']! as num).toDouble(),
    livePeriod: json['live_period'] == null
        ? null
        : (json['live_period']! as num).toInt(),
    heading: json['heading'] == null ? null : (json['heading']! as num).toInt(),
    proximityAlertRadius: json['proximity_alert_radius'] == null
        ? null
        : (json['proximity_alert_radius']! as num).toInt(),
  );

  /// Latitude as defined by the sender
  final double latitude;

  /// Longitude as defined by the sender
  final double longitude;

  /// Optional. The radius of uncertainty for the location, measured in meters;
  /// 0-1500
  final double? horizontalAccuracy;

  /// Optional. Time relative to the message sending date, during which the
  /// location can be updated; in seconds. For active live locations only.
  final int? livePeriod;

  /// Optional. The direction in which the user is moving, in degrees; 1-360.
  /// For active live locations only.
  final int? heading;

  /// Optional. The maximum distance for proximity alerts about approaching
  /// another chat member, in meters. For sent live locations only.
  final int? proximityAlertRadius;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'horizontal_accuracy': ?horizontalAccuracy,
    'live_period': ?livePeriod,
    'heading': ?heading,
    'proximity_alert_radius': ?proximityAlertRadius,
  };
}

/// This object represents a venue.
final class Venue {
  /// A Venue of its fields.
  const Venue({
    required this.location,
    required this.title,
    required this.address,
    this.foursquareId,
    this.foursquareType,
    this.googlePlaceId,
    this.googlePlaceType,
  });

  /// Reads a Venue from the JSON of the Bot API; unknown fields are ignored.
  factory Venue.fromJson(Map<String, Object?> json) => Venue(
    location: Location.fromJson(json['location']! as Map<String, Object?>),
    title: json['title']! as String,
    address: json['address']! as String,
    foursquareId: json['foursquare_id'] == null
        ? null
        : json['foursquare_id']! as String,
    foursquareType: json['foursquare_type'] == null
        ? null
        : json['foursquare_type']! as String,
    googlePlaceId: json['google_place_id'] == null
        ? null
        : json['google_place_id']! as String,
    googlePlaceType: json['google_place_type'] == null
        ? null
        : json['google_place_type']! as String,
  );

  /// Venue location. Can't be a live location.
  final Location location;

  /// Name of the venue
  final String title;

  /// Address of the venue
  final String address;

  /// Optional. Foursquare identifier of the venue
  final String? foursquareId;

  /// Optional. Foursquare type of the venue. (For example,
  /// “arts_entertainment/default”, “arts_entertainment/aquarium” or
  /// “food/icecream”.)
  final String? foursquareType;

  /// Optional. Google Places identifier of the venue
  final String? googlePlaceId;

  /// Optional. Google Places type of the venue. (See supported types.)
  final String? googlePlaceType;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'location': location.toJson(),
    'title': title,
    'address': address,
    'foursquare_id': ?foursquareId,
    'foursquare_type': ?foursquareType,
    'google_place_id': ?googlePlaceId,
    'google_place_type': ?googlePlaceType,
  };
}

/// Describes data sent from a Web App to the bot.
final class WebAppData {
  /// A WebAppData of its fields.
  const WebAppData({required this.data, required this.buttonText});

  /// Reads a WebAppData from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory WebAppData.fromJson(Map<String, Object?> json) => WebAppData(
    data: json['data']! as String,
    buttonText: json['button_text']! as String,
  );

  /// The data. Be aware that a bad client can send arbitrary data in this
  /// field.
  final String data;

  /// Text of the web_app keyboard button from which the Web App was opened. Be
  /// aware that a bad client can send arbitrary data in this field.
  final String buttonText;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'data': data, 'button_text': buttonText};
}

/// This object represents the content of a service message, sent whenever a
/// user in the chat triggers a proximity alert set by another user.
final class ProximityAlertTriggered {
  /// A ProximityAlertTriggered of its fields.
  const ProximityAlertTriggered({
    required this.traveler,
    required this.watcher,
    required this.distance,
  });

  /// Reads a ProximityAlertTriggered from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ProximityAlertTriggered.fromJson(Map<String, Object?> json) =>
      ProximityAlertTriggered(
        traveler: User.fromJson(json['traveler']! as Map<String, Object?>),
        watcher: User.fromJson(json['watcher']! as Map<String, Object?>),
        distance: (json['distance']! as num).toInt(),
      );

  /// User that triggered the alert
  final User traveler;

  /// User that set the alert
  final User watcher;

  /// The distance between the users
  final int distance;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'traveler': traveler.toJson(),
    'watcher': watcher.toJson(),
    'distance': distance,
  };
}

/// This object represents a service message about a change in auto-delete timer
/// settings.
final class MessageAutoDeleteTimerChanged {
  /// A MessageAutoDeleteTimerChanged of its fields.
  const MessageAutoDeleteTimerChanged({required this.messageAutoDeleteTime});

  /// Reads a MessageAutoDeleteTimerChanged from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory MessageAutoDeleteTimerChanged.fromJson(Map<String, Object?> json) =>
      MessageAutoDeleteTimerChanged(
        messageAutoDeleteTime: (json['message_auto_delete_time']! as num)
            .toInt(),
      );

  /// New auto-delete time for messages in the chat; in seconds
  final int messageAutoDeleteTime;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'message_auto_delete_time': messageAutoDeleteTime,
  };
}

/// This object contains information about the bot that was created to be
/// managed by the current bot.
final class ManagedBotCreated {
  /// A ManagedBotCreated of its fields.
  const ManagedBotCreated({required this.bot});

  /// Reads a ManagedBotCreated from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ManagedBotCreated.fromJson(Map<String, Object?> json) =>
      ManagedBotCreated(
        bot: User.fromJson(json['bot']! as Map<String, Object?>),
      );

  /// Information about the bot. The bot's token can be fetched using the method
  /// getManagedBotToken.
  final User bot;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'bot': bot.toJson()};
}

/// This object contains information about the creation, token update, or owner
/// update of a bot that is managed by the current bot.
final class ManagedBotUpdated {
  /// A ManagedBotUpdated of its fields.
  const ManagedBotUpdated({required this.user, required this.bot});

  /// Reads a ManagedBotUpdated from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ManagedBotUpdated.fromJson(Map<String, Object?> json) =>
      ManagedBotUpdated(
        user: User.fromJson(json['user']! as Map<String, Object?>),
        bot: User.fromJson(json['bot']! as Map<String, Object?>),
      );

  /// User that created the bot
  final User user;

  /// Information about the bot. The token of the bot can be fetched using the
  /// method getManagedBotToken.
  final User bot;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'user': user.toJson(), 'bot': bot.toJson()};
}

/// This object contains information about changes to a user payment
/// subscription toward the current bot.
final class BotSubscriptionUpdated {
  /// A BotSubscriptionUpdated of its fields.
  const BotSubscriptionUpdated({
    required this.user,
    required this.invoicePayload,
    required this.state,
  });

  /// Reads a BotSubscriptionUpdated from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BotSubscriptionUpdated.fromJson(Map<String, Object?> json) =>
      BotSubscriptionUpdated(
        user: User.fromJson(json['user']! as Map<String, Object?>),
        invoicePayload: json['invoice_payload']! as String,
        state: json['state']! as String,
      );

  /// User who subscribed for payments toward the bot
  final User user;

  /// Bot-specified invoice payload
  final String invoicePayload;

  /// The new state of the subscription. Currently, it can be one of “canceled”
  /// if the user canceled the subscription, “active” if the user re-enabled a
  /// previously canceled subscription, or “failed” if payment for the
  /// subscription failed.
  final String state;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'user': user.toJson(),
    'invoice_payload': invoicePayload,
    'state': state,
  };
}

/// This object describes an update about a user stopping message generation.
final class MessageGenerationStopped {
  /// A MessageGenerationStopped of its fields.
  const MessageGenerationStopped({
    required this.chat,
    required this.draftId,
    this.messageThreadId,
  });

  /// Reads a MessageGenerationStopped from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory MessageGenerationStopped.fromJson(Map<String, Object?> json) =>
      MessageGenerationStopped(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageThreadId: json['message_thread_id'] == null
            ? null
            : (json['message_thread_id']! as num).toInt(),
        draftId: (json['draft_id']! as num).toInt(),
      );

  /// Chat in which the message is generated
  final Chat chat;

  /// Optional. Unique identifier of the message thread in which the message is
  /// generated
  final int? messageThreadId;

  /// Unique identifier of the message draft which was stopped
  final int draftId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'message_thread_id': ?messageThreadId,
    'draft_id': draftId,
  };
}

/// Describes a service message about an option added to a poll.
final class PollOptionAdded {
  /// A PollOptionAdded of its fields.
  const PollOptionAdded({
    required this.optionPersistentId,
    required this.optionText,
    this.pollMessage,
    this.optionTextEntities,
  });

  /// Reads a PollOptionAdded from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PollOptionAdded.fromJson(Map<String, Object?> json) =>
      PollOptionAdded(
        pollMessage: json['poll_message'] == null
            ? null
            : MaybeInaccessibleMessage.fromJson(
                json['poll_message']! as Map<String, Object?>,
              ),
        optionPersistentId: json['option_persistent_id']! as String,
        optionText: json['option_text']! as String,
        optionTextEntities: json['option_text_entities'] == null
            ? null
            : [
                for (final e in json['option_text_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
      );

  /// Optional. Message containing the poll to which the option was added, if
  /// known. Note that the Message object in this field will not contain the
  /// reply_to_message field even if it itself is a reply.
  final MaybeInaccessibleMessage? pollMessage;

  /// Unique identifier of the added option
  final String optionPersistentId;

  /// Option text
  final String optionText;

  /// Optional. Special entities that appear in the option_text
  final List<MessageEntity>? optionTextEntities;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'poll_message': ?pollMessage?.toJson(),
    'option_persistent_id': optionPersistentId,
    'option_text': optionText,
    if (optionTextEntities case final optionTextEntities?)
      'option_text_entities': [for (final e in optionTextEntities) e.toJson()],
  };
}

/// Describes a service message about an option deleted from a poll.
final class PollOptionDeleted {
  /// A PollOptionDeleted of its fields.
  const PollOptionDeleted({
    required this.optionPersistentId,
    required this.optionText,
    this.pollMessage,
    this.optionTextEntities,
  });

  /// Reads a PollOptionDeleted from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PollOptionDeleted.fromJson(Map<String, Object?> json) =>
      PollOptionDeleted(
        pollMessage: json['poll_message'] == null
            ? null
            : MaybeInaccessibleMessage.fromJson(
                json['poll_message']! as Map<String, Object?>,
              ),
        optionPersistentId: json['option_persistent_id']! as String,
        optionText: json['option_text']! as String,
        optionTextEntities: json['option_text_entities'] == null
            ? null
            : [
                for (final e in json['option_text_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
      );

  /// Optional. Message containing the poll from which the option was deleted,
  /// if known. Note that the Message object in this field will not contain the
  /// reply_to_message field even if it itself is a reply.
  final MaybeInaccessibleMessage? pollMessage;

  /// Unique identifier of the deleted option
  final String optionPersistentId;

  /// Option text
  final String optionText;

  /// Optional. Special entities that appear in the option_text
  final List<MessageEntity>? optionTextEntities;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'poll_message': ?pollMessage?.toJson(),
    'option_persistent_id': optionPersistentId,
    'option_text': optionText,
    if (optionTextEntities case final optionTextEntities?)
      'option_text_entities': [for (final e in optionTextEntities) e.toJson()],
  };
}

/// This object represents a service message about a user boosting a chat.
final class ChatBoostAdded {
  /// A ChatBoostAdded of its fields.
  const ChatBoostAdded({required this.boostCount});

  /// Reads a ChatBoostAdded from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatBoostAdded.fromJson(Map<String, Object?> json) =>
      ChatBoostAdded(boostCount: (json['boost_count']! as num).toInt());

  /// Number of boosts added by the user
  final int boostCount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'boost_count': boostCount};
}

/// This object describes the way a background is filled based on the selected
/// colors. Currently, it can be one of
sealed class BackgroundFill {
  const BackgroundFill();

  /// Reads the member the JSON describes; an unknown one is [UnknownBackgroundFill].
  factory BackgroundFill.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'solid':
        return BackgroundFillSolid.fromJson(json);
      case 'gradient':
        return BackgroundFillGradient.fromJson(json);
      case 'freeform_gradient':
        return BackgroundFillFreeformGradient.fromJson(json);
      default:
        return UnknownBackgroundFill(json);
    }
  }

  /// The kind of BackgroundFill.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A BackgroundFill of a kind newer than the model, kept as Telegram sent it.
final class UnknownBackgroundFill extends BackgroundFill {
  /// The member [json].
  const UnknownBackgroundFill(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The background is filled using the selected color.
final class BackgroundFillSolid implements BackgroundFill {
  /// A BackgroundFillSolid of its fields.
  const BackgroundFillSolid({required this.color});

  /// Reads a BackgroundFillSolid from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BackgroundFillSolid.fromJson(Map<String, Object?> json) =>
      BackgroundFillSolid(color: (json['color']! as num).toInt());

  /// The color of the background fill in the RGB24 format
  final int color;

  @override
  String get type => 'solid';

  @override
  Map<String, Object?> toJson() => {'type': 'solid', 'color': color};
}

/// The background is a gradient fill.
final class BackgroundFillGradient implements BackgroundFill {
  /// A BackgroundFillGradient of its fields.
  const BackgroundFillGradient({
    required this.topColor,
    required this.bottomColor,
    required this.rotationAngle,
  });

  /// Reads a BackgroundFillGradient from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BackgroundFillGradient.fromJson(Map<String, Object?> json) =>
      BackgroundFillGradient(
        topColor: (json['top_color']! as num).toInt(),
        bottomColor: (json['bottom_color']! as num).toInt(),
        rotationAngle: (json['rotation_angle']! as num).toInt(),
      );

  /// Top color of the gradient in the RGB24 format
  final int topColor;

  /// Bottom color of the gradient in the RGB24 format
  final int bottomColor;

  /// Clockwise rotation angle of the background fill in degrees; 0-359
  final int rotationAngle;

  @override
  String get type => 'gradient';

  @override
  Map<String, Object?> toJson() => {
    'type': 'gradient',
    'top_color': topColor,
    'bottom_color': bottomColor,
    'rotation_angle': rotationAngle,
  };
}

/// The background is a freeform gradient that rotates after every message in
/// the chat.
final class BackgroundFillFreeformGradient implements BackgroundFill {
  /// A BackgroundFillFreeformGradient of its fields.
  const BackgroundFillFreeformGradient({required this.colors});

  /// Reads a BackgroundFillFreeformGradient from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory BackgroundFillFreeformGradient.fromJson(Map<String, Object?> json) =>
      BackgroundFillFreeformGradient(
        colors: [
          for (final e in json['colors']! as List<Object?>) (e! as num).toInt(),
        ],
      );

  /// A list of the 3 or 4 base colors that are used to generate the freeform
  /// gradient in the RGB24 format
  final List<int> colors;

  @override
  String get type => 'freeform_gradient';

  @override
  Map<String, Object?> toJson() => {
    'type': 'freeform_gradient',
    'colors': colors,
  };
}

/// This object describes the type of a background. Currently, it can be one of
sealed class BackgroundType {
  const BackgroundType();

  /// Reads the member the JSON describes; an unknown one is [UnknownBackgroundType].
  factory BackgroundType.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'fill':
        return BackgroundTypeFill.fromJson(json);
      case 'wallpaper':
        return BackgroundTypeWallpaper.fromJson(json);
      case 'pattern':
        return BackgroundTypePattern.fromJson(json);
      case 'chat_theme':
        return BackgroundTypeChatTheme.fromJson(json);
      default:
        return UnknownBackgroundType(json);
    }
  }

  /// The kind of BackgroundType.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A BackgroundType of a kind newer than the model, kept as Telegram sent it.
final class UnknownBackgroundType extends BackgroundType {
  /// The member [json].
  const UnknownBackgroundType(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The background is automatically filled based on the selected colors.
final class BackgroundTypeFill implements BackgroundType {
  /// A BackgroundTypeFill of its fields.
  const BackgroundTypeFill({
    required this.fill,
    required this.darkThemeDimming,
  });

  /// Reads a BackgroundTypeFill from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BackgroundTypeFill.fromJson(Map<String, Object?> json) =>
      BackgroundTypeFill(
        fill: BackgroundFill.fromJson(json['fill']! as Map<String, Object?>),
        darkThemeDimming: (json['dark_theme_dimming']! as num).toInt(),
      );

  /// The background fill
  final BackgroundFill fill;

  /// Dimming of the background in dark themes, as a percentage; 0-100
  final int darkThemeDimming;

  @override
  String get type => 'fill';

  @override
  Map<String, Object?> toJson() => {
    'type': 'fill',
    'fill': fill.toJson(),
    'dark_theme_dimming': darkThemeDimming,
  };
}

/// The background is a wallpaper in the JPEG format.
final class BackgroundTypeWallpaper implements BackgroundType {
  /// A BackgroundTypeWallpaper of its fields.
  const BackgroundTypeWallpaper({
    required this.document,
    required this.darkThemeDimming,
    this.isBlurred,
    this.isMoving,
  });

  /// Reads a BackgroundTypeWallpaper from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BackgroundTypeWallpaper.fromJson(Map<String, Object?> json) =>
      BackgroundTypeWallpaper(
        document: Document.fromJson(json['document']! as Map<String, Object?>),
        darkThemeDimming: (json['dark_theme_dimming']! as num).toInt(),
        isBlurred: json['is_blurred'] == null
            ? null
            : json['is_blurred']! as bool,
        isMoving: json['is_moving'] == null ? null : json['is_moving']! as bool,
      );

  /// Document with the wallpaper
  final Document document;

  /// Dimming of the background in dark themes, as a percentage; 0-100
  final int darkThemeDimming;

  /// Optional. True, if the wallpaper is downscaled to fit in a 450x450 square
  /// and then box-blurred with radius 12
  final bool? isBlurred;

  /// Optional. True, if the background moves slightly when the device is tilted
  final bool? isMoving;

  @override
  String get type => 'wallpaper';

  @override
  Map<String, Object?> toJson() => {
    'type': 'wallpaper',
    'document': document.toJson(),
    'dark_theme_dimming': darkThemeDimming,
    'is_blurred': ?isBlurred,
    'is_moving': ?isMoving,
  };
}

/// The background is a .PNG or .TGV (gzipped subset of SVG with MIME type
/// “application/x-tgwallpattern”) pattern to be combined with the background
/// fill chosen by the user.
final class BackgroundTypePattern implements BackgroundType {
  /// A BackgroundTypePattern of its fields.
  const BackgroundTypePattern({
    required this.document,
    required this.fill,
    required this.intensity,
    this.isInverted,
    this.isMoving,
  });

  /// Reads a BackgroundTypePattern from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BackgroundTypePattern.fromJson(Map<String, Object?> json) =>
      BackgroundTypePattern(
        document: Document.fromJson(json['document']! as Map<String, Object?>),
        fill: BackgroundFill.fromJson(json['fill']! as Map<String, Object?>),
        intensity: (json['intensity']! as num).toInt(),
        isInverted: json['is_inverted'] == null
            ? null
            : json['is_inverted']! as bool,
        isMoving: json['is_moving'] == null ? null : json['is_moving']! as bool,
      );

  /// Document with the pattern
  final Document document;

  /// The background fill that is combined with the pattern
  final BackgroundFill fill;

  /// Intensity of the pattern when it is shown above the filled background;
  /// 0-100
  final int intensity;

  /// Optional. True, if the background fill must be applied only to the pattern
  /// itself. All other pixels are black in this case. For dark themes only.
  final bool? isInverted;

  /// Optional. True, if the background moves slightly when the device is tilted
  final bool? isMoving;

  @override
  String get type => 'pattern';

  @override
  Map<String, Object?> toJson() => {
    'type': 'pattern',
    'document': document.toJson(),
    'fill': fill.toJson(),
    'intensity': intensity,
    'is_inverted': ?isInverted,
    'is_moving': ?isMoving,
  };
}

/// The background is taken directly from a built-in chat theme.
final class BackgroundTypeChatTheme implements BackgroundType {
  /// A BackgroundTypeChatTheme of its fields.
  const BackgroundTypeChatTheme({required this.themeName});

  /// Reads a BackgroundTypeChatTheme from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BackgroundTypeChatTheme.fromJson(Map<String, Object?> json) =>
      BackgroundTypeChatTheme(themeName: json['theme_name']! as String);

  /// Name of the chat theme, which is usually an emoji
  final String themeName;

  @override
  String get type => 'chat_theme';

  @override
  Map<String, Object?> toJson() => {
    'type': 'chat_theme',
    'theme_name': themeName,
  };
}

/// This object represents a chat background.
final class ChatBackground {
  /// A ChatBackground of its fields.
  const ChatBackground({required this.type});

  /// Reads a ChatBackground from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatBackground.fromJson(Map<String, Object?> json) => ChatBackground(
    type: BackgroundType.fromJson(json['type']! as Map<String, Object?>),
  );

  /// Type of the background
  final BackgroundType type;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'type': type.toJson()};
}

/// Describes a service message about checklist tasks marked as done or not
/// done.
final class ChecklistTasksDone {
  /// A ChecklistTasksDone of its fields.
  const ChecklistTasksDone({
    this.checklistMessage,
    this.markedAsDoneTaskIds,
    this.markedAsNotDoneTaskIds,
  });

  /// Reads a ChecklistTasksDone from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ChecklistTasksDone.fromJson(
    Map<String, Object?> json,
  ) => ChecklistTasksDone(
    checklistMessage: json['checklist_message'] == null
        ? null
        : Message.fromJson(json['checklist_message']! as Map<String, Object?>),
    markedAsDoneTaskIds: json['marked_as_done_task_ids'] == null
        ? null
        : [
            for (final e in json['marked_as_done_task_ids']! as List<Object?>)
              (e! as num).toInt(),
          ],
    markedAsNotDoneTaskIds: json['marked_as_not_done_task_ids'] == null
        ? null
        : [
            for (final e
                in json['marked_as_not_done_task_ids']! as List<Object?>)
              (e! as num).toInt(),
          ],
  );

  /// Optional. Message containing the checklist whose tasks were marked as done
  /// or not done. Note that the Message object in this field will not contain
  /// the reply_to_message field even if it itself is a reply.
  final Message? checklistMessage;

  /// Optional. Identifiers of the tasks that were marked as done
  final List<int>? markedAsDoneTaskIds;

  /// Optional. Identifiers of the tasks that were marked as not done
  final List<int>? markedAsNotDoneTaskIds;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'checklist_message': ?checklistMessage?.toJson(),
    'marked_as_done_task_ids': ?markedAsDoneTaskIds,
    'marked_as_not_done_task_ids': ?markedAsNotDoneTaskIds,
  };
}

/// Describes a service message about tasks added to a checklist.
final class ChecklistTasksAdded {
  /// A ChecklistTasksAdded of its fields.
  const ChecklistTasksAdded({required this.tasks, this.checklistMessage});

  /// Reads a ChecklistTasksAdded from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ChecklistTasksAdded.fromJson(Map<String, Object?> json) =>
      ChecklistTasksAdded(
        checklistMessage: json['checklist_message'] == null
            ? null
            : Message.fromJson(
                json['checklist_message']! as Map<String, Object?>,
              ),
        tasks: [
          for (final e in json['tasks']! as List<Object?>)
            ChecklistTask.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Optional. Message containing the checklist to which the tasks were added.
  /// Note that the Message object in this field will not contain the
  /// reply_to_message field even if it itself is a reply.
  final Message? checklistMessage;

  /// List of tasks added to the checklist
  final List<ChecklistTask> tasks;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'checklist_message': ?checklistMessage?.toJson(),
    'tasks': [for (final e in tasks) e.toJson()],
  };
}

/// Describes a service message about a chat or a bot being added to a
/// community.
final class CommunityChatAdded {
  /// A CommunityChatAdded of its fields.
  const CommunityChatAdded({required this.community});

  /// Reads a CommunityChatAdded from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory CommunityChatAdded.fromJson(Map<String, Object?> json) =>
      CommunityChatAdded(
        community: Community.fromJson(
          json['community']! as Map<String, Object?>,
        ),
      );

  /// The new community to which the chat or the bot belongs
  final Community community;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'community': community.toJson()};
}

/// Describes a service message about a chat being joined by a user from a
/// community.
final class CommunityChatJoined {
  /// A CommunityChatJoined of its fields.
  const CommunityChatJoined({required this.community});

  /// Reads a CommunityChatJoined from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory CommunityChatJoined.fromJson(Map<String, Object?> json) =>
      CommunityChatJoined(
        community: Community.fromJson(
          json['community']! as Map<String, Object?>,
        ),
      );

  /// The community from which the chat was joined
  final Community community;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'community': community.toJson()};
}

/// Describes a service message about a chat or a bot being removed from a
/// community. Currently holds no information.
final class CommunityChatRemoved {
  /// A CommunityChatRemoved of its fields.
  const CommunityChatRemoved();

  /// Reads a CommunityChatRemoved from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory CommunityChatRemoved.fromJson(Map<String, Object?> _) =>
      const CommunityChatRemoved();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents a service message about a new forum topic created in
/// the chat.
final class ForumTopicCreated {
  /// A ForumTopicCreated of its fields.
  const ForumTopicCreated({
    required this.name,
    required this.iconColor,
    this.iconCustomEmojiId,
    this.isNameImplicit,
  });

  /// Reads a ForumTopicCreated from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ForumTopicCreated.fromJson(Map<String, Object?> json) =>
      ForumTopicCreated(
        name: json['name']! as String,
        iconColor: (json['icon_color']! as num).toInt(),
        iconCustomEmojiId: json['icon_custom_emoji_id'] == null
            ? null
            : json['icon_custom_emoji_id']! as String,
        isNameImplicit: json['is_name_implicit'] == null
            ? null
            : json['is_name_implicit']! as bool,
      );

  /// Name of the topic
  final String name;

  /// Color of the topic icon in RGB format
  final int iconColor;

  /// Optional. Unique identifier of the custom emoji shown as the topic icon
  final String? iconCustomEmojiId;

  /// Optional. True, if the name of the topic wasn't specified explicitly by
  /// its creator and likely needs to be changed by the bot
  final bool? isNameImplicit;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': name,
    'icon_color': iconColor,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
    'is_name_implicit': ?isNameImplicit,
  };
}

/// This object represents a service message about a forum topic closed in the
/// chat. Currently holds no information.
final class ForumTopicClosed {
  /// A ForumTopicClosed of its fields.
  const ForumTopicClosed();

  /// Reads a ForumTopicClosed from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ForumTopicClosed.fromJson(Map<String, Object?> _) =>
      const ForumTopicClosed();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents a service message about an edited forum topic.
final class ForumTopicEdited {
  /// A ForumTopicEdited of its fields.
  const ForumTopicEdited({this.name, this.iconCustomEmojiId});

  /// Reads a ForumTopicEdited from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ForumTopicEdited.fromJson(Map<String, Object?> json) =>
      ForumTopicEdited(
        name: json['name'] == null ? null : json['name']! as String,
        iconCustomEmojiId: json['icon_custom_emoji_id'] == null
            ? null
            : json['icon_custom_emoji_id']! as String,
      );

  /// Optional. New name of the topic, if it was edited
  final String? name;

  /// Optional. New identifier of the custom emoji shown as the topic icon, if
  /// it was edited; an empty string if the icon was removed
  final String? iconCustomEmojiId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': ?name,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
  };
}

/// This object represents a service message about a forum topic reopened in the
/// chat. Currently holds no information.
final class ForumTopicReopened {
  /// A ForumTopicReopened of its fields.
  const ForumTopicReopened();

  /// Reads a ForumTopicReopened from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ForumTopicReopened.fromJson(Map<String, Object?> _) =>
      const ForumTopicReopened();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents a service message about the General forum topic
/// hidden in the chat. Currently holds no information.
final class GeneralForumTopicHidden {
  /// A GeneralForumTopicHidden of its fields.
  const GeneralForumTopicHidden();

  /// Reads a GeneralForumTopicHidden from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory GeneralForumTopicHidden.fromJson(Map<String, Object?> _) =>
      const GeneralForumTopicHidden();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents a service message about the General forum topic
/// unhidden in the chat. Currently holds no information.
final class GeneralForumTopicUnhidden {
  /// A GeneralForumTopicUnhidden of its fields.
  const GeneralForumTopicUnhidden();

  /// Reads a GeneralForumTopicUnhidden from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory GeneralForumTopicUnhidden.fromJson(Map<String, Object?> _) =>
      const GeneralForumTopicUnhidden();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object contains information about a user that was shared with the bot
/// using a KeyboardButtonRequestUsers button.
final class SharedUser {
  /// A SharedUser of its fields.
  const SharedUser({
    required this.userId,
    this.firstName,
    this.lastName,
    this.username,
    this.photo,
  });

  /// Reads a SharedUser from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SharedUser.fromJson(Map<String, Object?> json) => SharedUser(
    userId: (json['user_id']! as num).toInt(),
    firstName: json['first_name'] == null
        ? null
        : json['first_name']! as String,
    lastName: json['last_name'] == null ? null : json['last_name']! as String,
    username: json['username'] == null ? null : json['username']! as String,
    photo: json['photo'] == null
        ? null
        : [
            for (final e in json['photo']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
  );

  /// Identifier of the shared user. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so
  /// 64-bit integers or double-precision float types are safe for storing these
  /// identifiers. The bot may not have access to the user and could be unable
  /// to use this identifier, unless the user is already known to the bot by
  /// some other means.
  final int userId;

  /// Optional. First name of the user, if the name was requested by the bot
  final String? firstName;

  /// Optional. Last name of the user, if the name was requested by the bot
  final String? lastName;

  /// Optional. Username of the user, if the username was requested by the bot
  final String? username;

  /// Optional. Available sizes of the chat photo, if the photo was requested by
  /// the bot
  final List<PhotoSize>? photo;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'user_id': userId,
    'first_name': ?firstName,
    'last_name': ?lastName,
    'username': ?username,
    if (photo case final photo?) 'photo': [for (final e in photo) e.toJson()],
  };
}

/// This object contains information about the users whose identifiers were
/// shared with the bot using a KeyboardButtonRequestUsers button.
final class UsersShared {
  /// An UsersShared of its fields.
  const UsersShared({required this.requestId, required this.users});

  /// Reads an UsersShared from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UsersShared.fromJson(Map<String, Object?> json) => UsersShared(
    requestId: (json['request_id']! as num).toInt(),
    users: [
      for (final e in json['users']! as List<Object?>)
        SharedUser.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Identifier of the request
  final int requestId;

  /// Information about users shared with the bot
  final List<SharedUser> users;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'request_id': requestId,
    'users': [for (final e in users) e.toJson()],
  };
}

/// This object contains information about a chat that was shared with the bot
/// using a KeyboardButtonRequestChat button.
final class ChatShared {
  /// A ChatShared of its fields.
  const ChatShared({
    required this.requestId,
    required this.chatId,
    this.title,
    this.username,
    this.photo,
  });

  /// Reads a ChatShared from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatShared.fromJson(Map<String, Object?> json) => ChatShared(
    requestId: (json['request_id']! as num).toInt(),
    chatId: (json['chat_id']! as num).toInt(),
    title: json['title'] == null ? null : json['title']! as String,
    username: json['username'] == null ? null : json['username']! as String,
    photo: json['photo'] == null
        ? null
        : [
            for (final e in json['photo']! as List<Object?>)
              PhotoSize.fromJson(e! as Map<String, Object?>),
          ],
  );

  /// Identifier of the request
  final int requestId;

  /// Identifier of the shared chat. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// 64-bit integer or double-precision float type is safe for storing this
  /// identifier. The bot may not have access to the chat and could be unable to
  /// use this identifier, unless the chat is already known to the bot by some
  /// other means.
  final int chatId;

  /// Optional. Title of the chat, if the title was requested by the bot
  final String? title;

  /// Optional. Username of the chat, if the username was requested by the bot
  /// and available
  final String? username;

  /// Optional. Available sizes of the chat photo, if the photo was requested by
  /// the bot
  final List<PhotoSize>? photo;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'request_id': requestId,
    'chat_id': chatId,
    'title': ?title,
    'username': ?username,
    if (photo case final photo?) 'photo': [for (final e in photo) e.toJson()],
  };
}

/// This object represents a service message about a user allowing a bot to
/// write messages after adding it to the attachment menu, launching a Web App
/// from a link, or accepting an explicit request from a Web App sent by the
/// method requestWriteAccess, or about a user being invited to the private chat
/// with the bot by the owner of the bot.
final class WriteAccessAllowed {
  /// A WriteAccessAllowed of its fields.
  const WriteAccessAllowed({
    this.fromRequest,
    this.webAppName,
    this.fromAttachmentMenu,
    this.inviter,
  });

  /// Reads a WriteAccessAllowed from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory WriteAccessAllowed.fromJson(Map<String, Object?> json) =>
      WriteAccessAllowed(
        fromRequest: json['from_request'] == null
            ? null
            : json['from_request']! as bool,
        webAppName: json['web_app_name'] == null
            ? null
            : json['web_app_name']! as String,
        fromAttachmentMenu: json['from_attachment_menu'] == null
            ? null
            : json['from_attachment_menu']! as bool,
        inviter: json['inviter'] == null
            ? null
            : User.fromJson(json['inviter']! as Map<String, Object?>),
      );

  /// Optional. True, if the access was granted after the user accepted an
  /// explicit request from a Web App sent by the method requestWriteAccess
  final bool? fromRequest;

  /// Optional. Name of the Web App, if the access was granted when the Web App
  /// was launched from a link
  final String? webAppName;

  /// Optional. True, if the access was granted when the bot was added to the
  /// attachment or side menu
  final bool? fromAttachmentMenu;

  /// Optional. The owner of the bot, if the access was granted when the owner
  /// invited the user to the private chat with the bot. Bot owners can invite
  /// up to 10 users at once by pressing the link
  /// https://t.me/botinvite/&lt;bot_username&gt;.
  final User? inviter;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'from_request': ?fromRequest,
    'web_app_name': ?webAppName,
    'from_attachment_menu': ?fromAttachmentMenu,
    'inviter': ?inviter?.toJson(),
  };
}

/// This object represents a service message about a video chat scheduled in the
/// chat.
final class VideoChatScheduled {
  /// A VideoChatScheduled of its fields.
  const VideoChatScheduled({required this.startDate});

  /// Reads a VideoChatScheduled from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory VideoChatScheduled.fromJson(Map<String, Object?> json) =>
      VideoChatScheduled(startDate: (json['start_date']! as num).toInt());

  /// Point in time (Unix timestamp) when the video chat is supposed to be
  /// started by a chat administrator
  final int startDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'start_date': startDate};
}

/// This object represents a service message about a video chat started in the
/// chat. Currently holds no information.
final class VideoChatStarted {
  /// A VideoChatStarted of its fields.
  const VideoChatStarted();

  /// Reads a VideoChatStarted from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory VideoChatStarted.fromJson(Map<String, Object?> _) =>
      const VideoChatStarted();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents a service message about a video chat ended in the
/// chat.
final class VideoChatEnded {
  /// A VideoChatEnded of its fields.
  const VideoChatEnded({required this.duration});

  /// Reads a VideoChatEnded from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory VideoChatEnded.fromJson(Map<String, Object?> json) =>
      VideoChatEnded(duration: (json['duration']! as num).toInt());

  /// Video chat duration in seconds
  final int duration;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'duration': duration};
}

/// This object represents a service message about new members invited to a
/// video chat.
final class VideoChatParticipantsInvited {
  /// A VideoChatParticipantsInvited of its fields.
  const VideoChatParticipantsInvited({required this.users});

  /// Reads a VideoChatParticipantsInvited from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory VideoChatParticipantsInvited.fromJson(Map<String, Object?> json) =>
      VideoChatParticipantsInvited(
        users: [
          for (final e in json['users']! as List<Object?>)
            User.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// New members that were invited to the video chat
  final List<User> users;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'users': [for (final e in users) e.toJson()],
  };
}

/// Describes a service message about a change in the price of paid messages
/// within a chat.
final class PaidMessagePriceChanged {
  /// A PaidMessagePriceChanged of its fields.
  const PaidMessagePriceChanged({required this.paidMessageStarCount});

  /// Reads a PaidMessagePriceChanged from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory PaidMessagePriceChanged.fromJson(Map<String, Object?> json) =>
      PaidMessagePriceChanged(
        paidMessageStarCount: (json['paid_message_star_count']! as num).toInt(),
      );

  /// The new number of Telegram Stars that must be paid by non-administrator
  /// users of the supergroup chat for each sent message
  final int paidMessageStarCount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'paid_message_star_count': paidMessageStarCount,
  };
}

/// Describes a service message about a change in the price of direct messages
/// sent to a channel chat.
final class DirectMessagePriceChanged {
  /// A DirectMessagePriceChanged of its fields.
  const DirectMessagePriceChanged({
    required this.areDirectMessagesEnabled,
    this.directMessageStarCount,
  });

  /// Reads a DirectMessagePriceChanged from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory DirectMessagePriceChanged.fromJson(Map<String, Object?> json) =>
      DirectMessagePriceChanged(
        areDirectMessagesEnabled: json['are_direct_messages_enabled']! as bool,
        directMessageStarCount: json['direct_message_star_count'] == null
            ? null
            : (json['direct_message_star_count']! as num).toInt(),
      );

  /// True, if direct messages are enabled for the channel chat; False otherwise
  final bool areDirectMessagesEnabled;

  /// Optional. The new number of Telegram Stars that must be paid by users for
  /// each direct message sent to the channel. Does not apply to users who have
  /// been exempted by administrators. Defaults to 0.
  final int? directMessageStarCount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'are_direct_messages_enabled': areDirectMessagesEnabled,
    'direct_message_star_count': ?directMessageStarCount,
  };
}

/// Describes a service message about the approval of a suggested post.
final class SuggestedPostApproved {
  /// A SuggestedPostApproved of its fields.
  const SuggestedPostApproved({
    required this.sendDate,
    this.suggestedPostMessage,
    this.price,
  });

  /// Reads a SuggestedPostApproved from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory SuggestedPostApproved.fromJson(Map<String, Object?> json) =>
      SuggestedPostApproved(
        suggestedPostMessage: json['suggested_post_message'] == null
            ? null
            : Message.fromJson(
                json['suggested_post_message']! as Map<String, Object?>,
              ),
        price: json['price'] == null
            ? null
            : SuggestedPostPrice.fromJson(
                json['price']! as Map<String, Object?>,
              ),
        sendDate: (json['send_date']! as num).toInt(),
      );

  /// Optional. Message containing the suggested post. Note that the Message
  /// object in this field will not contain the reply_to_message field even if
  /// it itself is a reply.
  final Message? suggestedPostMessage;

  /// Optional. Amount paid for the post
  final SuggestedPostPrice? price;

  /// Date when the post will be published
  final int sendDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'suggested_post_message': ?suggestedPostMessage?.toJson(),
    'price': ?price?.toJson(),
    'send_date': sendDate,
  };
}

/// Describes a service message about the failed approval of a suggested post.
/// Currently, only caused by insufficient user funds at the time of approval.
final class SuggestedPostApprovalFailed {
  /// A SuggestedPostApprovalFailed of its fields.
  const SuggestedPostApprovalFailed({
    required this.price,
    this.suggestedPostMessage,
  });

  /// Reads a SuggestedPostApprovalFailed from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory SuggestedPostApprovalFailed.fromJson(Map<String, Object?> json) =>
      SuggestedPostApprovalFailed(
        suggestedPostMessage: json['suggested_post_message'] == null
            ? null
            : Message.fromJson(
                json['suggested_post_message']! as Map<String, Object?>,
              ),
        price: SuggestedPostPrice.fromJson(
          json['price']! as Map<String, Object?>,
        ),
      );

  /// Optional. Message containing the suggested post whose approval has failed.
  /// Note that the Message object in this field will not contain the
  /// reply_to_message field even if it itself is a reply.
  final Message? suggestedPostMessage;

  /// Expected price of the post
  final SuggestedPostPrice price;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'suggested_post_message': ?suggestedPostMessage?.toJson(),
    'price': price.toJson(),
  };
}

/// Describes a service message about the rejection of a suggested post.
final class SuggestedPostDeclined {
  /// A SuggestedPostDeclined of its fields.
  const SuggestedPostDeclined({this.suggestedPostMessage, this.comment});

  /// Reads a SuggestedPostDeclined from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory SuggestedPostDeclined.fromJson(Map<String, Object?> json) =>
      SuggestedPostDeclined(
        suggestedPostMessage: json['suggested_post_message'] == null
            ? null
            : Message.fromJson(
                json['suggested_post_message']! as Map<String, Object?>,
              ),
        comment: json['comment'] == null ? null : json['comment']! as String,
      );

  /// Optional. Message containing the suggested post. Note that the Message
  /// object in this field will not contain the reply_to_message field even if
  /// it itself is a reply.
  final Message? suggestedPostMessage;

  /// Optional. Comment with which the post was declined
  final String? comment;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'suggested_post_message': ?suggestedPostMessage?.toJson(),
    'comment': ?comment,
  };
}

/// Describes a service message about a successful payment for a suggested post.
final class SuggestedPostPaid {
  /// A SuggestedPostPaid of its fields.
  const SuggestedPostPaid({
    required this.currency,
    this.suggestedPostMessage,
    this.amount,
    this.starAmount,
  });

  /// Reads a SuggestedPostPaid from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SuggestedPostPaid.fromJson(Map<String, Object?> json) =>
      SuggestedPostPaid(
        suggestedPostMessage: json['suggested_post_message'] == null
            ? null
            : Message.fromJson(
                json['suggested_post_message']! as Map<String, Object?>,
              ),
        currency: json['currency']! as String,
        amount: json['amount'] == null
            ? null
            : (json['amount']! as num).toInt(),
        starAmount: json['star_amount'] == null
            ? null
            : StarAmount.fromJson(json['star_amount']! as Map<String, Object?>),
      );

  /// Optional. Message containing the suggested post. Note that the Message
  /// object in this field will not contain the reply_to_message field even if
  /// it itself is a reply.
  final Message? suggestedPostMessage;

  /// Currency in which the payment was made. Currently, one of “XTR” for
  /// Telegram Stars or “TON” for TON grams.
  final String currency;

  /// Optional. The amount of the currency that was received by the channel in
  /// nanograms; for payments in TON grams only
  final int? amount;

  /// Optional. The amount of Telegram Stars that was received by the channel;
  /// for payments in Telegram Stars only
  final StarAmount? starAmount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'suggested_post_message': ?suggestedPostMessage?.toJson(),
    'currency': currency,
    'amount': ?amount,
    'star_amount': ?starAmount?.toJson(),
  };
}

/// Describes a service message about a payment refund for a suggested post.
final class SuggestedPostRefunded {
  /// A SuggestedPostRefunded of its fields.
  const SuggestedPostRefunded({
    required this.reason,
    this.suggestedPostMessage,
  });

  /// Reads a SuggestedPostRefunded from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory SuggestedPostRefunded.fromJson(Map<String, Object?> json) =>
      SuggestedPostRefunded(
        suggestedPostMessage: json['suggested_post_message'] == null
            ? null
            : Message.fromJson(
                json['suggested_post_message']! as Map<String, Object?>,
              ),
        reason: json['reason']! as String,
      );

  /// Optional. Message containing the suggested post. Note that the Message
  /// object in this field will not contain the reply_to_message field even if
  /// it itself is a reply.
  final Message? suggestedPostMessage;

  /// Reason for the refund. Currently, one of “post_deleted” if the post was
  /// deleted within 24 hours of being posted or removed from scheduled messages
  /// without being posted, or “payment_refunded” if the payer refunded their
  /// payment.
  final String reason;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'suggested_post_message': ?suggestedPostMessage?.toJson(),
    'reason': reason,
  };
}

/// Describes a service message about the sender of the message using a link of
/// the other user, which allows sending messages to the user without paying
/// Telegram Stars. Currently holds no information.
final class PaidMessagesWaived {
  /// A PaidMessagesWaived of its fields.
  const PaidMessagesWaived();

  /// Reads a PaidMessagesWaived from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory PaidMessagesWaived.fromJson(Map<String, Object?> _) =>
      const PaidMessagesWaived();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// Describes a service message about a transfer with a TON wallet.
final class TonWalletTransfer {
  /// A TonWalletTransfer of its fields.
  const TonWalletTransfer({
    required this.transactionId,
    required this.peerAddress,
    required this.amount,
    this.comment,
  });

  /// Reads a TonWalletTransfer from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory TonWalletTransfer.fromJson(Map<String, Object?> json) =>
      TonWalletTransfer(
        transactionId: json['transaction_id']! as String,
        peerAddress: json['peer_address']! as String,
        amount: json['amount']! as String,
        comment: json['comment'] == null ? null : json['comment']! as String,
      );

  /// Unique identifier of the transaction; may be empty if the transfer hasn't
  /// been sent yet
  final String transactionId;

  /// Address of the transfer peer in the TON blockchain
  final String peerAddress;

  /// The amount of transferred cryptocurrency, in the smallest units of the
  /// cryptocurrency, as a decimal number; negative for outgoing transfers
  final String amount;

  /// Optional. Comment added to the transfer; omitted if the comment is
  /// encrypted
  final String? comment;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'transaction_id': transactionId,
    'peer_address': peerAddress,
    'amount': amount,
    'comment': ?comment,
  };
}

/// This object represents a service message about the creation of a scheduled
/// giveaway.
final class GiveawayCreated {
  /// A GiveawayCreated of its fields.
  const GiveawayCreated({this.prizeStarCount});

  /// Reads a GiveawayCreated from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory GiveawayCreated.fromJson(Map<String, Object?> json) =>
      GiveawayCreated(
        prizeStarCount: json['prize_star_count'] == null
            ? null
            : (json['prize_star_count']! as num).toInt(),
      );

  /// Optional. The number of Telegram Stars to be split between giveaway
  /// winners; for Telegram Star giveaways only
  final int? prizeStarCount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'prize_star_count': ?prizeStarCount};
}

/// This object represents a message about a scheduled giveaway.
final class Giveaway {
  /// A Giveaway of its fields.
  const Giveaway({
    required this.chats,
    required this.winnersSelectionDate,
    required this.winnerCount,
    this.onlyNewMembers,
    this.hasPublicWinners,
    this.prizeDescription,
    this.countryCodes,
    this.prizeStarCount,
    this.premiumSubscriptionMonthCount,
  });

  /// Reads a Giveaway from the JSON of the Bot API; unknown fields are ignored.
  factory Giveaway.fromJson(Map<String, Object?> json) => Giveaway(
    chats: [
      for (final e in json['chats']! as List<Object?>)
        Chat.fromJson(e! as Map<String, Object?>),
    ],
    winnersSelectionDate: (json['winners_selection_date']! as num).toInt(),
    winnerCount: (json['winner_count']! as num).toInt(),
    onlyNewMembers: json['only_new_members'] == null
        ? null
        : json['only_new_members']! as bool,
    hasPublicWinners: json['has_public_winners'] == null
        ? null
        : json['has_public_winners']! as bool,
    prizeDescription: json['prize_description'] == null
        ? null
        : json['prize_description']! as String,
    countryCodes: json['country_codes'] == null
        ? null
        : [
            for (final e in json['country_codes']! as List<Object?>)
              e! as String,
          ],
    prizeStarCount: json['prize_star_count'] == null
        ? null
        : (json['prize_star_count']! as num).toInt(),
    premiumSubscriptionMonthCount:
        json['premium_subscription_month_count'] == null
        ? null
        : (json['premium_subscription_month_count']! as num).toInt(),
  );

  /// The list of chats which the user must join to participate in the giveaway
  final List<Chat> chats;

  /// Point in time (Unix timestamp) when winners of the giveaway will be
  /// selected
  final int winnersSelectionDate;

  /// The number of users who are supposed to be selected as winners of the
  /// giveaway
  final int winnerCount;

  /// Optional. True, if only users who join the chats after the giveaway
  /// started should be eligible to win
  final bool? onlyNewMembers;

  /// Optional. True, if the list of giveaway winners will be visible to
  /// everyone
  final bool? hasPublicWinners;

  /// Optional. Description of an additional giveaway prize
  final String? prizeDescription;

  /// Optional. A list of two-letter ISO 3166-1 alpha-2 country codes indicating
  /// the countries from which eligible users for the giveaway must come. If
  /// empty, then all users can participate in the giveaway. Users with a phone
  /// number that was bought on Fragment can always participate in giveaways.
  final List<String>? countryCodes;

  /// Optional. The number of Telegram Stars to be split between giveaway
  /// winners; for Telegram Star giveaways only
  final int? prizeStarCount;

  /// Optional. The number of months the Telegram Premium subscription won from
  /// the giveaway will be active for; for Telegram Premium giveaways only
  final int? premiumSubscriptionMonthCount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chats': [for (final e in chats) e.toJson()],
    'winners_selection_date': winnersSelectionDate,
    'winner_count': winnerCount,
    'only_new_members': ?onlyNewMembers,
    'has_public_winners': ?hasPublicWinners,
    'prize_description': ?prizeDescription,
    'country_codes': ?countryCodes,
    'prize_star_count': ?prizeStarCount,
    'premium_subscription_month_count': ?premiumSubscriptionMonthCount,
  };
}

/// This object represents a message about the completion of a giveaway with
/// public winners.
final class GiveawayWinners {
  /// A GiveawayWinners of its fields.
  const GiveawayWinners({
    required this.chat,
    required this.giveawayMessageId,
    required this.winnersSelectionDate,
    required this.winnerCount,
    required this.winners,
    this.additionalChatCount,
    this.prizeStarCount,
    this.premiumSubscriptionMonthCount,
    this.unclaimedPrizeCount,
    this.onlyNewMembers,
    this.wasRefunded,
    this.prizeDescription,
  });

  /// Reads a GiveawayWinners from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory GiveawayWinners.fromJson(Map<String, Object?> json) =>
      GiveawayWinners(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        giveawayMessageId: (json['giveaway_message_id']! as num).toInt(),
        winnersSelectionDate: (json['winners_selection_date']! as num).toInt(),
        winnerCount: (json['winner_count']! as num).toInt(),
        winners: [
          for (final e in json['winners']! as List<Object?>)
            User.fromJson(e! as Map<String, Object?>),
        ],
        additionalChatCount: json['additional_chat_count'] == null
            ? null
            : (json['additional_chat_count']! as num).toInt(),
        prizeStarCount: json['prize_star_count'] == null
            ? null
            : (json['prize_star_count']! as num).toInt(),
        premiumSubscriptionMonthCount:
            json['premium_subscription_month_count'] == null
            ? null
            : (json['premium_subscription_month_count']! as num).toInt(),
        unclaimedPrizeCount: json['unclaimed_prize_count'] == null
            ? null
            : (json['unclaimed_prize_count']! as num).toInt(),
        onlyNewMembers: json['only_new_members'] == null
            ? null
            : json['only_new_members']! as bool,
        wasRefunded: json['was_refunded'] == null
            ? null
            : json['was_refunded']! as bool,
        prizeDescription: json['prize_description'] == null
            ? null
            : json['prize_description']! as String,
      );

  /// The chat that created the giveaway
  final Chat chat;

  /// Identifier of the message with the giveaway in the chat
  final int giveawayMessageId;

  /// Point in time (Unix timestamp) when winners of the giveaway were selected
  final int winnersSelectionDate;

  /// Total number of winners in the giveaway
  final int winnerCount;

  /// List of up to 100 winners of the giveaway
  final List<User> winners;

  /// Optional. The number of other chats the user had to join in order to be
  /// eligible for the giveaway
  final int? additionalChatCount;

  /// Optional. The number of Telegram Stars that were split between giveaway
  /// winners; for Telegram Star giveaways only
  final int? prizeStarCount;

  /// Optional. The number of months the Telegram Premium subscription won from
  /// the giveaway will be active for; for Telegram Premium giveaways only
  final int? premiumSubscriptionMonthCount;

  /// Optional. Number of undistributed prizes
  final int? unclaimedPrizeCount;

  /// Optional. True, if only users who had joined the chats after the giveaway
  /// started were eligible to win
  final bool? onlyNewMembers;

  /// Optional. True, if the giveaway was canceled because the payment for it
  /// was refunded
  final bool? wasRefunded;

  /// Optional. Description of an additional giveaway prize
  final String? prizeDescription;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'giveaway_message_id': giveawayMessageId,
    'winners_selection_date': winnersSelectionDate,
    'winner_count': winnerCount,
    'winners': [for (final e in winners) e.toJson()],
    'additional_chat_count': ?additionalChatCount,
    'prize_star_count': ?prizeStarCount,
    'premium_subscription_month_count': ?premiumSubscriptionMonthCount,
    'unclaimed_prize_count': ?unclaimedPrizeCount,
    'only_new_members': ?onlyNewMembers,
    'was_refunded': ?wasRefunded,
    'prize_description': ?prizeDescription,
  };
}

/// This object represents a service message about the completion of a giveaway
/// without public winners.
final class GiveawayCompleted {
  /// A GiveawayCompleted of its fields.
  const GiveawayCompleted({
    required this.winnerCount,
    this.unclaimedPrizeCount,
    this.giveawayMessage,
    this.isStarGiveaway,
  });

  /// Reads a GiveawayCompleted from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory GiveawayCompleted.fromJson(Map<String, Object?> json) =>
      GiveawayCompleted(
        winnerCount: (json['winner_count']! as num).toInt(),
        unclaimedPrizeCount: json['unclaimed_prize_count'] == null
            ? null
            : (json['unclaimed_prize_count']! as num).toInt(),
        giveawayMessage: json['giveaway_message'] == null
            ? null
            : Message.fromJson(
                json['giveaway_message']! as Map<String, Object?>,
              ),
        isStarGiveaway: json['is_star_giveaway'] == null
            ? null
            : json['is_star_giveaway']! as bool,
      );

  /// Number of winners in the giveaway
  final int winnerCount;

  /// Optional. Number of undistributed prizes
  final int? unclaimedPrizeCount;

  /// Optional. Message with the giveaway that was completed, if it wasn't
  /// deleted
  final Message? giveawayMessage;

  /// Optional. True, if the giveaway is a Telegram Star giveaway. Otherwise,
  /// currently, the giveaway is a Telegram Premium giveaway.
  final bool? isStarGiveaway;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'winner_count': winnerCount,
    'unclaimed_prize_count': ?unclaimedPrizeCount,
    'giveaway_message': ?giveawayMessage?.toJson(),
    'is_star_giveaway': ?isStarGiveaway,
  };
}

/// Describes the options used for link preview generation.
final class LinkPreviewOptions {
  /// A LinkPreviewOptions of its fields.
  const LinkPreviewOptions({
    this.isDisabled,
    this.url,
    this.preferSmallMedia,
    this.preferLargeMedia,
    this.showAboveText,
  });

  /// Reads a LinkPreviewOptions from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory LinkPreviewOptions.fromJson(Map<String, Object?> json) =>
      LinkPreviewOptions(
        isDisabled: json['is_disabled'] == null
            ? null
            : json['is_disabled']! as bool,
        url: json['url'] == null ? null : json['url']! as String,
        preferSmallMedia: json['prefer_small_media'] == null
            ? null
            : json['prefer_small_media']! as bool,
        preferLargeMedia: json['prefer_large_media'] == null
            ? null
            : json['prefer_large_media']! as bool,
        showAboveText: json['show_above_text'] == null
            ? null
            : json['show_above_text']! as bool,
      );

  /// Optional. True, if the link preview is disabled
  final bool? isDisabled;

  /// Optional. URL to use for the link preview. If empty, then the first URL
  /// found in the message text will be used.
  final String? url;

  /// Optional. True, if the media in the link preview is supposed to be shrunk;
  /// ignored if the URL isn't explicitly specified or media size change isn't
  /// supported for the preview
  final bool? preferSmallMedia;

  /// Optional. True, if the media in the link preview is supposed to be
  /// enlarged; ignored if the URL isn't explicitly specified or media size
  /// change isn't supported for the preview
  final bool? preferLargeMedia;

  /// Optional. True, if the link preview must be shown above the message text;
  /// otherwise, the link preview will be shown below the message text
  final bool? showAboveText;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'is_disabled': ?isDisabled,
    'url': ?url,
    'prefer_small_media': ?preferSmallMedia,
    'prefer_large_media': ?preferLargeMedia,
    'show_above_text': ?showAboveText,
  };
}

/// Describes the price of a suggested post.
final class SuggestedPostPrice {
  /// A SuggestedPostPrice of its fields.
  const SuggestedPostPrice({required this.currency, required this.amount});

  /// Reads a SuggestedPostPrice from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory SuggestedPostPrice.fromJson(Map<String, Object?> json) =>
      SuggestedPostPrice(
        currency: json['currency']! as String,
        amount: (json['amount']! as num).toInt(),
      );

  /// Currency in which the post will be paid. Currently, must be one of “XTR”
  /// for Telegram Stars or “TON” for TON grams.
  final String currency;

  /// The amount of the currency that will be paid for the post in the smallest
  /// units of the currency, i.e. Telegram Stars or nanograms. Currently, price
  /// in Telegram Stars must be between 5 and 100000, and price in nanograms
  /// must be between 10000000 and 10000000000000.
  final int amount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'currency': currency, 'amount': amount};
}

/// Contains information about a suggested post.
final class SuggestedPostInfo {
  /// A SuggestedPostInfo of its fields.
  const SuggestedPostInfo({required this.state, this.price, this.sendDate});

  /// Reads a SuggestedPostInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SuggestedPostInfo.fromJson(Map<String, Object?> json) =>
      SuggestedPostInfo(
        state: json['state']! as String,
        price: json['price'] == null
            ? null
            : SuggestedPostPrice.fromJson(
                json['price']! as Map<String, Object?>,
              ),
        sendDate: json['send_date'] == null
            ? null
            : (json['send_date']! as num).toInt(),
      );

  /// State of the suggested post. Currently, it can be one of “pending”,
  /// “approved”, “declined”.
  final String state;

  /// Optional. Proposed price of the post. If the field is omitted, then the
  /// post is unpaid.
  final SuggestedPostPrice? price;

  /// Optional. Proposed send date of the post. If the field is omitted, then
  /// the post can be published at any time within 30 days at the sole
  /// discretion of the user or administrator who approves it.
  final int? sendDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'state': state,
    'price': ?price?.toJson(),
    'send_date': ?sendDate,
  };
}

/// Contains parameters of a post that is being suggested by the bot.
final class SuggestedPostParameters {
  /// A SuggestedPostParameters of its fields.
  const SuggestedPostParameters({this.price, this.sendDate});

  /// Reads a SuggestedPostParameters from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory SuggestedPostParameters.fromJson(Map<String, Object?> json) =>
      SuggestedPostParameters(
        price: json['price'] == null
            ? null
            : SuggestedPostPrice.fromJson(
                json['price']! as Map<String, Object?>,
              ),
        sendDate: json['send_date'] == null
            ? null
            : (json['send_date']! as num).toInt(),
      );

  /// Optional. Proposed price for the post. If the field is omitted, then the
  /// post is unpaid.
  final SuggestedPostPrice? price;

  /// Optional. Proposed send date of the post. If specified, then the date must
  /// be between 300 seconds and 2678400 seconds (30 days) in the future. If the
  /// field is omitted, then the post can be published at any time within 30
  /// days at the sole discretion of the user who approves it.
  final int? sendDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'price': ?price?.toJson(),
    'send_date': ?sendDate,
  };
}

/// Describes a topic of a direct messages chat.
final class DirectMessagesTopic {
  /// A DirectMessagesTopic of its fields.
  const DirectMessagesTopic({required this.topicId, this.user});

  /// Reads a DirectMessagesTopic from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory DirectMessagesTopic.fromJson(Map<String, Object?> json) =>
      DirectMessagesTopic(
        topicId: (json['topic_id']! as num).toInt(),
        user: json['user'] == null
            ? null
            : User.fromJson(json['user']! as Map<String, Object?>),
      );

  /// Unique identifier of the topic. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// 64-bit integer or double-precision float type is safe for storing this
  /// identifier.
  final int topicId;

  /// Optional. Information about the user that created the topic. Currently, it
  /// is always present.
  final User? user;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'topic_id': topicId,
    'user': ?user?.toJson(),
  };
}

/// This object represents a user's profile pictures.
final class UserProfilePhotos {
  /// An UserProfilePhotos of its fields.
  const UserProfilePhotos({required this.totalCount, required this.photos});

  /// Reads an UserProfilePhotos from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory UserProfilePhotos.fromJson(Map<String, Object?> json) =>
      UserProfilePhotos(
        totalCount: (json['total_count']! as num).toInt(),
        photos: [
          for (final e in json['photos']! as List<Object?>)
            [
              for (final e in e! as List<Object?>)
                PhotoSize.fromJson(e! as Map<String, Object?>),
            ],
        ],
      );

  /// Total number of profile pictures the target user has
  final int totalCount;

  /// Requested profile pictures (in up to 4 sizes each)
  final List<List<PhotoSize>> photos;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'total_count': totalCount,
    'photos': [
      for (final e in photos) [for (final e in e) e.toJson()],
    ],
  };
}

/// This object represents the audios displayed on a user's profile.
final class UserProfileAudios {
  /// An UserProfileAudios of its fields.
  const UserProfileAudios({required this.totalCount, required this.audios});

  /// Reads an UserProfileAudios from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory UserProfileAudios.fromJson(Map<String, Object?> json) =>
      UserProfileAudios(
        totalCount: (json['total_count']! as num).toInt(),
        audios: [
          for (final e in json['audios']! as List<Object?>)
            Audio.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Total number of profile audios for the target user
  final int totalCount;

  /// Requested profile audios
  final List<Audio> audios;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'total_count': totalCount,
    'audios': [for (final e in audios) e.toJson()],
  };
}

/// This object represents a file ready to be downloaded. The file can be
/// downloaded via the link
/// https://api.telegram.org/file/bot&lt;token&gt;/&lt;file_path&gt;. It is
/// guaranteed that the link will be valid for at least 1 hour. When the link
/// expires, a new one can be requested by calling getFile.
///
/// The maximum file size to download is 20 MB
final class File {
  /// A File of its fields.
  const File({
    required this.fileId,
    required this.fileUniqueId,
    this.fileSize,
    this.filePath,
  });

  /// Reads a File from the JSON of the Bot API; unknown fields are ignored.
  factory File.fromJson(Map<String, Object?> json) => File(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    fileSize: json['file_size'] == null
        ? null
        : (json['file_size']! as num).toInt(),
    filePath: json['file_path'] == null ? null : json['file_path']! as String,
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// Optional. File size in bytes. It can be bigger than 2^31 and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this value.
  final int? fileSize;

  /// Optional. File path. Use
  /// https://api.telegram.org/file/bot&lt;token&gt;/&lt;file_path&gt; to get
  /// the file.
  final String? filePath;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'file_size': ?fileSize,
    'file_path': ?filePath,
  };
}

/// Describes a Web App.
final class WebAppInfo {
  /// A WebAppInfo of its fields.
  const WebAppInfo({required this.url});

  /// Reads a WebAppInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory WebAppInfo.fromJson(Map<String, Object?> json) =>
      WebAppInfo(url: json['url']! as String);

  /// An HTTPS URL of a Web App to be opened with additional data as specified
  /// in Initializing Web Apps
  final String url;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'url': url};
}

/// This object represents a custom keyboard with reply options (see
/// Introduction to bots for details and examples). Not supported in channels
/// and for messages sent on behalf of a business account.
final class ReplyKeyboardMarkup implements ReplyMarkup {
  /// A ReplyKeyboardMarkup of its fields.
  const ReplyKeyboardMarkup({
    required this.keyboard,
    this.isPersistent,
    this.resizeKeyboard,
    this.oneTimeKeyboard,
    this.inputFieldPlaceholder,
    this.selective,
    this.forceReply,
  });

  /// Reads a ReplyKeyboardMarkup from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ReplyKeyboardMarkup.fromJson(Map<String, Object?> json) =>
      ReplyKeyboardMarkup(
        keyboard: [
          for (final e in json['keyboard']! as List<Object?>)
            [
              for (final e in e! as List<Object?>)
                KeyboardButton.fromJson(e! as Map<String, Object?>),
            ],
        ],
        isPersistent: json['is_persistent'] == null
            ? null
            : json['is_persistent']! as bool,
        resizeKeyboard: json['resize_keyboard'] == null
            ? null
            : json['resize_keyboard']! as bool,
        oneTimeKeyboard: json['one_time_keyboard'] == null
            ? null
            : json['one_time_keyboard']! as bool,
        inputFieldPlaceholder: json['input_field_placeholder'] == null
            ? null
            : json['input_field_placeholder']! as String,
        selective: json['selective'] == null
            ? null
            : json['selective']! as bool,
        forceReply: json['force_reply'] == null
            ? null
            : json['force_reply']! as bool,
      );

  /// Array of button rows, each represented by an Array of KeyboardButton
  /// objects
  final List<List<KeyboardButton>> keyboard;

  /// Optional. Requests clients to always show the keyboard when the regular
  /// keyboard is hidden. Defaults to False, in which case the custom keyboard
  /// can be hidden and opened with a keyboard icon.
  final bool? isPersistent;

  /// Optional. Requests clients to resize the keyboard vertically for optimal
  /// fit (e.g., make the keyboard smaller if there are just two rows of
  /// buttons). Defaults to False, in which case the custom keyboard is always
  /// of the same height as the app's standard keyboard.
  final bool? resizeKeyboard;

  /// Optional. Requests clients to hide the keyboard as soon as it's been used.
  /// The keyboard will still be available, but clients will automatically
  /// display the usual letter-keyboard in the chat - the user can press a
  /// special button in the input field to see the custom keyboard again.
  /// Defaults to False.
  final bool? oneTimeKeyboard;

  /// Optional. The placeholder to be shown in the input field when the keyboard
  /// is active; 1-64 characters
  final String? inputFieldPlaceholder;

  /// Optional. Use this parameter if you want to show the keyboard to specific
  /// users only. Targets: 1) users that are @mentioned in the text of the
  /// Message object; 2) if the bot's message is a reply to a message in the
  /// same chat and forum topic, sender of the original message.Example: A user
  /// requests to change the bot's language, and the bot replies to the request
  /// with a keyboard to select the new language. Other users in the group don't
  /// see the keyboard.
  final bool? selective;

  /// Optional. Pass True if the reply interface must be shown to the user, as
  /// if they had manually selected the bot's message and tapped 'Reply'
  final bool? forceReply;

  @override
  Map<String, Object?> toJson() => {
    'keyboard': [
      for (final e in keyboard) [for (final e in e) e.toJson()],
    ],
    'is_persistent': ?isPersistent,
    'resize_keyboard': ?resizeKeyboard,
    'one_time_keyboard': ?oneTimeKeyboard,
    'input_field_placeholder': ?inputFieldPlaceholder,
    'selective': ?selective,
    'force_reply': ?forceReply,
  };
}

/// This object represents one button of the reply keyboard. At most one of the
/// fields other than text, icon_custom_emoji_id, and style must be used to
/// specify the type of the button. For simple text buttons, String can be used
/// instead of this object to specify the button text.
final class KeyboardButton {
  /// A KeyboardButton of its fields.
  const KeyboardButton({
    required this.text,
    this.iconCustomEmojiId,
    this.style,
    this.requestUsers,
    this.requestChat,
    this.requestManagedBot,
    this.requestContact,
    this.requestLocation,
    this.requestPoll,
    this.webApp,
  });

  /// Reads a KeyboardButton from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory KeyboardButton.fromJson(Map<String, Object?> json) => KeyboardButton(
    text: json['text']! as String,
    iconCustomEmojiId: json['icon_custom_emoji_id'] == null
        ? null
        : json['icon_custom_emoji_id']! as String,
    style: json['style'] == null ? null : json['style']! as String,
    requestUsers: json['request_users'] == null
        ? null
        : KeyboardButtonRequestUsers.fromJson(
            json['request_users']! as Map<String, Object?>,
          ),
    requestChat: json['request_chat'] == null
        ? null
        : KeyboardButtonRequestChat.fromJson(
            json['request_chat']! as Map<String, Object?>,
          ),
    requestManagedBot: json['request_managed_bot'] == null
        ? null
        : KeyboardButtonRequestManagedBot.fromJson(
            json['request_managed_bot']! as Map<String, Object?>,
          ),
    requestContact: json['request_contact'] == null
        ? null
        : json['request_contact']! as bool,
    requestLocation: json['request_location'] == null
        ? null
        : json['request_location']! as bool,
    requestPoll: json['request_poll'] == null
        ? null
        : KeyboardButtonPollType.fromJson(
            json['request_poll']! as Map<String, Object?>,
          ),
    webApp: json['web_app'] == null
        ? null
        : WebAppInfo.fromJson(json['web_app']! as Map<String, Object?>),
  );

  /// Text of the button. If none of the fields other than text,
  /// icon_custom_emoji_id, and style are used, it will be sent as a message
  /// when the button is pressed.
  final String text;

  /// Optional. Unique identifier of the custom emoji shown before the text of
  /// the button. Can only be used by bots that purchased additional usernames
  /// on Fragment or in the messages directly sent by the bot to private, group
  /// and supergroup chats if the owner of the bot has a Telegram Premium
  /// subscription.
  final String? iconCustomEmojiId;

  /// Optional. Style of the button. Must be one of “danger” (red), “success”
  /// (green) or “primary” (blue). If omitted, then an app-specific style is
  /// used.
  final String? style;

  /// Optional. If specified, pressing the button will open a list of suitable
  /// users. Identifiers of selected users will be sent to the bot in a
  /// “users_shared” service message. Available in private chats only.
  final KeyboardButtonRequestUsers? requestUsers;

  /// Optional. If specified, pressing the button will open a list of suitable
  /// chats. Tapping on a chat will send its identifier to the bot in a
  /// “chat_shared” service message. Available in private chats only.
  final KeyboardButtonRequestChat? requestChat;

  /// Optional. If specified, pressing the button will ask the user to create
  /// and share a bot that will be managed by the current bot. Available for
  /// bots that enabled management of other bots in the @BotFather Mini App or
  /// using the parameter can_manage_bots of the method setMySettings. Available
  /// in private chats only.
  final KeyboardButtonRequestManagedBot? requestManagedBot;

  /// Optional. If True, the user's phone number will be sent as a contact when
  /// the button is pressed. Available in private chats only.
  final bool? requestContact;

  /// Optional. If True, the user's current location will be sent when the
  /// button is pressed. Available in private chats only.
  final bool? requestLocation;

  /// Optional. If specified, the user will be asked to create a poll and send
  /// it to the bot when the button is pressed. Available in private chats only.
  final KeyboardButtonPollType? requestPoll;

  /// Optional. If specified, the described Web App will be launched when the
  /// button is pressed. The Web App will be able to send a “web_app_data”
  /// service message. Available in private chats only.
  final WebAppInfo? webApp;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
    'style': ?style,
    'request_users': ?requestUsers?.toJson(),
    'request_chat': ?requestChat?.toJson(),
    'request_managed_bot': ?requestManagedBot?.toJson(),
    'request_contact': ?requestContact,
    'request_location': ?requestLocation,
    'request_poll': ?requestPoll?.toJson(),
    'web_app': ?webApp?.toJson(),
  };
}

/// This object defines the criteria used to request suitable users. Information
/// about the selected users will be shared with the bot when the corresponding
/// button is pressed. More about requesting users »
final class KeyboardButtonRequestUsers {
  /// A KeyboardButtonRequestUsers of its fields.
  const KeyboardButtonRequestUsers({
    required this.requestId,
    this.userIsBot,
    this.userIsPremium,
    this.maxQuantity,
    this.requestName,
    this.requestUsername,
    this.requestPhoto,
  });

  /// Reads a KeyboardButtonRequestUsers from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory KeyboardButtonRequestUsers.fromJson(Map<String, Object?> json) =>
      KeyboardButtonRequestUsers(
        requestId: (json['request_id']! as num).toInt(),
        userIsBot: json['user_is_bot'] == null
            ? null
            : json['user_is_bot']! as bool,
        userIsPremium: json['user_is_premium'] == null
            ? null
            : json['user_is_premium']! as bool,
        maxQuantity: json['max_quantity'] == null
            ? null
            : (json['max_quantity']! as num).toInt(),
        requestName: json['request_name'] == null
            ? null
            : json['request_name']! as bool,
        requestUsername: json['request_username'] == null
            ? null
            : json['request_username']! as bool,
        requestPhoto: json['request_photo'] == null
            ? null
            : json['request_photo']! as bool,
      );

  /// Signed 32-bit identifier of the request that will be received back in the
  /// UsersShared object. Must be unique within the message.
  final int requestId;

  /// Optional. Pass True to request bots, pass False to request regular users.
  /// If not specified, no additional restrictions are applied.
  final bool? userIsBot;

  /// Optional. Pass True to request premium users, pass False to request
  /// non-premium users. If not specified, no additional restrictions are
  /// applied.
  final bool? userIsPremium;

  /// Optional. The maximum number of users to be selected; 1-10. Defaults to 1.
  final int? maxQuantity;

  /// Optional. Pass True to request the users' first and last names
  final bool? requestName;

  /// Optional. Pass True to request the users' usernames
  final bool? requestUsername;

  /// Optional. Pass True to request the users' photos
  final bool? requestPhoto;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'request_id': requestId,
    'user_is_bot': ?userIsBot,
    'user_is_premium': ?userIsPremium,
    'max_quantity': ?maxQuantity,
    'request_name': ?requestName,
    'request_username': ?requestUsername,
    'request_photo': ?requestPhoto,
  };
}

/// This object defines the criteria used to request a suitable chat.
/// Information about the selected chat will be shared with the bot when the
/// corresponding button is pressed. The bot will be granted the requested
/// rights in the chat if appropriate. More about requesting chats ».
final class KeyboardButtonRequestChat {
  /// A KeyboardButtonRequestChat of its fields.
  const KeyboardButtonRequestChat({
    required this.requestId,
    required this.chatIsChannel,
    this.chatIsForum,
    this.chatHasUsername,
    this.chatIsCreated,
    this.userAdministratorRights,
    this.botAdministratorRights,
    this.botIsMember,
    this.requestTitle,
    this.requestUsername,
    this.requestPhoto,
  });

  /// Reads a KeyboardButtonRequestChat from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory KeyboardButtonRequestChat.fromJson(Map<String, Object?> json) =>
      KeyboardButtonRequestChat(
        requestId: (json['request_id']! as num).toInt(),
        chatIsChannel: json['chat_is_channel']! as bool,
        chatIsForum: json['chat_is_forum'] == null
            ? null
            : json['chat_is_forum']! as bool,
        chatHasUsername: json['chat_has_username'] == null
            ? null
            : json['chat_has_username']! as bool,
        chatIsCreated: json['chat_is_created'] == null
            ? null
            : json['chat_is_created']! as bool,
        userAdministratorRights: json['user_administrator_rights'] == null
            ? null
            : ChatAdministratorRights.fromJson(
                json['user_administrator_rights']! as Map<String, Object?>,
              ),
        botAdministratorRights: json['bot_administrator_rights'] == null
            ? null
            : ChatAdministratorRights.fromJson(
                json['bot_administrator_rights']! as Map<String, Object?>,
              ),
        botIsMember: json['bot_is_member'] == null
            ? null
            : json['bot_is_member']! as bool,
        requestTitle: json['request_title'] == null
            ? null
            : json['request_title']! as bool,
        requestUsername: json['request_username'] == null
            ? null
            : json['request_username']! as bool,
        requestPhoto: json['request_photo'] == null
            ? null
            : json['request_photo']! as bool,
      );

  /// Signed 32-bit identifier of the request, which will be received back in
  /// the ChatShared object. Must be unique within the message.
  final int requestId;

  /// Pass True to request a channel chat, pass False to request a group or a
  /// supergroup chat
  final bool chatIsChannel;

  /// Optional. Pass True to request a forum supergroup, pass False to request a
  /// non-forum chat. If not specified, no additional restrictions are applied.
  final bool? chatIsForum;

  /// Optional. Pass True to request a supergroup or a channel with a username,
  /// pass False to request a chat without a username. If not specified, no
  /// additional restrictions are applied.
  final bool? chatHasUsername;

  /// Optional. Pass True to request a chat owned by the user. Otherwise, no
  /// additional restrictions are applied.
  final bool? chatIsCreated;

  /// Optional. A JSON-serialized object listing the required administrator
  /// rights of the user in the chat. The rights must be a superset of
  /// bot_administrator_rights. If not specified, no additional restrictions are
  /// applied.
  final ChatAdministratorRights? userAdministratorRights;

  /// Optional. A JSON-serialized object listing the required administrator
  /// rights of the bot in the chat. The rights must be a subset of
  /// user_administrator_rights. If not specified, no additional restrictions
  /// are applied.
  final ChatAdministratorRights? botAdministratorRights;

  /// Optional. Pass True to request a chat with the bot as a member. Otherwise,
  /// no additional restrictions are applied.
  final bool? botIsMember;

  /// Optional. Pass True to request the chat's title
  final bool? requestTitle;

  /// Optional. Pass True to request the chat's username
  final bool? requestUsername;

  /// Optional. Pass True to request the chat's photo
  final bool? requestPhoto;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'request_id': requestId,
    'chat_is_channel': chatIsChannel,
    'chat_is_forum': ?chatIsForum,
    'chat_has_username': ?chatHasUsername,
    'chat_is_created': ?chatIsCreated,
    'user_administrator_rights': ?userAdministratorRights?.toJson(),
    'bot_administrator_rights': ?botAdministratorRights?.toJson(),
    'bot_is_member': ?botIsMember,
    'request_title': ?requestTitle,
    'request_username': ?requestUsername,
    'request_photo': ?requestPhoto,
  };
}

/// This object defines the parameters for the creation of a managed bot.
/// Information about the created bot will be shared with the bot using the
/// update managed_bot and a Message with the field managed_bot_created.
final class KeyboardButtonRequestManagedBot {
  /// A KeyboardButtonRequestManagedBot of its fields.
  const KeyboardButtonRequestManagedBot({
    required this.requestId,
    this.suggestedName,
    this.suggestedUsername,
  });

  /// Reads a KeyboardButtonRequestManagedBot from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory KeyboardButtonRequestManagedBot.fromJson(Map<String, Object?> json) =>
      KeyboardButtonRequestManagedBot(
        requestId: (json['request_id']! as num).toInt(),
        suggestedName: json['suggested_name'] == null
            ? null
            : json['suggested_name']! as String,
        suggestedUsername: json['suggested_username'] == null
            ? null
            : json['suggested_username']! as String,
      );

  /// Signed 32-bit identifier of the request. Must be unique within the
  /// message.
  final int requestId;

  /// Optional. Suggested name for the bot
  final String? suggestedName;

  /// Optional. Suggested username for the bot. The username must end with
  /// “bot”. If the user creating the bot has a Telegram Premium subscription,
  /// then the username can also end with “agent”, “ai”, “app”, “game”, or
  /// “gay”; in this case, the username will be assigned to the bot as a
  /// secondary username, and a regular username ending with “bot” will be
  /// assigned to the bot automatically.
  final String? suggestedUsername;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'request_id': requestId,
    'suggested_name': ?suggestedName,
    'suggested_username': ?suggestedUsername,
  };
}

/// This object represents the type of a poll, which is allowed to be created
/// and sent when the corresponding button is pressed.
final class KeyboardButtonPollType {
  /// A KeyboardButtonPollType of its fields.
  const KeyboardButtonPollType({this.type});

  /// Reads a KeyboardButtonPollType from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory KeyboardButtonPollType.fromJson(Map<String, Object?> json) =>
      KeyboardButtonPollType(
        type: json['type'] == null ? null : json['type']! as String,
      );

  /// Optional. If quiz is passed, the user will be allowed to create only polls
  /// in the quiz mode. If regular is passed, only regular polls will be
  /// allowed. Otherwise, the user will be allowed to create a poll of any type.
  final String? type;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'type': ?type};
}

/// Upon receiving a message with this object, Telegram clients will remove the
/// current custom keyboard and display the default letter-keyboard. By default,
/// custom keyboards are displayed until a new keyboard is sent by a bot. An
/// exception is made for one-time keyboards that are hidden immediately after
/// the user presses a button (see ReplyKeyboardMarkup). Not supported in
/// channels and for messages sent on behalf of a business account.
final class ReplyKeyboardRemove implements ReplyMarkup {
  /// A ReplyKeyboardRemove of its fields.
  const ReplyKeyboardRemove({required this.removeKeyboard, this.selective});

  /// Reads a ReplyKeyboardRemove from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ReplyKeyboardRemove.fromJson(Map<String, Object?> json) =>
      ReplyKeyboardRemove(
        removeKeyboard: json['remove_keyboard']! as bool,
        selective: json['selective'] == null
            ? null
            : json['selective']! as bool,
      );

  /// Requests clients to remove the custom keyboard (the user will not be able
  /// to summon this keyboard; if you want to hide the keyboard from sight but
  /// keep it accessible, use one_time_keyboard in ReplyKeyboardMarkup)
  final bool removeKeyboard;

  /// Optional. Use this parameter if you want to remove the keyboard for
  /// specific users only. Targets: 1) users that are @mentioned in the text of
  /// the Message object; 2) if the bot's message is a reply to a message in the
  /// same chat and forum topic, sender of the original message.Example: A user
  /// votes in a poll, and the bot returns a confirmation message in reply to
  /// the vote and removes the keyboard for that user, while still showing the
  /// keyboard with poll options to users who haven't voted yet.
  final bool? selective;

  @override
  Map<String, Object?> toJson() => {
    'remove_keyboard': removeKeyboard,
    'selective': ?selective,
  };
}

/// This object represents an inline keyboard that appears right next to the
/// message it belongs to.
final class InlineKeyboardMarkup implements ReplyMarkup {
  /// An InlineKeyboardMarkup of its fields.
  const InlineKeyboardMarkup({required this.inlineKeyboard, this.forceReply});

  /// Reads an InlineKeyboardMarkup from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InlineKeyboardMarkup.fromJson(Map<String, Object?> json) =>
      InlineKeyboardMarkup(
        inlineKeyboard: [
          for (final e in json['inline_keyboard']! as List<Object?>)
            [
              for (final e in e! as List<Object?>)
                InlineKeyboardButton.fromJson(e! as Map<String, Object?>),
            ],
        ],
        forceReply: json['force_reply'] == null
            ? null
            : json['force_reply']! as bool,
      );

  /// Array of button rows, each represented by an Array of InlineKeyboardButton
  /// objects
  final List<List<InlineKeyboardButton>> inlineKeyboard;

  /// Optional. Pass True if the reply interface must be shown to the user, as
  /// if they had manually selected the bot's message and tapped 'Reply'. The
  /// value of the field can't be changed when the inline keyboard is edited.
  final bool? forceReply;

  @override
  Map<String, Object?> toJson() => {
    'inline_keyboard': [
      for (final e in inlineKeyboard) [for (final e in e) e.toJson()],
    ],
    'force_reply': ?forceReply,
  };
}

/// This object represents one button of an inline keyboard. Exactly one of the
/// fields other than text, icon_custom_emoji_id, and style must be used to
/// specify the type of the button.
final class InlineKeyboardButton {
  /// An InlineKeyboardButton of its fields.
  const InlineKeyboardButton({
    required this.text,
    this.iconCustomEmojiId,
    this.style,
    this.url,
    this.callbackData,
    this.webApp,
    this.loginUrl,
    this.switchInlineQuery,
    this.switchInlineQueryCurrentChat,
    this.switchInlineQueryChosenChat,
    this.copyText,
    this.callbackGame,
    this.pay,
    this.disabled,
  });

  /// Reads an InlineKeyboardButton from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InlineKeyboardButton.fromJson(
    Map<String, Object?> json,
  ) => InlineKeyboardButton(
    text: json['text']! as String,
    iconCustomEmojiId: json['icon_custom_emoji_id'] == null
        ? null
        : json['icon_custom_emoji_id']! as String,
    style: json['style'] == null ? null : json['style']! as String,
    url: json['url'] == null ? null : json['url']! as String,
    callbackData: json['callback_data'] == null
        ? null
        : json['callback_data']! as String,
    webApp: json['web_app'] == null
        ? null
        : WebAppInfo.fromJson(json['web_app']! as Map<String, Object?>),
    loginUrl: json['login_url'] == null
        ? null
        : LoginUrl.fromJson(json['login_url']! as Map<String, Object?>),
    switchInlineQuery: json['switch_inline_query'] == null
        ? null
        : json['switch_inline_query']! as String,
    switchInlineQueryCurrentChat:
        json['switch_inline_query_current_chat'] == null
        ? null
        : json['switch_inline_query_current_chat']! as String,
    switchInlineQueryChosenChat: json['switch_inline_query_chosen_chat'] == null
        ? null
        : SwitchInlineQueryChosenChat.fromJson(
            json['switch_inline_query_chosen_chat']! as Map<String, Object?>,
          ),
    copyText: json['copy_text'] == null
        ? null
        : CopyTextButton.fromJson(json['copy_text']! as Map<String, Object?>),
    callbackGame: json['callback_game'] == null
        ? null
        : CallbackGame.fromJson(json['callback_game']! as Map<String, Object?>),
    pay: json['pay'] == null ? null : json['pay']! as bool,
    disabled: json['disabled'] == null
        ? null
        : DisabledButton.fromJson(json['disabled']! as Map<String, Object?>),
  );

  /// Label text on the button
  final String text;

  /// Optional. Unique identifier of the custom emoji shown before the text of
  /// the button. Can only be used by bots that purchased additional usernames
  /// on Fragment or in the messages directly sent by the bot to private, group
  /// and supergroup chats if the owner of the bot has a Telegram Premium
  /// subscription.
  final String? iconCustomEmojiId;

  /// Optional. Style of the button. Must be one of “danger” (red), “success”
  /// (green) or “primary” (blue). If omitted, then an app-specific style is
  /// used.
  final String? style;

  /// Optional. HTTP or tg:// URL to be opened when the button is pressed. Links
  /// tg://user?id=&lt;user_id&gt; can be used to mention a user by their
  /// identifier without using a username, if this is allowed by their privacy
  /// settings.
  final String? url;

  /// Optional. Data to be sent in a callback query to the bot when the button
  /// is pressed, 1-64 bytes
  final String? callbackData;

  /// Optional. Description of the Web App that will be launched when the user
  /// presses the button. The Web App will be able to send an arbitrary message
  /// on behalf of the user using the method answerWebAppQuery. Available only
  /// in private chats between a user and the bot. Not supported for messages
  /// sent on behalf of a business account and ephemeral messages.
  final WebAppInfo? webApp;

  /// Optional. An HTTPS URL used to automatically authorize the user. Can be
  /// used as a replacement for the Telegram Login Widget. Not supported for
  /// ephemeral messages.
  final LoginUrl? loginUrl;

  /// Optional. If set, pressing the button will prompt the user to select one
  /// of their chats, open that chat and insert the bot's username and the
  /// specified inline query in the input field. May be empty, in which case
  /// just the bot's username will be inserted. Not supported for messages sent
  /// in channel direct messages chats and on behalf of a business account.
  final String? switchInlineQuery;

  /// Optional. If set, pressing the button will insert the bot's username and
  /// the specified inline query in the current chat's input field. May be
  /// empty, in which case only the bot's username will be inserted.This offers
  /// a quick way for the user to open your bot in inline mode in the same chat
  /// - good for selecting something from multiple options. Not supported in
  /// channels and for messages sent in channel direct messages chats and on
  /// behalf of a business account.
  final String? switchInlineQueryCurrentChat;

  /// Optional. If set, pressing the button will prompt the user to select one
  /// of their chats of the specified type, open that chat and insert the bot's
  /// username and the specified inline query in the input field. Not supported
  /// for messages sent in channel direct messages chats and on behalf of a
  /// business account.
  final SwitchInlineQueryChosenChat? switchInlineQueryChosenChat;

  /// Optional. Description of the button that copies the specified text to the
  /// clipboard
  final CopyTextButton? copyText;

  /// Optional. Description of the game that will be launched when the user
  /// presses the button.NOTE: This type of button must always be the first
  /// button in the first row.
  final CallbackGame? callbackGame;

  /// Optional. Specify True to send a Pay button. Substrings “” and “XTR” in
  /// the button's text will be replaced with a Telegram Star icon.NOTE: This
  /// type of button must always be the first button in the first row and can
  /// only be used in invoice messages.
  final bool? pay;

  /// Optional. If set, then the button is disabled and does nothing
  final DisabledButton? disabled;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'text': text,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
    'style': ?style,
    'url': ?url,
    'callback_data': ?callbackData,
    'web_app': ?webApp?.toJson(),
    'login_url': ?loginUrl?.toJson(),
    'switch_inline_query': ?switchInlineQuery,
    'switch_inline_query_current_chat': ?switchInlineQueryCurrentChat,
    'switch_inline_query_chosen_chat': ?switchInlineQueryChosenChat?.toJson(),
    'copy_text': ?copyText?.toJson(),
    'callback_game': ?callbackGame?.toJson(),
    'pay': ?pay,
    'disabled': ?disabled?.toJson(),
  };
}

/// This object represents a parameter of the inline keyboard button used to
/// automatically authorize a user. It serves as a great replacement for the
/// Telegram Login Widget when the user is coming from Telegram. All the user
/// needs to do is tap/click a button and confirm that they want to log in:
///
/// Sample bot: @DiscussBot
final class LoginUrl {
  /// A LoginUrl of its fields.
  const LoginUrl({
    required this.url,
    this.forwardText,
    this.botUsername,
    this.requestWriteAccess,
  });

  /// Reads a LoginUrl from the JSON of the Bot API; unknown fields are ignored.
  factory LoginUrl.fromJson(Map<String, Object?> json) => LoginUrl(
    url: json['url']! as String,
    forwardText: json['forward_text'] == null
        ? null
        : json['forward_text']! as String,
    botUsername: json['bot_username'] == null
        ? null
        : json['bot_username']! as String,
    requestWriteAccess: json['request_write_access'] == null
        ? null
        : json['request_write_access']! as bool,
  );

  /// An HTTPS URL to be opened with user authorization data added to the query
  /// string when the button is pressed. If the user refuses to provide
  /// authorization data, the original URL without information about the user
  /// will be opened. The data added is the same as described in Receiving
  /// authorization data.NOTE: You must always check the hash of the received
  /// data to verify the authentication and the integrity of the data as
  /// described in Checking authorization.
  final String url;

  /// Optional. New text of the button in forwarded messages
  final String? forwardText;

  /// Optional. Username of a bot, which will be used for user authorization;
  /// not supported in RichMessageButton. See Setting up a bot for more details.
  /// If not specified, the current bot's username will be assumed. The url's
  /// domain must be the same as the domain linked with the bot. See Linking
  /// your domain to the bot for more details.
  final String? botUsername;

  /// Optional. Pass True to request the permission for your bot to send
  /// messages to the user
  final bool? requestWriteAccess;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'url': url,
    'forward_text': ?forwardText,
    'bot_username': ?botUsername,
    'request_write_access': ?requestWriteAccess,
  };
}

/// This object represents an inline button that switches the current user to
/// inline mode in a chosen chat, with an optional default inline query.
final class SwitchInlineQueryChosenChat {
  /// A SwitchInlineQueryChosenChat of its fields.
  const SwitchInlineQueryChosenChat({
    this.query,
    this.allowUserChats,
    this.allowBotChats,
    this.allowGroupChats,
    this.allowChannelChats,
  });

  /// Reads a SwitchInlineQueryChosenChat from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory SwitchInlineQueryChosenChat.fromJson(Map<String, Object?> json) =>
      SwitchInlineQueryChosenChat(
        query: json['query'] == null ? null : json['query']! as String,
        allowUserChats: json['allow_user_chats'] == null
            ? null
            : json['allow_user_chats']! as bool,
        allowBotChats: json['allow_bot_chats'] == null
            ? null
            : json['allow_bot_chats']! as bool,
        allowGroupChats: json['allow_group_chats'] == null
            ? null
            : json['allow_group_chats']! as bool,
        allowChannelChats: json['allow_channel_chats'] == null
            ? null
            : json['allow_channel_chats']! as bool,
      );

  /// Optional. The default inline query to be inserted in the input field. If
  /// left empty, only the bot's username will be inserted.
  final String? query;

  /// Optional. True, if private chats with users can be chosen
  final bool? allowUserChats;

  /// Optional. True, if private chats with bots can be chosen
  final bool? allowBotChats;

  /// Optional. True, if group and supergroup chats can be chosen
  final bool? allowGroupChats;

  /// Optional. True, if channel chats can be chosen
  final bool? allowChannelChats;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'query': ?query,
    'allow_user_chats': ?allowUserChats,
    'allow_bot_chats': ?allowBotChats,
    'allow_group_chats': ?allowGroupChats,
    'allow_channel_chats': ?allowChannelChats,
  };
}

/// This object represents an inline keyboard button that copies specified text
/// to the clipboard.
final class CopyTextButton {
  /// A CopyTextButton of its fields.
  const CopyTextButton({required this.text});

  /// Reads a CopyTextButton from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory CopyTextButton.fromJson(Map<String, Object?> json) =>
      CopyTextButton(text: json['text']! as String);

  /// The text to be copied to the clipboard; 1-256 characters
  final String text;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'text': text};
}

/// This object represents a disabled button which does nothing. Currently holds
/// no information.
final class DisabledButton {
  /// A DisabledButton of its fields.
  const DisabledButton();

  /// Reads a DisabledButton from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory DisabledButton.fromJson(Map<String, Object?> _) =>
      const DisabledButton();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents an incoming callback query from a callback button in
/// an inline keyboard or in a rich message. If the button that originated the
/// query belongs to a message sent by the bot, the field message will be
/// present, unless the field inline_message_id is used instead as specified by
/// the parameter callback_query_mode of the method setMySettings. If the button
/// belongs to a message sent via the bot (in inline mode), the field
/// inline_message_id will be present. Exactly one of the fields data or
/// game_short_name will be present.
///
/// NOTE: After the user presses a callback button, Telegram clients will
/// display a progress bar until you call answerCallbackQuery. It is, therefore,
/// necessary to react by calling answerCallbackQuery even if no notification to
/// the user is needed (e.g., without specifying any of the optional
/// parameters).
final class CallbackQuery {
  /// A CallbackQuery of its fields.
  const CallbackQuery({
    required this.id,
    required this.from,
    required this.chatInstance,
    this.message,
    this.inlineMessageId,
    this.data,
    this.gameShortName,
  });

  /// Reads a CallbackQuery from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory CallbackQuery.fromJson(Map<String, Object?> json) => CallbackQuery(
    id: json['id']! as String,
    from: User.fromJson(json['from']! as Map<String, Object?>),
    message: json['message'] == null
        ? null
        : MaybeInaccessibleMessage.fromJson(
            json['message']! as Map<String, Object?>,
          ),
    inlineMessageId: json['inline_message_id'] == null
        ? null
        : json['inline_message_id']! as String,
    chatInstance: json['chat_instance']! as String,
    data: json['data'] == null ? null : json['data']! as String,
    gameShortName: json['game_short_name'] == null
        ? null
        : json['game_short_name']! as String,
  );

  /// Unique identifier for this query
  final String id;

  /// Sender
  final User from;

  /// Optional. Message sent by the bot with the callback button that originated
  /// the query
  final MaybeInaccessibleMessage? message;

  /// Optional. Identifier of the message sent via the bot in inline mode, that
  /// originated the query. Can also be present for messages sent by the bot,
  /// depending on the parameter callback_query_mode of the method
  /// setMySettings.
  final String? inlineMessageId;

  /// Global identifier, uniquely corresponding to the chat to which the message
  /// with the callback button was sent. Useful for high scores in games.
  final String chatInstance;

  /// Optional. Data associated with the callback button. Be aware that the
  /// message that originated the query can contain no callback buttons with
  /// this data.
  final String? data;

  /// Optional. Short name of a Game to be returned, serves as the unique
  /// identifier for the game
  final String? gameShortName;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from.toJson(),
    'message': ?message?.toJson(),
    'inline_message_id': ?inlineMessageId,
    'chat_instance': chatInstance,
    'data': ?data,
    'game_short_name': ?gameShortName,
  };
}

/// This object describes the type of a query from a widget. Currently, it can
/// be one of
sealed class WidgetQueryType {
  const WidgetQueryType();

  /// Reads the member the JSON describes; an unknown one is [UnknownWidgetQueryType].
  factory WidgetQueryType.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'data':
        return WidgetQueryTypeData.fromJson(json);
      case 'sign_data':
        return WidgetQueryTypeSignData.fromJson(json);
      case 'sent_transaction':
        return WidgetQueryTypeSentTransaction.fromJson(json);
      default:
        return UnknownWidgetQueryType(json);
    }
  }

  /// The kind of WidgetQueryType.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A WidgetQueryType of a kind newer than the model, kept as Telegram sent it.
final class UnknownWidgetQueryType extends WidgetQueryType {
  /// The member [json].
  const UnknownWidgetQueryType(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The query contains data for the bot.
final class WidgetQueryTypeData implements WidgetQueryType {
  /// A WidgetQueryTypeData of its fields.
  const WidgetQueryTypeData({this.walletCard});

  /// Reads a WidgetQueryTypeData from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory WidgetQueryTypeData.fromJson(Map<String, Object?> json) =>
      WidgetQueryTypeData(
        walletCard: json['wallet_card'] == null
            ? null
            : TonWalletCard.fromJson(
                json['wallet_card']! as Map<String, Object?>,
              ),
      );

  /// Optional. TON wallet card of the user who sent the query, if it was sent
  /// to the bot along with the query
  final TonWalletCard? walletCard;

  @override
  String get type => 'data';

  @override
  Map<String, Object?> toJson() => {
    'type': 'data',
    'wallet_card': ?walletCard?.toJson(),
  };
}

/// The query contains data signed by a TON wallet of the user who sent the
/// query. The data is signed for the domain bot&lt;bot_id&gt;, where
/// &lt;bot_id&gt; is the identifier of the bot.
final class WidgetQueryTypeSignData implements WidgetQueryType {
  /// A WidgetQueryTypeSignData of its fields.
  const WidgetQueryTypeSignData({required this.wallet, required this.signData});

  /// Reads a WidgetQueryTypeSignData from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory WidgetQueryTypeSignData.fromJson(Map<String, Object?> json) =>
      WidgetQueryTypeSignData(
        wallet: WidgetQueryWallet.fromJson(
          json['wallet']! as Map<String, Object?>,
        ),
        signData: json['sign_data']! as String,
      );

  /// The wallet that signed the data
  final WidgetQueryWallet wallet;

  /// JSON-serialized signed data
  final String signData;

  @override
  String get type => 'sign_data';

  @override
  Map<String, Object?> toJson() => {
    'type': 'sign_data',
    'wallet': wallet.toJson(),
    'sign_data': signData,
  };
}

/// The query notifies the bot about a transaction sent from a TON wallet of the
/// user who sent the query.
final class WidgetQueryTypeSentTransaction implements WidgetQueryType {
  /// A WidgetQueryTypeSentTransaction of its fields.
  const WidgetQueryTypeSentTransaction({
    required this.wallet,
    required this.msgHash,
  });

  /// Reads a WidgetQueryTypeSentTransaction from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory WidgetQueryTypeSentTransaction.fromJson(Map<String, Object?> json) =>
      WidgetQueryTypeSentTransaction(
        wallet: WidgetQueryWallet.fromJson(
          json['wallet']! as Map<String, Object?>,
        ),
        msgHash: json['msg_hash']! as String,
      );

  /// The wallet from which the transaction was sent
  final WidgetQueryWallet wallet;

  /// Value of msg_hash of the transaction
  final String msgHash;

  @override
  String get type => 'sent_transaction';

  @override
  Map<String, Object?> toJson() => {
    'type': 'sent_transaction',
    'wallet': wallet.toJson(),
    'msg_hash': msgHash,
  };
}

/// This object describes a TON wallet of the user, which is used in a query
/// from a widget.
final class WidgetQueryWallet {
  /// A WidgetQueryWallet of its fields.
  const WidgetQueryWallet({
    required this.address,
    required this.amount,
    this.publicKey,
    this.stateInit,
  });

  /// Reads a WidgetQueryWallet from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory WidgetQueryWallet.fromJson(Map<String, Object?> json) =>
      WidgetQueryWallet(
        address: json['address']! as String,
        amount: json['amount']! as String,
        publicKey: json['public_key'] == null
            ? null
            : json['public_key']! as String,
        stateInit: json['state_init'] == null
            ? null
            : json['state_init']! as String,
      );

  /// Address of the wallet
  final String address;

  /// Balance of the wallet, in the smallest units of the cryptocurrency, as a
  /// decimal number
  final String amount;

  /// Optional. Hex-encoded public key of the wallet; omitted if unknown
  final String? publicKey;

  /// Optional. Base64-encoded serialized StateInit of the wallet contract;
  /// omitted if and only if public_key is omitted
  final String? stateInit;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'address': address,
    'amount': amount,
    'public_key': ?publicKey,
    'state_init': ?stateInit,
  };
}

/// This object represents an incoming query from a widget in a message sent by
/// the bot or via the bot. Use answerWidgetQuery to answer the query. Each user
/// can send at most 5 queries per 5 seconds to the bot from all its widgets.
final class WidgetQuery {
  /// A WidgetQuery of its fields.
  const WidgetQuery({
    required this.id,
    required this.from,
    required this.chatInstance,
    required this.type,
    required this.data,
    this.chat,
    this.messageId,
    this.inlineMessageId,
    this.chatType,
    this.widgetId,
  });

  /// Reads a WidgetQuery from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory WidgetQuery.fromJson(Map<String, Object?> json) => WidgetQuery(
    id: json['id']! as String,
    from: User.fromJson(json['from']! as Map<String, Object?>),
    chat: json['chat'] == null
        ? null
        : Chat.fromJson(json['chat']! as Map<String, Object?>),
    messageId: json['message_id'] == null
        ? null
        : (json['message_id']! as num).toInt(),
    inlineMessageId: json['inline_message_id'] == null
        ? null
        : json['inline_message_id']! as String,
    chatInstance: json['chat_instance']! as String,
    chatType: json['chat_type'] == null ? null : json['chat_type']! as String,
    type: WidgetQueryType.fromJson(json['type']! as Map<String, Object?>),
    data: json['data']! as String,
    widgetId: json['widget_id'] == null ? null : json['widget_id']! as String,
  );

  /// Unique identifier for this query
  final String id;

  /// Sender
  final User from;

  /// Optional. Chat with the message containing the widget; omitted if the
  /// widget is in an inline message
  final Chat? chat;

  /// Optional. Identifier of the message containing the widget; omitted if the
  /// widget is in an inline message
  final int? messageId;

  /// Optional. Identifier of the inline message containing the widget
  final String? inlineMessageId;

  /// Global identifier, uniquely corresponding to the chat to which the message
  /// with the widget was sent
  final String chatInstance;

  /// Optional. For widgets in inline messages, type of the chat to which the
  /// message was sent. Can be either “sender” for a private chat with the
  /// inline query sender, “private”, “group”, “supergroup”, or “channel”.
  final String? chatType;

  /// Type of the query
  final WidgetQueryType type;

  /// Data of the query, 1-64 bytes
  final String data;

  /// Optional. Unique identifier of the shared widget, which sent the query;
  /// omitted if the widget isn't shared
  final String? widgetId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from.toJson(),
    'chat': ?chat?.toJson(),
    'message_id': ?messageId,
    'inline_message_id': ?inlineMessageId,
    'chat_instance': chatInstance,
    'chat_type': ?chatType,
    'type': type.toJson(),
    'data': data,
    'widget_id': ?widgetId,
  };
}

/// This object represents an incoming query from a forwarded message with a
/// shared widget created by the bot. Use answerWidgetQuery to answer the query.
/// Each user can send at most 5 queries per 5 seconds to the bot from all its
/// widgets.
final class SharedWidgetQuery {
  /// A SharedWidgetQuery of its fields.
  const SharedWidgetQuery({
    required this.id,
    required this.from,
    required this.type,
    required this.data,
    required this.widgetId,
  });

  /// Reads a SharedWidgetQuery from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SharedWidgetQuery.fromJson(Map<String, Object?> json) =>
      SharedWidgetQuery(
        id: json['id']! as String,
        from: User.fromJson(json['from']! as Map<String, Object?>),
        type: WidgetQueryType.fromJson(json['type']! as Map<String, Object?>),
        data: json['data']! as String,
        widgetId: json['widget_id']! as String,
      );

  /// Unique identifier for this query
  final String id;

  /// Sender
  final User from;

  /// Type of the query
  final WidgetQueryType type;

  /// Data of the query, 1-64 bytes
  final String data;

  /// Unique identifier of the shared widget, which sent the query
  final String widgetId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from.toJson(),
    'type': type.toJson(),
    'data': data,
    'widget_id': widgetId,
  };
}

/// Upon receiving a message with this object, Telegram clients will display a
/// reply interface to the user (act as if the user has selected the bot's
/// message and tapped 'Reply'). This can be extremely useful if you want to
/// create user-friendly step-by-step interfaces without having to sacrifice
/// privacy mode. Not supported in channels and for messages sent on behalf of a
/// business account.
///
/// Example: A poll bot for groups runs in privacy mode (only receives commands,
/// replies to its messages and mentions). There could be two ways to create a
/// new poll: Explain to the user how to send a command with parameters (e.g.
/// /newpoll question answer1 answer2). May be appealing for hardcore users but
/// lacks modern-day polish. Guide the user through a step-by-step process.
/// 'Please send me your question', 'Cool, now let's add the first answer
/// option', 'Great. Keep adding answer options, then send /done when you're
/// ready'. The last option is definitely more attractive. And if you use
/// ForceReply in your bot's questions, it will receive the user's answers even
/// if it only receives replies, commands and mentions - without any extra work
/// for the user.
final class ForceReply implements ReplyMarkup {
  /// A ForceReply of its fields.
  const ForceReply({
    required this.forceReply,
    this.inputFieldPlaceholder,
    this.selective,
  });

  /// Reads a ForceReply from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ForceReply.fromJson(Map<String, Object?> json) => ForceReply(
    forceReply: json['force_reply']! as bool,
    inputFieldPlaceholder: json['input_field_placeholder'] == null
        ? null
        : json['input_field_placeholder']! as String,
    selective: json['selective'] == null ? null : json['selective']! as bool,
  );

  /// Shows reply interface to the user, as if they had manually selected the
  /// bot's message and tapped 'Reply'
  final bool forceReply;

  /// Optional. The placeholder to be shown in the input field when the reply is
  /// active; 1-64 characters
  final String? inputFieldPlaceholder;

  /// Optional. Use this parameter if you want to force reply from specific
  /// users only. Targets: 1) users that are @mentioned in the text of the
  /// Message object; 2) if the bot's message is a reply to a message in the
  /// same chat and forum topic, sender of the original message.
  final bool? selective;

  @override
  Map<String, Object?> toJson() => {
    'force_reply': forceReply,
    'input_field_placeholder': ?inputFieldPlaceholder,
    'selective': ?selective,
  };
}

/// Represents a community (a group of chats).
final class Community {
  /// A Community of its fields.
  const Community({required this.id, required this.name});

  /// Reads a Community from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory Community.fromJson(Map<String, Object?> json) => Community(
    id: (json['id']! as num).toInt(),
    name: json['name']! as String,
  );

  /// Unique identifier for this community. This number may have more than 32
  /// significant bits and some programming languages may have difficulty/silent
  /// defects in interpreting it. But it has at most 52 significant bits, so a
  /// signed 64-bit integer or double-precision float type is safe for storing
  /// this identifier.
  final int id;

  /// Name of the community
  final String name;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'id': id, 'name': name};
}

/// This object represents a chat photo.
final class ChatPhoto {
  /// A ChatPhoto of its fields.
  const ChatPhoto({
    required this.smallFileId,
    required this.smallFileUniqueId,
    required this.bigFileId,
    required this.bigFileUniqueId,
  });

  /// Reads a ChatPhoto from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatPhoto.fromJson(Map<String, Object?> json) => ChatPhoto(
    smallFileId: json['small_file_id']! as String,
    smallFileUniqueId: json['small_file_unique_id']! as String,
    bigFileId: json['big_file_id']! as String,
    bigFileUniqueId: json['big_file_unique_id']! as String,
  );

  /// File identifier of small (160x160) chat photo. This file_id can be used
  /// only for photo download and only for as long as the photo is not changed.
  final String smallFileId;

  /// Unique file identifier of small (160x160) chat photo, which is supposed to
  /// be the same over time and for different bots. Can't be used to download or
  /// reuse the file.
  final String smallFileUniqueId;

  /// File identifier of big (640x640) chat photo. This file_id can be used only
  /// for photo download and only for as long as the photo is not changed.
  final String bigFileId;

  /// Unique file identifier of big (640x640) chat photo, which is supposed to
  /// be the same over time and for different bots. Can't be used to download or
  /// reuse the file.
  final String bigFileUniqueId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'small_file_id': smallFileId,
    'small_file_unique_id': smallFileUniqueId,
    'big_file_id': bigFileId,
    'big_file_unique_id': bigFileUniqueId,
  };
}

/// Represents an invite link for a chat.
final class ChatInviteLink {
  /// A ChatInviteLink of its fields.
  const ChatInviteLink({
    required this.inviteLink,
    required this.creator,
    required this.createsJoinRequest,
    required this.isPrimary,
    required this.isRevoked,
    this.name,
    this.expireDate,
    this.memberLimit,
    this.pendingJoinRequestCount,
    this.subscriptionPeriod,
    this.subscriptionPrice,
  });

  /// Reads a ChatInviteLink from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatInviteLink.fromJson(Map<String, Object?> json) => ChatInviteLink(
    inviteLink: json['invite_link']! as String,
    creator: User.fromJson(json['creator']! as Map<String, Object?>),
    createsJoinRequest: json['creates_join_request']! as bool,
    isPrimary: json['is_primary']! as bool,
    isRevoked: json['is_revoked']! as bool,
    name: json['name'] == null ? null : json['name']! as String,
    expireDate: json['expire_date'] == null
        ? null
        : (json['expire_date']! as num).toInt(),
    memberLimit: json['member_limit'] == null
        ? null
        : (json['member_limit']! as num).toInt(),
    pendingJoinRequestCount: json['pending_join_request_count'] == null
        ? null
        : (json['pending_join_request_count']! as num).toInt(),
    subscriptionPeriod: json['subscription_period'] == null
        ? null
        : (json['subscription_period']! as num).toInt(),
    subscriptionPrice: json['subscription_price'] == null
        ? null
        : (json['subscription_price']! as num).toInt(),
  );

  /// The invite link. If the link was created by another chat administrator,
  /// then the second part of the link will be replaced with “…”.
  final String inviteLink;

  /// Creator of the link
  final User creator;

  /// True, if users joining the chat via the link need to be approved by chat
  /// administrators
  final bool createsJoinRequest;

  /// True, if the link is primary
  final bool isPrimary;

  /// True, if the link is revoked
  final bool isRevoked;

  /// Optional. Invite link name
  final String? name;

  /// Optional. Point in time (Unix timestamp) when the link will expire or has
  /// expired
  final int? expireDate;

  /// Optional. The maximum number of users that can be members of the chat
  /// simultaneously after joining the chat via this invite link; 1-99999
  final int? memberLimit;

  /// Optional. Number of pending join requests created using this link
  final int? pendingJoinRequestCount;

  /// Optional. The number of seconds the subscription will be active for before
  /// the next payment
  final int? subscriptionPeriod;

  /// Optional. The amount of Telegram Stars a user must pay initially and after
  /// each subsequent subscription period to be a member of the chat using the
  /// link
  final int? subscriptionPrice;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'invite_link': inviteLink,
    'creator': creator.toJson(),
    'creates_join_request': createsJoinRequest,
    'is_primary': isPrimary,
    'is_revoked': isRevoked,
    'name': ?name,
    'expire_date': ?expireDate,
    'member_limit': ?memberLimit,
    'pending_join_request_count': ?pendingJoinRequestCount,
    'subscription_period': ?subscriptionPeriod,
    'subscription_price': ?subscriptionPrice,
  };
}

/// Represents the rights of an administrator in a chat.
final class ChatAdministratorRights {
  /// A ChatAdministratorRights of its fields.
  const ChatAdministratorRights({
    required this.isAnonymous,
    required this.canManageChat,
    required this.canDeleteMessages,
    required this.canManageVideoChats,
    required this.canRestrictMembers,
    required this.canPromoteMembers,
    required this.canChangeInfo,
    required this.canInviteUsers,
    required this.canPostStories,
    required this.canEditStories,
    required this.canDeleteStories,
    required this.canSendWelcomeMessages,
    this.canPostMessages,
    this.canEditMessages,
    this.canPinMessages,
    this.canManageTopics,
    this.canManageDirectMessages,
    this.canManageTags,
  });

  /// Reads a ChatAdministratorRights from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatAdministratorRights.fromJson(Map<String, Object?> json) =>
      ChatAdministratorRights(
        isAnonymous: json['is_anonymous']! as bool,
        canManageChat: json['can_manage_chat']! as bool,
        canDeleteMessages: json['can_delete_messages']! as bool,
        canManageVideoChats: json['can_manage_video_chats']! as bool,
        canRestrictMembers: json['can_restrict_members']! as bool,
        canPromoteMembers: json['can_promote_members']! as bool,
        canChangeInfo: json['can_change_info']! as bool,
        canInviteUsers: json['can_invite_users']! as bool,
        canPostStories: json['can_post_stories']! as bool,
        canEditStories: json['can_edit_stories']! as bool,
        canDeleteStories: json['can_delete_stories']! as bool,
        canPostMessages: json['can_post_messages'] == null
            ? null
            : json['can_post_messages']! as bool,
        canEditMessages: json['can_edit_messages'] == null
            ? null
            : json['can_edit_messages']! as bool,
        canPinMessages: json['can_pin_messages'] == null
            ? null
            : json['can_pin_messages']! as bool,
        canManageTopics: json['can_manage_topics'] == null
            ? null
            : json['can_manage_topics']! as bool,
        canManageDirectMessages: json['can_manage_direct_messages'] == null
            ? null
            : json['can_manage_direct_messages']! as bool,
        canManageTags: json['can_manage_tags'] == null
            ? null
            : json['can_manage_tags']! as bool,
        canSendWelcomeMessages: json['can_send_welcome_messages']! as bool,
      );

  /// True, if the user's presence in the chat is hidden
  final bool isAnonymous;

  /// True, if the administrator can access the chat event log, get boost list,
  /// see hidden supergroup and channel members, report spam messages, ignore
  /// slow mode, and send messages to the chat without paying Telegram Stars.
  /// Implied by any other administrator privilege.
  final bool canManageChat;

  /// True, if the administrator can delete messages of other users
  final bool canDeleteMessages;

  /// True, if the administrator can manage video chats
  final bool canManageVideoChats;

  /// True, if the administrator can restrict, ban or unban chat members, or
  /// access supergroup statistics
  final bool canRestrictMembers;

  /// True, if the administrator can add new administrators with a subset of
  /// their own privileges or demote administrators that they have promoted,
  /// directly or indirectly (promoted by administrators that were appointed by
  /// the user)
  final bool canPromoteMembers;

  /// True, if the user is allowed to change the chat title, photo and other
  /// settings
  final bool canChangeInfo;

  /// True, if the user is allowed to invite new users to the chat
  final bool canInviteUsers;

  /// True, if the administrator can post stories to the chat
  final bool canPostStories;

  /// True, if the administrator can edit stories posted by other users, post
  /// stories to the chat page, pin chat stories, and access the chat's story
  /// archive
  final bool canEditStories;

  /// True, if the administrator can delete stories posted by other users
  final bool canDeleteStories;

  /// Optional. True, if the administrator can post messages in the channel,
  /// approve suggested posts, or access channel statistics; for channels only
  final bool? canPostMessages;

  /// Optional. True, if the administrator can edit messages of other users and
  /// can pin messages; for channels only
  final bool? canEditMessages;

  /// Optional. True, if the user is allowed to pin messages; for groups and
  /// supergroups only
  final bool? canPinMessages;

  /// Optional. True, if the user is allowed to create, rename, close, and
  /// reopen forum topics; for supergroups only
  final bool? canManageTopics;

  /// Optional. True, if the administrator can manage direct messages of the
  /// channel and decline suggested posts; for channels only
  final bool? canManageDirectMessages;

  /// Optional. True, if the administrator can edit the tags of regular members;
  /// for groups and supergroups only
  final bool? canManageTags;

  /// True, if the administrator can manage chat welcome messages or directly
  /// send them in the case of bots
  final bool canSendWelcomeMessages;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'is_anonymous': isAnonymous,
    'can_manage_chat': canManageChat,
    'can_delete_messages': canDeleteMessages,
    'can_manage_video_chats': canManageVideoChats,
    'can_restrict_members': canRestrictMembers,
    'can_promote_members': canPromoteMembers,
    'can_change_info': canChangeInfo,
    'can_invite_users': canInviteUsers,
    'can_post_stories': canPostStories,
    'can_edit_stories': canEditStories,
    'can_delete_stories': canDeleteStories,
    'can_post_messages': ?canPostMessages,
    'can_edit_messages': ?canEditMessages,
    'can_pin_messages': ?canPinMessages,
    'can_manage_topics': ?canManageTopics,
    'can_manage_direct_messages': ?canManageDirectMessages,
    'can_manage_tags': ?canManageTags,
    'can_send_welcome_messages': canSendWelcomeMessages,
  };
}

/// This object represents changes in the status of a chat member.
final class ChatMemberUpdated {
  /// A ChatMemberUpdated of its fields.
  const ChatMemberUpdated({
    required this.chat,
    required this.from,
    required this.date,
    required this.oldChatMember,
    required this.newChatMember,
    this.inviteLink,
    this.viaJoinRequest,
    this.viaChatFolderInviteLink,
  });

  /// Reads a ChatMemberUpdated from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatMemberUpdated.fromJson(Map<String, Object?> json) =>
      ChatMemberUpdated(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        from: User.fromJson(json['from']! as Map<String, Object?>),
        date: (json['date']! as num).toInt(),
        oldChatMember: ChatMember.fromJson(
          json['old_chat_member']! as Map<String, Object?>,
        ),
        newChatMember: ChatMember.fromJson(
          json['new_chat_member']! as Map<String, Object?>,
        ),
        inviteLink: json['invite_link'] == null
            ? null
            : ChatInviteLink.fromJson(
                json['invite_link']! as Map<String, Object?>,
              ),
        viaJoinRequest: json['via_join_request'] == null
            ? null
            : json['via_join_request']! as bool,
        viaChatFolderInviteLink: json['via_chat_folder_invite_link'] == null
            ? null
            : json['via_chat_folder_invite_link']! as bool,
      );

  /// Chat the user belongs to
  final Chat chat;

  /// Performer of the action, which resulted in the change
  final User from;

  /// Date the change was done in Unix time
  final int date;

  /// Previous information about the chat member
  final ChatMember oldChatMember;

  /// New information about the chat member
  final ChatMember newChatMember;

  /// Optional. Chat invite link, which was used by the user to join the chat;
  /// for joining by invite link events only
  final ChatInviteLink? inviteLink;

  /// Optional. True, if the user joined the chat after sending a direct join
  /// request without using an invite link and being approved by an
  /// administrator
  final bool? viaJoinRequest;

  /// Optional. True, if the user joined the chat via a chat folder invite link
  final bool? viaChatFolderInviteLink;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'from': from.toJson(),
    'date': date,
    'old_chat_member': oldChatMember.toJson(),
    'new_chat_member': newChatMember.toJson(),
    'invite_link': ?inviteLink?.toJson(),
    'via_join_request': ?viaJoinRequest,
    'via_chat_folder_invite_link': ?viaChatFolderInviteLink,
  };
}

/// This object contains information about one member of a chat. Currently, the
/// following 6 types of chat members are supported:
sealed class ChatMember {
  const ChatMember();

  /// Reads the member the JSON describes; an unknown one is [UnknownChatMember].
  factory ChatMember.fromJson(Map<String, Object?> json) {
    switch (json['status']) {
      case 'creator':
        return ChatMemberOwner.fromJson(json);
      case 'administrator':
        return ChatMemberAdministrator.fromJson(json);
      case 'member':
        return ChatMemberMember.fromJson(json);
      case 'restricted':
        return ChatMemberRestricted.fromJson(json);
      case 'left':
        return ChatMemberLeft.fromJson(json);
      case 'kicked':
        return ChatMemberBanned.fromJson(json);
      default:
        return UnknownChatMember(json);
    }
  }

  /// The kind of ChatMember.
  String get status;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A ChatMember of a kind newer than the model, kept as Telegram sent it.
final class UnknownChatMember extends ChatMember {
  /// The member [json].
  const UnknownChatMember(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get status => json['status'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents a chat member that owns the chat and has all administrator
/// privileges.
final class ChatMemberOwner implements ChatMember {
  /// A ChatMemberOwner of its fields.
  const ChatMemberOwner({
    required this.user,
    required this.isAnonymous,
    this.customTitle,
  });

  /// Reads a ChatMemberOwner from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatMemberOwner.fromJson(Map<String, Object?> json) =>
      ChatMemberOwner(
        user: User.fromJson(json['user']! as Map<String, Object?>),
        isAnonymous: json['is_anonymous']! as bool,
        customTitle: json['custom_title'] == null
            ? null
            : json['custom_title']! as String,
      );

  /// Information about the user
  final User user;

  /// True, if the user's presence in the chat is hidden
  final bool isAnonymous;

  /// Optional. Custom title for this user
  final String? customTitle;

  @override
  String get status => 'creator';

  @override
  Map<String, Object?> toJson() => {
    'status': 'creator',
    'user': user.toJson(),
    'is_anonymous': isAnonymous,
    'custom_title': ?customTitle,
  };
}

/// Represents a chat member that has some additional privileges.
final class ChatMemberAdministrator implements ChatMember {
  /// A ChatMemberAdministrator of its fields.
  const ChatMemberAdministrator({
    required this.user,
    required this.canBeEdited,
    required this.isAnonymous,
    required this.canManageChat,
    required this.canDeleteMessages,
    required this.canManageVideoChats,
    required this.canRestrictMembers,
    required this.canPromoteMembers,
    required this.canChangeInfo,
    required this.canInviteUsers,
    required this.canPostStories,
    required this.canEditStories,
    required this.canDeleteStories,
    required this.canSendWelcomeMessages,
    this.canPostMessages,
    this.canEditMessages,
    this.canPinMessages,
    this.canManageTopics,
    this.canManageDirectMessages,
    this.canManageTags,
    this.customTitle,
  });

  /// Reads a ChatMemberAdministrator from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatMemberAdministrator.fromJson(Map<String, Object?> json) =>
      ChatMemberAdministrator(
        user: User.fromJson(json['user']! as Map<String, Object?>),
        canBeEdited: json['can_be_edited']! as bool,
        isAnonymous: json['is_anonymous']! as bool,
        canManageChat: json['can_manage_chat']! as bool,
        canDeleteMessages: json['can_delete_messages']! as bool,
        canManageVideoChats: json['can_manage_video_chats']! as bool,
        canRestrictMembers: json['can_restrict_members']! as bool,
        canPromoteMembers: json['can_promote_members']! as bool,
        canChangeInfo: json['can_change_info']! as bool,
        canInviteUsers: json['can_invite_users']! as bool,
        canPostStories: json['can_post_stories']! as bool,
        canEditStories: json['can_edit_stories']! as bool,
        canDeleteStories: json['can_delete_stories']! as bool,
        canPostMessages: json['can_post_messages'] == null
            ? null
            : json['can_post_messages']! as bool,
        canEditMessages: json['can_edit_messages'] == null
            ? null
            : json['can_edit_messages']! as bool,
        canPinMessages: json['can_pin_messages'] == null
            ? null
            : json['can_pin_messages']! as bool,
        canManageTopics: json['can_manage_topics'] == null
            ? null
            : json['can_manage_topics']! as bool,
        canManageDirectMessages: json['can_manage_direct_messages'] == null
            ? null
            : json['can_manage_direct_messages']! as bool,
        canManageTags: json['can_manage_tags'] == null
            ? null
            : json['can_manage_tags']! as bool,
        canSendWelcomeMessages: json['can_send_welcome_messages']! as bool,
        customTitle: json['custom_title'] == null
            ? null
            : json['custom_title']! as String,
      );

  /// Information about the user
  final User user;

  /// True, if the bot is allowed to edit administrator privileges of that user
  final bool canBeEdited;

  /// True, if the user's presence in the chat is hidden
  final bool isAnonymous;

  /// True, if the administrator can access the chat event log, get boost list,
  /// see hidden supergroup and channel members, report spam messages, ignore
  /// slow mode, and send messages to the chat without paying Telegram Stars.
  /// Implied by any other administrator privilege.
  final bool canManageChat;

  /// True, if the administrator can delete messages of other users
  final bool canDeleteMessages;

  /// True, if the administrator can manage video chats
  final bool canManageVideoChats;

  /// True, if the administrator can restrict, ban or unban chat members, or
  /// access supergroup statistics
  final bool canRestrictMembers;

  /// True, if the administrator can add new administrators with a subset of
  /// their own privileges or demote administrators that they have promoted,
  /// directly or indirectly (promoted by administrators that were appointed by
  /// the user)
  final bool canPromoteMembers;

  /// True, if the user is allowed to change the chat title, photo and other
  /// settings
  final bool canChangeInfo;

  /// True, if the user is allowed to invite new users to the chat
  final bool canInviteUsers;

  /// True, if the administrator can post stories to the chat
  final bool canPostStories;

  /// True, if the administrator can edit stories posted by other users, post
  /// stories to the chat page, pin chat stories, and access the chat's story
  /// archive
  final bool canEditStories;

  /// True, if the administrator can delete stories posted by other users
  final bool canDeleteStories;

  /// Optional. True, if the administrator can post messages in the channel,
  /// approve suggested posts, or access channel statistics; for channels only
  final bool? canPostMessages;

  /// Optional. True, if the administrator can edit messages of other users and
  /// can pin messages; for channels only
  final bool? canEditMessages;

  /// Optional. True, if the user is allowed to pin messages; for groups and
  /// supergroups only
  final bool? canPinMessages;

  /// Optional. True, if the user is allowed to create, rename, close, and
  /// reopen forum topics; for supergroups only
  final bool? canManageTopics;

  /// Optional. True, if the administrator can manage direct messages of the
  /// channel and decline suggested posts; for channels only
  final bool? canManageDirectMessages;

  /// Optional. True, if the administrator can edit the tags of regular members;
  /// for groups and supergroups only
  final bool? canManageTags;

  /// True, if the administrator can manage chat welcome messages or directly
  /// send them in the case of bots
  final bool canSendWelcomeMessages;

  /// Optional. Custom title for this user
  final String? customTitle;

  @override
  String get status => 'administrator';

  @override
  Map<String, Object?> toJson() => {
    'status': 'administrator',
    'user': user.toJson(),
    'can_be_edited': canBeEdited,
    'is_anonymous': isAnonymous,
    'can_manage_chat': canManageChat,
    'can_delete_messages': canDeleteMessages,
    'can_manage_video_chats': canManageVideoChats,
    'can_restrict_members': canRestrictMembers,
    'can_promote_members': canPromoteMembers,
    'can_change_info': canChangeInfo,
    'can_invite_users': canInviteUsers,
    'can_post_stories': canPostStories,
    'can_edit_stories': canEditStories,
    'can_delete_stories': canDeleteStories,
    'can_post_messages': ?canPostMessages,
    'can_edit_messages': ?canEditMessages,
    'can_pin_messages': ?canPinMessages,
    'can_manage_topics': ?canManageTopics,
    'can_manage_direct_messages': ?canManageDirectMessages,
    'can_manage_tags': ?canManageTags,
    'can_send_welcome_messages': canSendWelcomeMessages,
    'custom_title': ?customTitle,
  };
}

/// Represents a chat member that has no additional privileges or restrictions.
final class ChatMemberMember implements ChatMember {
  /// A ChatMemberMember of its fields.
  const ChatMemberMember({required this.user, this.tag, this.untilDate});

  /// Reads a ChatMemberMember from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatMemberMember.fromJson(Map<String, Object?> json) =>
      ChatMemberMember(
        tag: json['tag'] == null ? null : json['tag']! as String,
        user: User.fromJson(json['user']! as Map<String, Object?>),
        untilDate: json['until_date'] == null
            ? null
            : (json['until_date']! as num).toInt(),
      );

  /// Optional. Tag of the member
  final String? tag;

  /// Information about the user
  final User user;

  /// Optional. Date when the user's subscription will expire; Unix time
  final int? untilDate;

  @override
  String get status => 'member';

  @override
  Map<String, Object?> toJson() => {
    'status': 'member',
    'tag': ?tag,
    'user': user.toJson(),
    'until_date': ?untilDate,
  };
}

/// Represents a chat member that is under certain restrictions in the chat.
/// Supergroups only.
final class ChatMemberRestricted implements ChatMember {
  /// A ChatMemberRestricted of its fields.
  const ChatMemberRestricted({
    required this.user,
    required this.isMember,
    required this.canSendMessages,
    required this.canSendAudios,
    required this.canSendDocuments,
    required this.canSendPhotos,
    required this.canSendVideos,
    required this.canSendVideoNotes,
    required this.canSendVoiceNotes,
    required this.canSendPolls,
    required this.canSendOtherMessages,
    required this.canAddWebPagePreviews,
    required this.canReactToMessages,
    required this.canEditTag,
    required this.canChangeInfo,
    required this.canInviteUsers,
    required this.canPinMessages,
    required this.canManageTopics,
    required this.untilDate,
    this.tag,
  });

  /// Reads a ChatMemberRestricted from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ChatMemberRestricted.fromJson(Map<String, Object?> json) =>
      ChatMemberRestricted(
        tag: json['tag'] == null ? null : json['tag']! as String,
        user: User.fromJson(json['user']! as Map<String, Object?>),
        isMember: json['is_member']! as bool,
        canSendMessages: json['can_send_messages']! as bool,
        canSendAudios: json['can_send_audios']! as bool,
        canSendDocuments: json['can_send_documents']! as bool,
        canSendPhotos: json['can_send_photos']! as bool,
        canSendVideos: json['can_send_videos']! as bool,
        canSendVideoNotes: json['can_send_video_notes']! as bool,
        canSendVoiceNotes: json['can_send_voice_notes']! as bool,
        canSendPolls: json['can_send_polls']! as bool,
        canSendOtherMessages: json['can_send_other_messages']! as bool,
        canAddWebPagePreviews: json['can_add_web_page_previews']! as bool,
        canReactToMessages: json['can_react_to_messages']! as bool,
        canEditTag: json['can_edit_tag']! as bool,
        canChangeInfo: json['can_change_info']! as bool,
        canInviteUsers: json['can_invite_users']! as bool,
        canPinMessages: json['can_pin_messages']! as bool,
        canManageTopics: json['can_manage_topics']! as bool,
        untilDate: (json['until_date']! as num).toInt(),
      );

  /// Optional. Tag of the member
  final String? tag;

  /// Information about the user
  final User user;

  /// True, if the user is a member of the chat at the moment of the request
  final bool isMember;

  /// True, if the user is allowed to send text messages, rich messages,
  /// contacts, giveaways, giveaway winners, invoices, locations and venues
  final bool canSendMessages;

  /// True, if the user is allowed to send audios
  final bool canSendAudios;

  /// True, if the user is allowed to send documents
  final bool canSendDocuments;

  /// True, if the user is allowed to send photos
  final bool canSendPhotos;

  /// True, if the user is allowed to send videos
  final bool canSendVideos;

  /// True, if the user is allowed to send video notes
  final bool canSendVideoNotes;

  /// True, if the user is allowed to send voice notes
  final bool canSendVoiceNotes;

  /// True, if the user is allowed to send polls and checklists
  final bool canSendPolls;

  /// True, if the user is allowed to send animations, games, stickers, widgets
  /// and use inline bots
  final bool canSendOtherMessages;

  /// True, if the user is allowed to add web page previews to their messages
  final bool canAddWebPagePreviews;

  /// True, if the user is allowed to react to messages
  final bool canReactToMessages;

  /// True, if the user is allowed to edit their own tag
  final bool canEditTag;

  /// True, if the user is allowed to change the chat title, photo and other
  /// settings
  final bool canChangeInfo;

  /// True, if the user is allowed to invite new users to the chat
  final bool canInviteUsers;

  /// True, if the user is allowed to pin messages
  final bool canPinMessages;

  /// True, if the user is allowed to create forum topics
  final bool canManageTopics;

  /// Date when restrictions will be lifted for this user; Unix time. If 0, then
  /// the user is restricted forever.
  final int untilDate;

  @override
  String get status => 'restricted';

  @override
  Map<String, Object?> toJson() => {
    'status': 'restricted',
    'tag': ?tag,
    'user': user.toJson(),
    'is_member': isMember,
    'can_send_messages': canSendMessages,
    'can_send_audios': canSendAudios,
    'can_send_documents': canSendDocuments,
    'can_send_photos': canSendPhotos,
    'can_send_videos': canSendVideos,
    'can_send_video_notes': canSendVideoNotes,
    'can_send_voice_notes': canSendVoiceNotes,
    'can_send_polls': canSendPolls,
    'can_send_other_messages': canSendOtherMessages,
    'can_add_web_page_previews': canAddWebPagePreviews,
    'can_react_to_messages': canReactToMessages,
    'can_edit_tag': canEditTag,
    'can_change_info': canChangeInfo,
    'can_invite_users': canInviteUsers,
    'can_pin_messages': canPinMessages,
    'can_manage_topics': canManageTopics,
    'until_date': untilDate,
  };
}

/// Represents a chat member that isn't currently a member of the chat, but may
/// join it themselves.
final class ChatMemberLeft implements ChatMember {
  /// A ChatMemberLeft of its fields.
  const ChatMemberLeft({required this.user});

  /// Reads a ChatMemberLeft from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatMemberLeft.fromJson(Map<String, Object?> json) => ChatMemberLeft(
    user: User.fromJson(json['user']! as Map<String, Object?>),
  );

  /// Information about the user
  final User user;

  @override
  String get status => 'left';

  @override
  Map<String, Object?> toJson() => {'status': 'left', 'user': user.toJson()};
}

/// Represents a chat member that was banned in the chat and can't return to the
/// chat or view chat messages.
final class ChatMemberBanned implements ChatMember {
  /// A ChatMemberBanned of its fields.
  const ChatMemberBanned({required this.user, required this.untilDate});

  /// Reads a ChatMemberBanned from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatMemberBanned.fromJson(Map<String, Object?> json) =>
      ChatMemberBanned(
        user: User.fromJson(json['user']! as Map<String, Object?>),
        untilDate: (json['until_date']! as num).toInt(),
      );

  /// Information about the user
  final User user;

  /// Date when restrictions will be lifted for this user; Unix time. If 0, then
  /// the user is banned forever.
  final int untilDate;

  @override
  String get status => 'kicked';

  @override
  Map<String, Object?> toJson() => {
    'status': 'kicked',
    'user': user.toJson(),
    'until_date': untilDate,
  };
}

/// Represents a join request sent to a chat.
final class ChatJoinRequest {
  /// A ChatJoinRequest of its fields.
  const ChatJoinRequest({
    required this.chat,
    required this.from,
    required this.userChatId,
    required this.date,
    this.bio,
    this.inviteLink,
    this.queryId,
  });

  /// Reads a ChatJoinRequest from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatJoinRequest.fromJson(Map<String, Object?> json) =>
      ChatJoinRequest(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        from: User.fromJson(json['from']! as Map<String, Object?>),
        userChatId: (json['user_chat_id']! as num).toInt(),
        date: (json['date']! as num).toInt(),
        bio: json['bio'] == null ? null : json['bio']! as String,
        inviteLink: json['invite_link'] == null
            ? null
            : ChatInviteLink.fromJson(
                json['invite_link']! as Map<String, Object?>,
              ),
        queryId: json['query_id'] == null ? null : json['query_id']! as String,
      );

  /// Chat to which the request was sent
  final Chat chat;

  /// User that sent the join request
  final User from;

  /// Identifier of a private chat with the user who sent the join request. This
  /// number may have more than 32 significant bits and some programming
  /// languages may have difficulty/silent defects in interpreting it. But it
  /// has at most 52 significant bits, so a 64-bit integer or double-precision
  /// float type is safe for storing this identifier. The bot can use this
  /// identifier for 5 minutes to send messages until the join request is
  /// processed, assuming no other administrator contacted the user.
  final int userChatId;

  /// Date the request was sent in Unix time
  final int date;

  /// Optional. Bio of the user
  final String? bio;

  /// Optional. Chat invite link that was used by the user to send the join
  /// request
  final ChatInviteLink? inviteLink;

  /// Optional. Identifier of the join request query; for bots assigned to
  /// process join requests only. If present, then the bot must call
  /// sendChatJoinRequestWebApp or directly call answerChatJoinRequestQuery
  /// within 10 seconds.
  final String? queryId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'from': from.toJson(),
    'user_chat_id': userChatId,
    'date': date,
    'bio': ?bio,
    'invite_link': ?inviteLink?.toJson(),
    'query_id': ?queryId,
  };
}

/// Describes actions that a non-administrator user is allowed to take in a
/// chat.
final class ChatPermissions {
  /// A ChatPermissions of its fields.
  const ChatPermissions({
    this.canSendMessages,
    this.canSendAudios,
    this.canSendDocuments,
    this.canSendPhotos,
    this.canSendVideos,
    this.canSendVideoNotes,
    this.canSendVoiceNotes,
    this.canSendPolls,
    this.canSendOtherMessages,
    this.canAddWebPagePreviews,
    this.canReactToMessages,
    this.canEditTag,
    this.canChangeInfo,
    this.canInviteUsers,
    this.canPinMessages,
    this.canManageTopics,
  });

  /// Reads a ChatPermissions from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatPermissions.fromJson(Map<String, Object?> json) =>
      ChatPermissions(
        canSendMessages: json['can_send_messages'] == null
            ? null
            : json['can_send_messages']! as bool,
        canSendAudios: json['can_send_audios'] == null
            ? null
            : json['can_send_audios']! as bool,
        canSendDocuments: json['can_send_documents'] == null
            ? null
            : json['can_send_documents']! as bool,
        canSendPhotos: json['can_send_photos'] == null
            ? null
            : json['can_send_photos']! as bool,
        canSendVideos: json['can_send_videos'] == null
            ? null
            : json['can_send_videos']! as bool,
        canSendVideoNotes: json['can_send_video_notes'] == null
            ? null
            : json['can_send_video_notes']! as bool,
        canSendVoiceNotes: json['can_send_voice_notes'] == null
            ? null
            : json['can_send_voice_notes']! as bool,
        canSendPolls: json['can_send_polls'] == null
            ? null
            : json['can_send_polls']! as bool,
        canSendOtherMessages: json['can_send_other_messages'] == null
            ? null
            : json['can_send_other_messages']! as bool,
        canAddWebPagePreviews: json['can_add_web_page_previews'] == null
            ? null
            : json['can_add_web_page_previews']! as bool,
        canReactToMessages: json['can_react_to_messages'] == null
            ? null
            : json['can_react_to_messages']! as bool,
        canEditTag: json['can_edit_tag'] == null
            ? null
            : json['can_edit_tag']! as bool,
        canChangeInfo: json['can_change_info'] == null
            ? null
            : json['can_change_info']! as bool,
        canInviteUsers: json['can_invite_users'] == null
            ? null
            : json['can_invite_users']! as bool,
        canPinMessages: json['can_pin_messages'] == null
            ? null
            : json['can_pin_messages']! as bool,
        canManageTopics: json['can_manage_topics'] == null
            ? null
            : json['can_manage_topics']! as bool,
      );

  /// Optional. True, if the user is allowed to send text messages, rich
  /// messages, contacts, giveaways, giveaway winners, invoices, locations and
  /// venues
  final bool? canSendMessages;

  /// Optional. True, if the user is allowed to send audios
  final bool? canSendAudios;

  /// Optional. True, if the user is allowed to send documents
  final bool? canSendDocuments;

  /// Optional. True, if the user is allowed to send photos
  final bool? canSendPhotos;

  /// Optional. True, if the user is allowed to send videos
  final bool? canSendVideos;

  /// Optional. True, if the user is allowed to send video notes
  final bool? canSendVideoNotes;

  /// Optional. True, if the user is allowed to send voice notes
  final bool? canSendVoiceNotes;

  /// Optional. True, if the user is allowed to send polls and checklists
  final bool? canSendPolls;

  /// Optional. True, if the user is allowed to send animations, games,
  /// stickers, widgets and use inline bots
  final bool? canSendOtherMessages;

  /// Optional. True, if the user is allowed to add web page previews to their
  /// messages
  final bool? canAddWebPagePreviews;

  /// Optional. True, if the user is allowed to react to messages. If omitted,
  /// defaults to the value of can_send_messages.
  final bool? canReactToMessages;

  /// Optional. True, if the user is allowed to edit their own tag. If omitted,
  /// defaults to the value of can_pin_messages.
  final bool? canEditTag;

  /// Optional. True, if the user is allowed to change the chat title, photo and
  /// other settings. Ignored in public supergroups.
  final bool? canChangeInfo;

  /// Optional. True, if the user is allowed to invite new users to the chat
  final bool? canInviteUsers;

  /// Optional. True, if the user is allowed to pin messages. Ignored in public
  /// supergroups.
  final bool? canPinMessages;

  /// Optional. True, if the user is allowed to create forum topics. If omitted,
  /// defaults to the value of can_pin_messages.
  final bool? canManageTopics;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'can_send_messages': ?canSendMessages,
    'can_send_audios': ?canSendAudios,
    'can_send_documents': ?canSendDocuments,
    'can_send_photos': ?canSendPhotos,
    'can_send_videos': ?canSendVideos,
    'can_send_video_notes': ?canSendVideoNotes,
    'can_send_voice_notes': ?canSendVoiceNotes,
    'can_send_polls': ?canSendPolls,
    'can_send_other_messages': ?canSendOtherMessages,
    'can_add_web_page_previews': ?canAddWebPagePreviews,
    'can_react_to_messages': ?canReactToMessages,
    'can_edit_tag': ?canEditTag,
    'can_change_info': ?canChangeInfo,
    'can_invite_users': ?canInviteUsers,
    'can_pin_messages': ?canPinMessages,
    'can_manage_topics': ?canManageTopics,
  };
}

/// Describes the birthdate of a user.
final class Birthdate {
  /// A Birthdate of its fields.
  const Birthdate({required this.day, required this.month, this.year});

  /// Reads a Birthdate from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory Birthdate.fromJson(Map<String, Object?> json) => Birthdate(
    day: (json['day']! as num).toInt(),
    month: (json['month']! as num).toInt(),
    year: json['year'] == null ? null : (json['year']! as num).toInt(),
  );

  /// Day of the user's birth; 1-31
  final int day;

  /// Month of the user's birth; 1-12
  final int month;

  /// Optional. Year of the user's birth
  final int? year;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'day': day, 'month': month, 'year': ?year};
}

/// Contains information about the start page settings of a Telegram Business
/// account.
final class BusinessIntro {
  /// A BusinessIntro of its fields.
  const BusinessIntro({this.title, this.message, this.sticker});

  /// Reads a BusinessIntro from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BusinessIntro.fromJson(Map<String, Object?> json) => BusinessIntro(
    title: json['title'] == null ? null : json['title']! as String,
    message: json['message'] == null ? null : json['message']! as String,
    sticker: json['sticker'] == null
        ? null
        : Sticker.fromJson(json['sticker']! as Map<String, Object?>),
  );

  /// Optional. Title text of the business intro
  final String? title;

  /// Optional. Message text of the business intro
  final String? message;

  /// Optional. Sticker of the business intro
  final Sticker? sticker;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'title': ?title,
    'message': ?message,
    'sticker': ?sticker?.toJson(),
  };
}

/// Contains information about the location of a Telegram Business account.
final class BusinessLocation {
  /// A BusinessLocation of its fields.
  const BusinessLocation({required this.address, this.location});

  /// Reads a BusinessLocation from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BusinessLocation.fromJson(Map<String, Object?> json) =>
      BusinessLocation(
        address: json['address']! as String,
        location: json['location'] == null
            ? null
            : Location.fromJson(json['location']! as Map<String, Object?>),
      );

  /// Address of the business
  final String address;

  /// Optional. Location of the business
  final Location? location;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'address': address,
    'location': ?location?.toJson(),
  };
}

/// Describes an interval of time during which a business is open.
final class BusinessOpeningHoursInterval {
  /// A BusinessOpeningHoursInterval of its fields.
  const BusinessOpeningHoursInterval({
    required this.openingMinute,
    required this.closingMinute,
  });

  /// Reads a BusinessOpeningHoursInterval from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BusinessOpeningHoursInterval.fromJson(Map<String, Object?> json) =>
      BusinessOpeningHoursInterval(
        openingMinute: (json['opening_minute']! as num).toInt(),
        closingMinute: (json['closing_minute']! as num).toInt(),
      );

  /// The minute's sequence number in a week, starting on Monday, marking the
  /// start of the time interval during which the business is open; 0 - 7 * 24 *
  /// 60
  final int openingMinute;

  /// The minute's sequence number in a week, starting on Monday, marking the
  /// end of the time interval during which the business is open; 0 - 8 * 24 *
  /// 60
  final int closingMinute;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'opening_minute': openingMinute,
    'closing_minute': closingMinute,
  };
}

/// Describes the opening hours of a business.
final class BusinessOpeningHours {
  /// A BusinessOpeningHours of its fields.
  const BusinessOpeningHours({
    required this.timeZoneName,
    required this.openingHours,
  });

  /// Reads a BusinessOpeningHours from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BusinessOpeningHours.fromJson(Map<String, Object?> json) =>
      BusinessOpeningHours(
        timeZoneName: json['time_zone_name']! as String,
        openingHours: [
          for (final e in json['opening_hours']! as List<Object?>)
            BusinessOpeningHoursInterval.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// Unique name of the time zone for which the opening hours are defined
  final String timeZoneName;

  /// List of time intervals describing business opening hours
  final List<BusinessOpeningHoursInterval> openingHours;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'time_zone_name': timeZoneName,
    'opening_hours': [for (final e in openingHours) e.toJson()],
  };
}

/// This object describes the rating of a user based on their Telegram Star
/// spending.
final class UserRating {
  /// An UserRating of its fields.
  const UserRating({
    required this.level,
    required this.rating,
    required this.currentLevelRating,
    this.nextLevelRating,
  });

  /// Reads an UserRating from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UserRating.fromJson(Map<String, Object?> json) => UserRating(
    level: (json['level']! as num).toInt(),
    rating: (json['rating']! as num).toInt(),
    currentLevelRating: (json['current_level_rating']! as num).toInt(),
    nextLevelRating: json['next_level_rating'] == null
        ? null
        : (json['next_level_rating']! as num).toInt(),
  );

  /// Current level of the user, indicating their reliability when purchasing
  /// digital goods and services. A higher level suggests a more trustworthy
  /// customer; a negative level is likely a reason for concern.
  final int level;

  /// Numerical value of the user's rating; the higher the rating, the better
  final int rating;

  /// The rating value required to get the current level
  final int currentLevelRating;

  /// Optional. The rating value required to get to the next level; omitted if
  /// the maximum level was reached
  final int? nextLevelRating;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'level': level,
    'rating': rating,
    'current_level_rating': currentLevelRating,
    'next_level_rating': ?nextLevelRating,
  };
}

/// Describes the position of a rectangle area on a story media or a TON wallet
/// card.
final class AreaPosition {
  /// An AreaPosition of its fields.
  const AreaPosition({
    required this.xPercentage,
    required this.yPercentage,
    required this.widthPercentage,
    required this.heightPercentage,
    required this.rotationAngle,
    required this.cornerRadiusPercentage,
  });

  /// Reads an AreaPosition from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory AreaPosition.fromJson(Map<String, Object?> json) => AreaPosition(
    xPercentage: (json['x_percentage']! as num).toDouble(),
    yPercentage: (json['y_percentage']! as num).toDouble(),
    widthPercentage: (json['width_percentage']! as num).toDouble(),
    heightPercentage: (json['height_percentage']! as num).toDouble(),
    rotationAngle: (json['rotation_angle']! as num).toDouble(),
    cornerRadiusPercentage: (json['corner_radius_percentage']! as num)
        .toDouble(),
  );

  /// The abscissa of the area's center, as a percentage of the media or the
  /// card width
  final double xPercentage;

  /// The ordinate of the area's center, as a percentage of the media or the
  /// card height
  final double yPercentage;

  /// The width of the area's rectangle, as a percentage of the media or the
  /// card width
  final double widthPercentage;

  /// The height of the area's rectangle, as a percentage of the media or the
  /// card height
  final double heightPercentage;

  /// The clockwise rotation angle of the rectangle, in degrees; 0-360
  final double rotationAngle;

  /// The radius of the rectangle corner rounding, as a percentage of the media
  /// or the card width
  final double cornerRadiusPercentage;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'x_percentage': xPercentage,
    'y_percentage': yPercentage,
    'width_percentage': widthPercentage,
    'height_percentage': heightPercentage,
    'rotation_angle': rotationAngle,
    'corner_radius_percentage': cornerRadiusPercentage,
  };
}

/// This object represents an NFT in the TON blockchain.
final class TonNft {
  /// A TonNft of its fields.
  const TonNft({
    required this.address,
    required this.index,
    required this.name,
    required this.description,
    this.collectionAddress,
    this.attributes,
    this.gift,
  });

  /// Reads a TonNft from the JSON of the Bot API; unknown fields are ignored.
  factory TonNft.fromJson(Map<String, Object?> json) => TonNft(
    address: json['address']! as String,
    collectionAddress: json['collection_address'] == null
        ? null
        : json['collection_address']! as String,
    index: json['index']! as String,
    name: json['name']! as String,
    description: json['description']! as String,
    attributes: json['attributes'] == null
        ? null
        : [
            for (final e in json['attributes']! as List<Object?>)
              TonNftAttribute.fromJson(e! as Map<String, Object?>),
          ],
    gift: json['gift'] == null
        ? null
        : UniqueGift.fromJson(json['gift']! as Map<String, Object?>),
  );

  /// Address of the NFT
  final String address;

  /// Optional. Address of the collection to which the NFT belongs; omitted if
  /// unknown
  final String? collectionAddress;

  /// Index of the NFT among all NFTs from the collection as a decimal number
  final String index;

  /// Name of the NFT
  final String name;

  /// Description of the NFT
  final String description;

  /// Optional. Attributes of the NFT
  final List<TonNftAttribute>? attributes;

  /// Optional. The unique gift corresponding to the NFT
  final UniqueGift? gift;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'address': address,
    'collection_address': ?collectionAddress,
    'index': index,
    'name': name,
    'description': description,
    if (attributes case final attributes?)
      'attributes': [for (final e in attributes) e.toJson()],
    'gift': ?gift?.toJson(),
  };
}

/// This object represents an attribute of an NFT in the TON blockchain.
final class TonNftAttribute {
  /// A TonNftAttribute of its fields.
  const TonNftAttribute({required this.traitType, required this.value});

  /// Reads a TonNftAttribute from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory TonNftAttribute.fromJson(Map<String, Object?> json) =>
      TonNftAttribute(
        traitType: json['trait_type']! as String,
        value: json['value']! as String,
      );

  /// Trait type of the attribute
  final String traitType;

  /// Value of the attribute
  final String value;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'trait_type': traitType, 'value': value};
}

/// This object describes a sticker on a TON wallet card.
final class TonWalletCardSticker {
  /// A TonWalletCardSticker of its fields.
  const TonWalletCardSticker({required this.position, required this.nft});

  /// Reads a TonWalletCardSticker from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory TonWalletCardSticker.fromJson(Map<String, Object?> json) =>
      TonWalletCardSticker(
        position: AreaPosition.fromJson(
          json['position']! as Map<String, Object?>,
        ),
        nft: TonNft.fromJson(json['nft']! as Map<String, Object?>),
      );

  /// Position of the sticker on the card
  final AreaPosition position;

  /// The NFT shown as the sticker
  final TonNft nft;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'position': position.toJson(),
    'nft': nft.toJson(),
  };
}

/// This object describes a TON wallet card, which is shown on the profile page
/// of a user to everyone.
final class TonWalletCard {
  /// A TonWalletCard of its fields.
  const TonWalletCard({
    required this.address,
    required this.amount,
    required this.stickers,
    this.backgroundNftAddress,
  });

  /// Reads a TonWalletCard from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory TonWalletCard.fromJson(Map<String, Object?> json) => TonWalletCard(
    address: json['address']! as String,
    amount: json['amount']! as String,
    stickers: [
      for (final e in json['stickers']! as List<Object?>)
        TonWalletCardSticker.fromJson(e! as Map<String, Object?>),
    ],
    backgroundNftAddress: json['background_nft_address'] == null
        ? null
        : json['background_nft_address']! as String,
  );

  /// Address of the wallet
  final String address;

  /// Balance of the wallet, in the smallest units of the cryptocurrency, as a
  /// decimal number
  final String amount;

  /// Stickers placed on the card
  final List<TonWalletCardSticker> stickers;

  /// Optional. Address of the NFT of one of the stickers, whose colors must be
  /// used for the card background; omitted if the default background must be
  /// used
  final String? backgroundNftAddress;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'address': address,
    'amount': amount,
    'stickers': [for (final e in stickers) e.toJson()],
    'background_nft_address': ?backgroundNftAddress,
  };
}

/// This object describes an emoji. Currently, it can be one of
sealed class EmojiType {
  const EmojiType();

  /// Reads the member the JSON describes; an unknown one is [UnknownEmojiType].
  factory EmojiType.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'emoji':
        return EmojiTypeEmoji.fromJson(json);
      case 'custom_emoji':
        return EmojiTypeCustomEmoji.fromJson(json);
      default:
        return UnknownEmojiType(json);
    }
  }

  /// The kind of EmojiType.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An EmojiType of a kind newer than the model, kept as Telegram sent it.
final class UnknownEmojiType extends EmojiType {
  /// The member [json].
  const UnknownEmojiType(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// A regular emoji.
final class EmojiTypeEmoji implements EmojiType {
  /// An EmojiTypeEmoji of its fields.
  const EmojiTypeEmoji({required this.emoji});

  /// Reads an EmojiTypeEmoji from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory EmojiTypeEmoji.fromJson(Map<String, Object?> json) =>
      EmojiTypeEmoji(emoji: json['emoji']! as String);

  /// The emoji
  final String emoji;

  @override
  String get type => 'emoji';

  @override
  Map<String, Object?> toJson() => {'type': 'emoji', 'emoji': emoji};
}

/// A custom emoji.
final class EmojiTypeCustomEmoji implements EmojiType {
  /// An EmojiTypeCustomEmoji of its fields.
  const EmojiTypeCustomEmoji({required this.customEmojiId});

  /// Reads an EmojiTypeCustomEmoji from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory EmojiTypeCustomEmoji.fromJson(Map<String, Object?> json) =>
      EmojiTypeCustomEmoji(customEmojiId: json['custom_emoji_id']! as String);

  /// Identifier of the custom emoji. Use getCustomEmojiStickers to get full
  /// information about the sticker.
  final String customEmojiId;

  @override
  String get type => 'custom_emoji';

  @override
  Map<String, Object?> toJson() => {
    'type': 'custom_emoji',
    'custom_emoji_id': customEmojiId,
  };
}

/// This object describes the theme of the screen for sharing a link to a user
/// or a chat. Currently, it can be one of
sealed class ChatShareTheme {
  const ChatShareTheme();

  /// Reads the member the JSON describes; an unknown one is [UnknownChatShareTheme].
  factory ChatShareTheme.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'emoji':
        return ChatShareThemeEmoji.fromJson(json);
      case 'unique_gift':
        return ChatShareThemeUniqueGift.fromJson(json);
      default:
        return UnknownChatShareTheme(json);
    }
  }

  /// The kind of ChatShareTheme.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A ChatShareTheme of a kind newer than the model, kept as Telegram sent it.
final class UnknownChatShareTheme extends ChatShareTheme {
  /// The member [json].
  const UnknownChatShareTheme(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The theme with emoji placed on a background.
final class ChatShareThemeEmoji implements ChatShareTheme {
  /// A ChatShareThemeEmoji of its fields.
  const ChatShareThemeEmoji({required this.emojis, this.backgroundBackdropId});

  /// Reads a ChatShareThemeEmoji from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ChatShareThemeEmoji.fromJson(Map<String, Object?> json) =>
      ChatShareThemeEmoji(
        emojis: [
          for (final e in json['emojis']! as List<Object?>)
            EmojiType.fromJson(e! as Map<String, Object?>),
        ],
        backgroundBackdropId: json['background_backdrop_id'] == null
            ? null
            : (json['background_backdrop_id']! as num).toInt(),
      );

  /// The emoji; 0-6 regular or custom emoji
  final List<EmojiType> emojis;

  /// Optional. Identifier of the backdrop used as the background; omitted if
  /// the default background is used. Use getChatShareThemeBackdrops to get
  /// details about the backdrop.
  final int? backgroundBackdropId;

  @override
  String get type => 'emoji';

  @override
  Map<String, Object?> toJson() => {
    'type': 'emoji',
    'emojis': [for (final e in emojis) e.toJson()],
    'background_backdrop_id': ?backgroundBackdropId,
  };
}

/// The theme based on a unique gift owned by the user or the chat.
final class ChatShareThemeUniqueGift implements ChatShareTheme {
  /// A ChatShareThemeUniqueGift of its fields.
  const ChatShareThemeUniqueGift({required this.gift});

  /// Reads a ChatShareThemeUniqueGift from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatShareThemeUniqueGift.fromJson(Map<String, Object?> json) =>
      ChatShareThemeUniqueGift(
        gift: UniqueGift.fromJson(json['gift']! as Map<String, Object?>),
      );

  /// The gift
  final UniqueGift gift;

  @override
  String get type => 'unique_gift';

  @override
  Map<String, Object?> toJson() => {
    'type': 'unique_gift',
    'gift': gift.toJson(),
  };
}

/// This object contains a list of backdrops, which can be used as the
/// background of a theme of the screen for sharing a link to a user or a chat.
final class ChatShareThemeBackdrops {
  /// A ChatShareThemeBackdrops of its fields.
  const ChatShareThemeBackdrops({required this.backdrops});

  /// Reads a ChatShareThemeBackdrops from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatShareThemeBackdrops.fromJson(Map<String, Object?> json) =>
      ChatShareThemeBackdrops(
        backdrops: [
          for (final e in json['backdrops']! as List<Object?>)
            ChatShareThemeBackdrop.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// The list of backdrops
  final List<ChatShareThemeBackdrop> backdrops;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'backdrops': [for (final e in backdrops) e.toJson()],
  };
}

/// This object describes a backdrop, which can be used as the background of a
/// theme of the screen for sharing a link to a user or a chat.
final class ChatShareThemeBackdrop {
  /// A ChatShareThemeBackdrop of its fields.
  const ChatShareThemeBackdrop({
    required this.id,
    required this.name,
    required this.colors,
  });

  /// Reads a ChatShareThemeBackdrop from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatShareThemeBackdrop.fromJson(Map<String, Object?> json) =>
      ChatShareThemeBackdrop(
        id: (json['id']! as num).toInt(),
        name: json['name']! as String,
        colors: UniqueGiftBackdropColors.fromJson(
          json['colors']! as Map<String, Object?>,
        ),
      );

  /// Unique identifier of the backdrop
  final int id;

  /// Name of the backdrop
  final String name;

  /// Colors of the backdrop
  final UniqueGiftBackdropColors colors;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'colors': colors.toJson(),
  };
}

/// Describes the physical address of a location.
final class LocationAddress {
  /// A LocationAddress of its fields.
  const LocationAddress({
    required this.countryCode,
    this.state,
    this.city,
    this.street,
  });

  /// Reads a LocationAddress from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory LocationAddress.fromJson(Map<String, Object?> json) =>
      LocationAddress(
        countryCode: json['country_code']! as String,
        state: json['state'] == null ? null : json['state']! as String,
        city: json['city'] == null ? null : json['city']! as String,
        street: json['street'] == null ? null : json['street']! as String,
      );

  /// The two-letter ISO 3166-1 alpha-2 country code of the country where the
  /// location is located
  final String countryCode;

  /// Optional. State of the location
  final String? state;

  /// Optional. City of the location
  final String? city;

  /// Optional. Street address of the location
  final String? street;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'country_code': countryCode,
    'state': ?state,
    'city': ?city,
    'street': ?street,
  };
}

/// Describes the type of a clickable area on a story. Currently, it can be one
/// of
sealed class StoryAreaType {
  const StoryAreaType();

  /// Reads the member the JSON describes; an unknown one is [UnknownStoryAreaType].
  factory StoryAreaType.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'location':
        return StoryAreaTypeLocation.fromJson(json);
      case 'suggested_reaction':
        return StoryAreaTypeSuggestedReaction.fromJson(json);
      case 'link':
        return StoryAreaTypeLink.fromJson(json);
      case 'weather':
        return StoryAreaTypeWeather.fromJson(json);
      case 'unique_gift':
        return StoryAreaTypeUniqueGift.fromJson(json);
      default:
        return UnknownStoryAreaType(json);
    }
  }

  /// The kind of StoryAreaType.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A StoryAreaType of a kind newer than the model, kept as Telegram sent it.
final class UnknownStoryAreaType extends StoryAreaType {
  /// The member [json].
  const UnknownStoryAreaType(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Describes a story area pointing to a location. Currently, a story can have
/// up to 10 location areas.
final class StoryAreaTypeLocation implements StoryAreaType {
  /// A StoryAreaTypeLocation of its fields.
  const StoryAreaTypeLocation({
    required this.latitude,
    required this.longitude,
    this.address,
  });

  /// Reads a StoryAreaTypeLocation from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory StoryAreaTypeLocation.fromJson(Map<String, Object?> json) =>
      StoryAreaTypeLocation(
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        address: json['address'] == null
            ? null
            : LocationAddress.fromJson(
                json['address']! as Map<String, Object?>,
              ),
      );

  /// Location latitude in degrees
  final double latitude;

  /// Location longitude in degrees
  final double longitude;

  /// Optional. Address of the location
  final LocationAddress? address;

  @override
  String get type => 'location';

  @override
  Map<String, Object?> toJson() => {
    'type': 'location',
    'latitude': latitude,
    'longitude': longitude,
    'address': ?address?.toJson(),
  };
}

/// Describes a story area pointing to a suggested reaction. Currently, a story
/// can have up to 5 suggested reaction areas.
final class StoryAreaTypeSuggestedReaction implements StoryAreaType {
  /// A StoryAreaTypeSuggestedReaction of its fields.
  const StoryAreaTypeSuggestedReaction({
    required this.reactionType,
    this.isDark,
    this.isFlipped,
  });

  /// Reads a StoryAreaTypeSuggestedReaction from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory StoryAreaTypeSuggestedReaction.fromJson(Map<String, Object?> json) =>
      StoryAreaTypeSuggestedReaction(
        reactionType: ReactionType.fromJson(
          json['reaction_type']! as Map<String, Object?>,
        ),
        isDark: json['is_dark'] == null ? null : json['is_dark']! as bool,
        isFlipped: json['is_flipped'] == null
            ? null
            : json['is_flipped']! as bool,
      );

  /// Type of the reaction
  final ReactionType reactionType;

  /// Optional. Pass True if the reaction area has a dark background
  final bool? isDark;

  /// Optional. Pass True if the reaction area corner is flipped
  final bool? isFlipped;

  @override
  String get type => 'suggested_reaction';

  @override
  Map<String, Object?> toJson() => {
    'type': 'suggested_reaction',
    'reaction_type': reactionType.toJson(),
    'is_dark': ?isDark,
    'is_flipped': ?isFlipped,
  };
}

/// Describes a story area pointing to an HTTP or tg:// link. Currently, a story
/// can have up to 3 link areas.
final class StoryAreaTypeLink implements StoryAreaType {
  /// A StoryAreaTypeLink of its fields.
  const StoryAreaTypeLink({required this.url});

  /// Reads a StoryAreaTypeLink from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory StoryAreaTypeLink.fromJson(Map<String, Object?> json) =>
      StoryAreaTypeLink(url: json['url']! as String);

  /// HTTP or tg:// URL to be opened when the area is clicked
  final String url;

  @override
  String get type => 'link';

  @override
  Map<String, Object?> toJson() => {'type': 'link', 'url': url};
}

/// Describes a story area containing weather information. Currently, a story
/// can have up to 3 weather areas.
final class StoryAreaTypeWeather implements StoryAreaType {
  /// A StoryAreaTypeWeather of its fields.
  const StoryAreaTypeWeather({
    required this.temperature,
    required this.emoji,
    required this.backgroundColor,
  });

  /// Reads a StoryAreaTypeWeather from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory StoryAreaTypeWeather.fromJson(Map<String, Object?> json) =>
      StoryAreaTypeWeather(
        temperature: (json['temperature']! as num).toDouble(),
        emoji: json['emoji']! as String,
        backgroundColor: (json['background_color']! as num).toInt(),
      );

  /// Temperature, in degrees Celsius
  final double temperature;

  /// Emoji representing the weather
  final String emoji;

  /// A color of the area background in the ARGB format
  final int backgroundColor;

  @override
  String get type => 'weather';

  @override
  Map<String, Object?> toJson() => {
    'type': 'weather',
    'temperature': temperature,
    'emoji': emoji,
    'background_color': backgroundColor,
  };
}

/// Describes a story area pointing to a unique gift. Currently, a story can
/// have at most 1 unique gift area.
final class StoryAreaTypeUniqueGift implements StoryAreaType {
  /// A StoryAreaTypeUniqueGift of its fields.
  const StoryAreaTypeUniqueGift({required this.name});

  /// Reads a StoryAreaTypeUniqueGift from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory StoryAreaTypeUniqueGift.fromJson(Map<String, Object?> json) =>
      StoryAreaTypeUniqueGift(name: json['name']! as String);

  /// Unique name of the gift
  final String name;

  @override
  String get type => 'unique_gift';

  @override
  Map<String, Object?> toJson() => {'type': 'unique_gift', 'name': name};
}

/// Describes a clickable area on a story media.
final class StoryArea {
  /// A StoryArea of its fields.
  const StoryArea({required this.position, required this.type});

  /// Reads a StoryArea from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory StoryArea.fromJson(Map<String, Object?> json) => StoryArea(
    position: AreaPosition.fromJson(json['position']! as Map<String, Object?>),
    type: StoryAreaType.fromJson(json['type']! as Map<String, Object?>),
  );

  /// Position of the area
  final AreaPosition position;

  /// Type of the area
  final StoryAreaType type;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'position': position.toJson(),
    'type': type.toJson(),
  };
}

/// Represents a location to which a chat is connected.
final class ChatLocation {
  /// A ChatLocation of its fields.
  const ChatLocation({required this.location, required this.address});

  /// Reads a ChatLocation from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatLocation.fromJson(Map<String, Object?> json) => ChatLocation(
    location: Location.fromJson(json['location']! as Map<String, Object?>),
    address: json['address']! as String,
  );

  /// The location to which the supergroup is connected. Can't be a live
  /// location.
  final Location location;

  /// Location address; 1-64 characters, as defined by the chat owner
  final String address;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'location': location.toJson(),
    'address': address,
  };
}

/// This object describes the type of a reaction. Currently, it can be one of
sealed class ReactionType {
  const ReactionType();

  /// Reads the member the JSON describes; an unknown one is [UnknownReactionType].
  factory ReactionType.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'emoji':
        return ReactionTypeEmoji.fromJson(json);
      case 'custom_emoji':
        return ReactionTypeCustomEmoji.fromJson(json);
      case 'paid':
        return ReactionTypePaid.fromJson(json);
      default:
        return UnknownReactionType(json);
    }
  }

  /// The kind of ReactionType.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A ReactionType of a kind newer than the model, kept as Telegram sent it.
final class UnknownReactionType extends ReactionType {
  /// The member [json].
  const UnknownReactionType(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The reaction is based on an emoji.
final class ReactionTypeEmoji implements ReactionType {
  /// A ReactionTypeEmoji of its fields.
  const ReactionTypeEmoji({required this.emoji});

  /// Reads a ReactionTypeEmoji from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ReactionTypeEmoji.fromJson(Map<String, Object?> json) =>
      ReactionTypeEmoji(emoji: json['emoji']! as String);

  /// Reaction emoji. Currently, it can be one of "", "", "", "", "", "", "",
  /// "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
  /// "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
  /// "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
  /// "", "", "", "", "", "", "", "", "", "", "", "".
  final String emoji;

  @override
  String get type => 'emoji';

  @override
  Map<String, Object?> toJson() => {'type': 'emoji', 'emoji': emoji};
}

/// The reaction is based on a custom emoji.
final class ReactionTypeCustomEmoji implements ReactionType {
  /// A ReactionTypeCustomEmoji of its fields.
  const ReactionTypeCustomEmoji({required this.customEmojiId});

  /// Reads a ReactionTypeCustomEmoji from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ReactionTypeCustomEmoji.fromJson(Map<String, Object?> json) =>
      ReactionTypeCustomEmoji(
        customEmojiId: json['custom_emoji_id']! as String,
      );

  /// Custom emoji identifier
  final String customEmojiId;

  @override
  String get type => 'custom_emoji';

  @override
  Map<String, Object?> toJson() => {
    'type': 'custom_emoji',
    'custom_emoji_id': customEmojiId,
  };
}

/// The reaction is paid.
final class ReactionTypePaid implements ReactionType {
  /// A ReactionTypePaid of its fields.
  const ReactionTypePaid();

  /// Reads a ReactionTypePaid from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ReactionTypePaid.fromJson(Map<String, Object?> _) =>
      const ReactionTypePaid();

  @override
  String get type => 'paid';

  @override
  Map<String, Object?> toJson() => {'type': 'paid'};
}

/// Represents a reaction added to a message along with the number of times it
/// was added.
final class ReactionCount {
  /// A ReactionCount of its fields.
  const ReactionCount({required this.type, required this.totalCount});

  /// Reads a ReactionCount from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ReactionCount.fromJson(Map<String, Object?> json) => ReactionCount(
    type: ReactionType.fromJson(json['type']! as Map<String, Object?>),
    totalCount: (json['total_count']! as num).toInt(),
  );

  /// Type of the reaction
  final ReactionType type;

  /// Number of times the reaction was added
  final int totalCount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'type': type.toJson(),
    'total_count': totalCount,
  };
}

/// This object represents a change of a reaction on a message performed by a
/// user.
final class MessageReactionUpdated {
  /// A MessageReactionUpdated of its fields.
  const MessageReactionUpdated({
    required this.chat,
    required this.messageId,
    required this.date,
    required this.oldReaction,
    required this.newReaction,
    this.user,
    this.actorChat,
  });

  /// Reads a MessageReactionUpdated from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory MessageReactionUpdated.fromJson(Map<String, Object?> json) =>
      MessageReactionUpdated(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageId: (json['message_id']! as num).toInt(),
        user: json['user'] == null
            ? null
            : User.fromJson(json['user']! as Map<String, Object?>),
        actorChat: json['actor_chat'] == null
            ? null
            : Chat.fromJson(json['actor_chat']! as Map<String, Object?>),
        date: (json['date']! as num).toInt(),
        oldReaction: [
          for (final e in json['old_reaction']! as List<Object?>)
            ReactionType.fromJson(e! as Map<String, Object?>),
        ],
        newReaction: [
          for (final e in json['new_reaction']! as List<Object?>)
            ReactionType.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// The chat containing the message the user reacted to
  final Chat chat;

  /// Unique identifier of the message inside the chat
  final int messageId;

  /// Optional. The user that changed the reaction, if the user isn't anonymous
  final User? user;

  /// Optional. The chat on behalf of which the reaction was changed, if the
  /// user is anonymous
  final Chat? actorChat;

  /// Date of the change in Unix time
  final int date;

  /// Previous list of reaction types that were set by the user
  final List<ReactionType> oldReaction;

  /// New list of reaction types that have been set by the user
  final List<ReactionType> newReaction;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'message_id': messageId,
    'user': ?user?.toJson(),
    'actor_chat': ?actorChat?.toJson(),
    'date': date,
    'old_reaction': [for (final e in oldReaction) e.toJson()],
    'new_reaction': [for (final e in newReaction) e.toJson()],
  };
}

/// This object represents reaction changes on a message with anonymous
/// reactions.
final class MessageReactionCountUpdated {
  /// A MessageReactionCountUpdated of its fields.
  const MessageReactionCountUpdated({
    required this.chat,
    required this.messageId,
    required this.date,
    required this.reactions,
  });

  /// Reads a MessageReactionCountUpdated from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory MessageReactionCountUpdated.fromJson(Map<String, Object?> json) =>
      MessageReactionCountUpdated(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageId: (json['message_id']! as num).toInt(),
        date: (json['date']! as num).toInt(),
        reactions: [
          for (final e in json['reactions']! as List<Object?>)
            ReactionCount.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// The chat containing the message
  final Chat chat;

  /// Unique message identifier inside the chat
  final int messageId;

  /// Date of the change in Unix time
  final int date;

  /// List of reactions that are present on the message
  final List<ReactionCount> reactions;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'message_id': messageId,
    'date': date,
    'reactions': [for (final e in reactions) e.toJson()],
  };
}

/// This object represents a forum topic.
final class ForumTopic {
  /// A ForumTopic of its fields.
  const ForumTopic({
    required this.messageThreadId,
    required this.name,
    required this.iconColor,
    this.iconCustomEmojiId,
    this.isNameImplicit,
  });

  /// Reads a ForumTopic from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ForumTopic.fromJson(Map<String, Object?> json) => ForumTopic(
    messageThreadId: (json['message_thread_id']! as num).toInt(),
    name: json['name']! as String,
    iconColor: (json['icon_color']! as num).toInt(),
    iconCustomEmojiId: json['icon_custom_emoji_id'] == null
        ? null
        : json['icon_custom_emoji_id']! as String,
    isNameImplicit: json['is_name_implicit'] == null
        ? null
        : json['is_name_implicit']! as bool,
  );

  /// Unique identifier of the forum topic
  final int messageThreadId;

  /// Name of the topic
  final String name;

  /// Color of the topic icon in RGB format
  final int iconColor;

  /// Optional. Unique identifier of the custom emoji shown as the topic icon
  final String? iconCustomEmojiId;

  /// Optional. True, if the name of the topic wasn't specified explicitly by
  /// its creator and likely needs to be changed by the bot
  final bool? isNameImplicit;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'message_thread_id': messageThreadId,
    'name': name,
    'icon_color': iconColor,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
    'is_name_implicit': ?isNameImplicit,
  };
}

/// This object describes the background of a gift.
final class GiftBackground {
  /// A GiftBackground of its fields.
  const GiftBackground({
    required this.centerColor,
    required this.edgeColor,
    required this.textColor,
  });

  /// Reads a GiftBackground from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory GiftBackground.fromJson(Map<String, Object?> json) => GiftBackground(
    centerColor: (json['center_color']! as num).toInt(),
    edgeColor: (json['edge_color']! as num).toInt(),
    textColor: (json['text_color']! as num).toInt(),
  );

  /// Center color of the background in RGB format
  final int centerColor;

  /// Edge color of the background in RGB format
  final int edgeColor;

  /// Text color of the background in RGB format
  final int textColor;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'center_color': centerColor,
    'edge_color': edgeColor,
    'text_color': textColor,
  };
}

/// This object represents a gift that can be sent by the bot.
final class Gift {
  /// A Gift of its fields.
  const Gift({
    required this.id,
    required this.sticker,
    required this.starCount,
    this.upgradeStarCount,
    this.isPremium,
    this.hasColors,
    this.totalCount,
    this.remainingCount,
    this.personalTotalCount,
    this.personalRemainingCount,
    this.background,
    this.uniqueGiftVariantCount,
    this.publisherChat,
  });

  /// Reads a Gift from the JSON of the Bot API; unknown fields are ignored.
  factory Gift.fromJson(Map<String, Object?> json) => Gift(
    id: json['id']! as String,
    sticker: Sticker.fromJson(json['sticker']! as Map<String, Object?>),
    starCount: (json['star_count']! as num).toInt(),
    upgradeStarCount: json['upgrade_star_count'] == null
        ? null
        : (json['upgrade_star_count']! as num).toInt(),
    isPremium: json['is_premium'] == null ? null : json['is_premium']! as bool,
    hasColors: json['has_colors'] == null ? null : json['has_colors']! as bool,
    totalCount: json['total_count'] == null
        ? null
        : (json['total_count']! as num).toInt(),
    remainingCount: json['remaining_count'] == null
        ? null
        : (json['remaining_count']! as num).toInt(),
    personalTotalCount: json['personal_total_count'] == null
        ? null
        : (json['personal_total_count']! as num).toInt(),
    personalRemainingCount: json['personal_remaining_count'] == null
        ? null
        : (json['personal_remaining_count']! as num).toInt(),
    background: json['background'] == null
        ? null
        : GiftBackground.fromJson(json['background']! as Map<String, Object?>),
    uniqueGiftVariantCount: json['unique_gift_variant_count'] == null
        ? null
        : (json['unique_gift_variant_count']! as num).toInt(),
    publisherChat: json['publisher_chat'] == null
        ? null
        : Chat.fromJson(json['publisher_chat']! as Map<String, Object?>),
  );

  /// Unique identifier of the gift
  final String id;

  /// The sticker that represents the gift
  final Sticker sticker;

  /// The number of Telegram Stars that must be paid to send the sticker
  final int starCount;

  /// Optional. The number of Telegram Stars that must be paid to upgrade the
  /// gift to a unique one
  final int? upgradeStarCount;

  /// Optional. True, if the gift can only be purchased by Telegram Premium
  /// subscribers
  final bool? isPremium;

  /// Optional. True, if the gift can be used (after being upgraded) to
  /// customize a user's appearance
  final bool? hasColors;

  /// Optional. The total number of gifts of this type that can be sent by all
  /// users; for limited gifts only
  final int? totalCount;

  /// Optional. The number of remaining gifts of this type that can be sent by
  /// all users; for limited gifts only
  final int? remainingCount;

  /// Optional. The total number of gifts of this type that can be sent by the
  /// bot; for limited gifts only
  final int? personalTotalCount;

  /// Optional. The number of remaining gifts of this type that can be sent by
  /// the bot; for limited gifts only
  final int? personalRemainingCount;

  /// Optional. Background of the gift
  final GiftBackground? background;

  /// Optional. The total number of different unique gifts that can be obtained
  /// by upgrading the gift
  final int? uniqueGiftVariantCount;

  /// Optional. Information about the chat that published the gift
  final Chat? publisherChat;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'sticker': sticker.toJson(),
    'star_count': starCount,
    'upgrade_star_count': ?upgradeStarCount,
    'is_premium': ?isPremium,
    'has_colors': ?hasColors,
    'total_count': ?totalCount,
    'remaining_count': ?remainingCount,
    'personal_total_count': ?personalTotalCount,
    'personal_remaining_count': ?personalRemainingCount,
    'background': ?background?.toJson(),
    'unique_gift_variant_count': ?uniqueGiftVariantCount,
    'publisher_chat': ?publisherChat?.toJson(),
  };
}

/// This object represents a list of gifts.
final class Gifts {
  /// A Gifts of its fields.
  const Gifts({required this.gifts});

  /// Reads a Gifts from the JSON of the Bot API; unknown fields are ignored.
  factory Gifts.fromJson(Map<String, Object?> json) => Gifts(
    gifts: [
      for (final e in json['gifts']! as List<Object?>)
        Gift.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// The list of gifts
  final List<Gift> gifts;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'gifts': [for (final e in gifts) e.toJson()],
  };
}

/// This object describes the model of a unique gift.
final class UniqueGiftModel {
  /// An UniqueGiftModel of its fields.
  const UniqueGiftModel({
    required this.name,
    required this.sticker,
    required this.rarityPerMille,
    this.rarity,
  });

  /// Reads an UniqueGiftModel from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UniqueGiftModel.fromJson(Map<String, Object?> json) =>
      UniqueGiftModel(
        name: json['name']! as String,
        sticker: Sticker.fromJson(json['sticker']! as Map<String, Object?>),
        rarityPerMille: (json['rarity_per_mille']! as num).toInt(),
        rarity: json['rarity'] == null ? null : json['rarity']! as String,
      );

  /// Name of the model
  final String name;

  /// The sticker that represents the unique gift
  final Sticker sticker;

  /// The number of unique gifts that receive this model for every 1000 gift
  /// upgrades. Always 0 for crafted gifts.
  final int rarityPerMille;

  /// Optional. Rarity of the model if it is a crafted model. Currently, can be
  /// “uncommon”, “rare”, “epic”, or “legendary”.
  final String? rarity;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': name,
    'sticker': sticker.toJson(),
    'rarity_per_mille': rarityPerMille,
    'rarity': ?rarity,
  };
}

/// This object describes the symbol shown on the pattern of a unique gift.
final class UniqueGiftSymbol {
  /// An UniqueGiftSymbol of its fields.
  const UniqueGiftSymbol({
    required this.name,
    required this.sticker,
    required this.rarityPerMille,
  });

  /// Reads an UniqueGiftSymbol from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UniqueGiftSymbol.fromJson(Map<String, Object?> json) =>
      UniqueGiftSymbol(
        name: json['name']! as String,
        sticker: Sticker.fromJson(json['sticker']! as Map<String, Object?>),
        rarityPerMille: (json['rarity_per_mille']! as num).toInt(),
      );

  /// Name of the symbol
  final String name;

  /// The sticker that represents the unique gift
  final Sticker sticker;

  /// The number of unique gifts that receive this symbol for every 1000 gifts
  /// upgraded
  final int rarityPerMille;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': name,
    'sticker': sticker.toJson(),
    'rarity_per_mille': rarityPerMille,
  };
}

/// This object describes the colors of the backdrop of a unique gift.
final class UniqueGiftBackdropColors {
  /// An UniqueGiftBackdropColors of its fields.
  const UniqueGiftBackdropColors({
    required this.centerColor,
    required this.edgeColor,
    required this.symbolColor,
    required this.textColor,
  });

  /// Reads an UniqueGiftBackdropColors from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory UniqueGiftBackdropColors.fromJson(Map<String, Object?> json) =>
      UniqueGiftBackdropColors(
        centerColor: (json['center_color']! as num).toInt(),
        edgeColor: (json['edge_color']! as num).toInt(),
        symbolColor: (json['symbol_color']! as num).toInt(),
        textColor: (json['text_color']! as num).toInt(),
      );

  /// The color in the center of the backdrop in RGB format
  final int centerColor;

  /// The color on the edges of the backdrop in RGB format
  final int edgeColor;

  /// The color to be applied to the symbol in RGB format
  final int symbolColor;

  /// The color for the text on the backdrop in RGB format
  final int textColor;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'center_color': centerColor,
    'edge_color': edgeColor,
    'symbol_color': symbolColor,
    'text_color': textColor,
  };
}

/// This object describes the backdrop of a unique gift.
final class UniqueGiftBackdrop {
  /// An UniqueGiftBackdrop of its fields.
  const UniqueGiftBackdrop({
    required this.name,
    required this.colors,
    required this.rarityPerMille,
  });

  /// Reads an UniqueGiftBackdrop from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory UniqueGiftBackdrop.fromJson(Map<String, Object?> json) =>
      UniqueGiftBackdrop(
        name: json['name']! as String,
        colors: UniqueGiftBackdropColors.fromJson(
          json['colors']! as Map<String, Object?>,
        ),
        rarityPerMille: (json['rarity_per_mille']! as num).toInt(),
      );

  /// Name of the backdrop
  final String name;

  /// Colors of the backdrop
  final UniqueGiftBackdropColors colors;

  /// The number of unique gifts that receive this backdrop for every 1000 gifts
  /// upgraded
  final int rarityPerMille;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': name,
    'colors': colors.toJson(),
    'rarity_per_mille': rarityPerMille,
  };
}

/// This object contains information about the color scheme for a user's name,
/// message replies and link previews based on a unique gift.
final class UniqueGiftColors {
  /// An UniqueGiftColors of its fields.
  const UniqueGiftColors({
    required this.modelCustomEmojiId,
    required this.symbolCustomEmojiId,
    required this.lightThemeMainColor,
    required this.lightThemeOtherColors,
    required this.darkThemeMainColor,
    required this.darkThemeOtherColors,
  });

  /// Reads an UniqueGiftColors from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UniqueGiftColors.fromJson(Map<String, Object?> json) =>
      UniqueGiftColors(
        modelCustomEmojiId: json['model_custom_emoji_id']! as String,
        symbolCustomEmojiId: json['symbol_custom_emoji_id']! as String,
        lightThemeMainColor: (json['light_theme_main_color']! as num).toInt(),
        lightThemeOtherColors: [
          for (final e in json['light_theme_other_colors']! as List<Object?>)
            (e! as num).toInt(),
        ],
        darkThemeMainColor: (json['dark_theme_main_color']! as num).toInt(),
        darkThemeOtherColors: [
          for (final e in json['dark_theme_other_colors']! as List<Object?>)
            (e! as num).toInt(),
        ],
      );

  /// Custom emoji identifier of the unique gift's model
  final String modelCustomEmojiId;

  /// Custom emoji identifier of the unique gift's symbol
  final String symbolCustomEmojiId;

  /// Main color used in light themes; RGB format
  final int lightThemeMainColor;

  /// List of 1-3 additional colors used in light themes; RGB format
  final List<int> lightThemeOtherColors;

  /// Main color used in dark themes; RGB format
  final int darkThemeMainColor;

  /// List of 1-3 additional colors used in dark themes; RGB format
  final List<int> darkThemeOtherColors;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'model_custom_emoji_id': modelCustomEmojiId,
    'symbol_custom_emoji_id': symbolCustomEmojiId,
    'light_theme_main_color': lightThemeMainColor,
    'light_theme_other_colors': lightThemeOtherColors,
    'dark_theme_main_color': darkThemeMainColor,
    'dark_theme_other_colors': darkThemeOtherColors,
  };
}

/// This object describes a unique gift that was upgraded from a regular gift.
final class UniqueGift {
  /// An UniqueGift of its fields.
  const UniqueGift({
    required this.giftId,
    required this.baseName,
    required this.name,
    required this.number,
    required this.model,
    required this.symbol,
    required this.backdrop,
    this.isPremium,
    this.isBurned,
    this.isFromBlockchain,
    this.colors,
    this.publisherChat,
  });

  /// Reads an UniqueGift from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UniqueGift.fromJson(Map<String, Object?> json) => UniqueGift(
    giftId: json['gift_id']! as String,
    baseName: json['base_name']! as String,
    name: json['name']! as String,
    number: (json['number']! as num).toInt(),
    model: UniqueGiftModel.fromJson(json['model']! as Map<String, Object?>),
    symbol: UniqueGiftSymbol.fromJson(json['symbol']! as Map<String, Object?>),
    backdrop: UniqueGiftBackdrop.fromJson(
      json['backdrop']! as Map<String, Object?>,
    ),
    isPremium: json['is_premium'] == null ? null : json['is_premium']! as bool,
    isBurned: json['is_burned'] == null ? null : json['is_burned']! as bool,
    isFromBlockchain: json['is_from_blockchain'] == null
        ? null
        : json['is_from_blockchain']! as bool,
    colors: json['colors'] == null
        ? null
        : UniqueGiftColors.fromJson(json['colors']! as Map<String, Object?>),
    publisherChat: json['publisher_chat'] == null
        ? null
        : Chat.fromJson(json['publisher_chat']! as Map<String, Object?>),
  );

  /// Identifier of the regular gift from which the gift was upgraded
  final String giftId;

  /// Human-readable name of the regular gift from which this unique gift was
  /// upgraded
  final String baseName;

  /// Unique name of the gift. This name can be used in https://t.me/nft/...
  /// links and story areas.
  final String name;

  /// Unique number of the upgraded gift among gifts upgraded from the same
  /// regular gift
  final int number;

  /// Model of the gift
  final UniqueGiftModel model;

  /// Symbol of the gift
  final UniqueGiftSymbol symbol;

  /// Backdrop of the gift
  final UniqueGiftBackdrop backdrop;

  /// Optional. True, if the original regular gift was exclusively purchasable
  /// by Telegram Premium subscribers
  final bool? isPremium;

  /// Optional. True, if the gift was used to craft another gift and isn't
  /// available anymore
  final bool? isBurned;

  /// Optional. True, if the gift is assigned from the TON blockchain and can't
  /// be resold or transferred in Telegram
  final bool? isFromBlockchain;

  /// Optional. The color scheme that can be used by the gift's owner for the
  /// chat's name, replies to messages and link previews; for business account
  /// gifts and gifts that are currently on sale only
  final UniqueGiftColors? colors;

  /// Optional. Information about the chat that published the gift
  final Chat? publisherChat;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'gift_id': giftId,
    'base_name': baseName,
    'name': name,
    'number': number,
    'model': model.toJson(),
    'symbol': symbol.toJson(),
    'backdrop': backdrop.toJson(),
    'is_premium': ?isPremium,
    'is_burned': ?isBurned,
    'is_from_blockchain': ?isFromBlockchain,
    'colors': ?colors?.toJson(),
    'publisher_chat': ?publisherChat?.toJson(),
  };
}

/// Describes a service message about a regular gift that was sent or received.
final class GiftInfo {
  /// A GiftInfo of its fields.
  const GiftInfo({
    required this.gift,
    this.ownedGiftId,
    this.convertStarCount,
    this.prepaidUpgradeStarCount,
    this.isUpgradeSeparate,
    this.canBeUpgraded,
    this.text,
    this.entities,
    this.isPrivate,
    this.uniqueGiftNumber,
  });

  /// Reads a GiftInfo from the JSON of the Bot API; unknown fields are ignored.
  factory GiftInfo.fromJson(Map<String, Object?> json) => GiftInfo(
    gift: Gift.fromJson(json['gift']! as Map<String, Object?>),
    ownedGiftId: json['owned_gift_id'] == null
        ? null
        : json['owned_gift_id']! as String,
    convertStarCount: json['convert_star_count'] == null
        ? null
        : (json['convert_star_count']! as num).toInt(),
    prepaidUpgradeStarCount: json['prepaid_upgrade_star_count'] == null
        ? null
        : (json['prepaid_upgrade_star_count']! as num).toInt(),
    isUpgradeSeparate: json['is_upgrade_separate'] == null
        ? null
        : json['is_upgrade_separate']! as bool,
    canBeUpgraded: json['can_be_upgraded'] == null
        ? null
        : json['can_be_upgraded']! as bool,
    text: json['text'] == null ? null : json['text']! as String,
    entities: json['entities'] == null
        ? null
        : [
            for (final e in json['entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    isPrivate: json['is_private'] == null ? null : json['is_private']! as bool,
    uniqueGiftNumber: json['unique_gift_number'] == null
        ? null
        : (json['unique_gift_number']! as num).toInt(),
  );

  /// Information about the gift
  final Gift gift;

  /// Optional. Unique identifier of the received gift for the bot; only present
  /// for gifts received on behalf of business accounts
  final String? ownedGiftId;

  /// Optional. Number of Telegram Stars that can be claimed by the receiver by
  /// converting the gift; omitted if conversion to Telegram Stars is impossible
  final int? convertStarCount;

  /// Optional. Number of Telegram Stars that were prepaid for the ability to
  /// upgrade the gift
  final int? prepaidUpgradeStarCount;

  /// Optional. True, if the gift's upgrade was purchased after the gift was
  /// sent
  final bool? isUpgradeSeparate;

  /// Optional. True, if the gift can be upgraded to a unique gift
  final bool? canBeUpgraded;

  /// Optional. Text of the message that was added to the gift
  final String? text;

  /// Optional. Special entities that appear in the text
  final List<MessageEntity>? entities;

  /// Optional. True, if the sender and gift text are shown only to the gift
  /// receiver; otherwise, everyone will be able to see them
  final bool? isPrivate;

  /// Optional. Unique number reserved for this gift when upgraded. See the
  /// number field in UniqueGift.
  final int? uniqueGiftNumber;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'gift': gift.toJson(),
    'owned_gift_id': ?ownedGiftId,
    'convert_star_count': ?convertStarCount,
    'prepaid_upgrade_star_count': ?prepaidUpgradeStarCount,
    'is_upgrade_separate': ?isUpgradeSeparate,
    'can_be_upgraded': ?canBeUpgraded,
    'text': ?text,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'is_private': ?isPrivate,
    'unique_gift_number': ?uniqueGiftNumber,
  };
}

/// Describes a service message about a unique gift that was sent or received.
final class UniqueGiftInfo {
  /// An UniqueGiftInfo of its fields.
  const UniqueGiftInfo({
    required this.gift,
    required this.origin,
    this.text,
    this.entities,
    this.isPrivate,
    this.lastResaleCurrency,
    this.lastResaleAmount,
    this.ownedGiftId,
    this.transferStarCount,
    this.nextTransferDate,
  });

  /// Reads an UniqueGiftInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UniqueGiftInfo.fromJson(Map<String, Object?> json) => UniqueGiftInfo(
    gift: UniqueGift.fromJson(json['gift']! as Map<String, Object?>),
    origin: json['origin']! as String,
    text: json['text'] == null ? null : json['text']! as String,
    entities: json['entities'] == null
        ? null
        : [
            for (final e in json['entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    isPrivate: json['is_private'] == null ? null : json['is_private']! as bool,
    lastResaleCurrency: json['last_resale_currency'] == null
        ? null
        : json['last_resale_currency']! as String,
    lastResaleAmount: json['last_resale_amount'] == null
        ? null
        : (json['last_resale_amount']! as num).toInt(),
    ownedGiftId: json['owned_gift_id'] == null
        ? null
        : json['owned_gift_id']! as String,
    transferStarCount: json['transfer_star_count'] == null
        ? null
        : (json['transfer_star_count']! as num).toInt(),
    nextTransferDate: json['next_transfer_date'] == null
        ? null
        : (json['next_transfer_date']! as num).toInt(),
  );

  /// Information about the gift
  final UniqueGift gift;

  /// Origin of the gift. Currently, either “upgrade” for gifts upgraded from
  /// regular gifts, “transfer” for gifts transferred from other users or
  /// channels, “resale” for gifts bought from other users, “gifted_upgrade” for
  /// upgrades purchased after the gift was sent, or “offer” for gifts bought or
  /// sold through gift purchase offers.
  final String origin;

  /// Optional. Text of the message that was added to the gift
  final String? text;

  /// Optional. Special entities that appear in the text
  final List<MessageEntity>? entities;

  /// Optional. True, if the sender and gift text are shown only to the gift
  /// receiver; otherwise, everyone will be able to see them
  final bool? isPrivate;

  /// Optional. For gifts bought from other users, the currency in which the
  /// payment for the gift was done. Currently, one of “XTR” for Telegram Stars
  /// or “TON” for TON grams.
  final String? lastResaleCurrency;

  /// Optional. For gifts bought from other users, the price paid for the gift
  /// in either Telegram Stars or nanograms
  final int? lastResaleAmount;

  /// Optional. Unique identifier of the received gift for the bot; only present
  /// for gifts received on behalf of business accounts
  final String? ownedGiftId;

  /// Optional. Number of Telegram Stars that must be paid to transfer the gift;
  /// omitted if the bot cannot transfer the gift
  final int? transferStarCount;

  /// Optional. Point in time (Unix timestamp) when the gift can be transferred.
  /// If it is in the past, then the gift can be transferred now.
  final int? nextTransferDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'gift': gift.toJson(),
    'origin': origin,
    'text': ?text,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'is_private': ?isPrivate,
    'last_resale_currency': ?lastResaleCurrency,
    'last_resale_amount': ?lastResaleAmount,
    'owned_gift_id': ?ownedGiftId,
    'transfer_star_count': ?transferStarCount,
    'next_transfer_date': ?nextTransferDate,
  };
}

/// This object describes a gift received and owned by a user or a chat.
/// Currently, it can be one of
sealed class OwnedGift {
  const OwnedGift();

  /// Reads the member the JSON describes; an unknown one is [UnknownOwnedGift].
  factory OwnedGift.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'regular':
        return OwnedGiftRegular.fromJson(json);
      case 'unique':
        return OwnedGiftUnique.fromJson(json);
      default:
        return UnknownOwnedGift(json);
    }
  }

  /// The kind of OwnedGift.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An OwnedGift of a kind newer than the model, kept as Telegram sent it.
final class UnknownOwnedGift extends OwnedGift {
  /// The member [json].
  const UnknownOwnedGift(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Describes a regular gift owned by a user or a chat.
final class OwnedGiftRegular implements OwnedGift {
  /// An OwnedGiftRegular of its fields.
  const OwnedGiftRegular({
    required this.gift,
    required this.sendDate,
    this.ownedGiftId,
    this.senderUser,
    this.text,
    this.entities,
    this.isPrivate,
    this.isSaved,
    this.canBeUpgraded,
    this.wasRefunded,
    this.convertStarCount,
    this.prepaidUpgradeStarCount,
    this.isUpgradeSeparate,
    this.uniqueGiftNumber,
  });

  /// Reads an OwnedGiftRegular from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory OwnedGiftRegular.fromJson(Map<String, Object?> json) =>
      OwnedGiftRegular(
        gift: Gift.fromJson(json['gift']! as Map<String, Object?>),
        ownedGiftId: json['owned_gift_id'] == null
            ? null
            : json['owned_gift_id']! as String,
        senderUser: json['sender_user'] == null
            ? null
            : User.fromJson(json['sender_user']! as Map<String, Object?>),
        sendDate: (json['send_date']! as num).toInt(),
        text: json['text'] == null ? null : json['text']! as String,
        entities: json['entities'] == null
            ? null
            : [
                for (final e in json['entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        isPrivate: json['is_private'] == null
            ? null
            : json['is_private']! as bool,
        isSaved: json['is_saved'] == null ? null : json['is_saved']! as bool,
        canBeUpgraded: json['can_be_upgraded'] == null
            ? null
            : json['can_be_upgraded']! as bool,
        wasRefunded: json['was_refunded'] == null
            ? null
            : json['was_refunded']! as bool,
        convertStarCount: json['convert_star_count'] == null
            ? null
            : (json['convert_star_count']! as num).toInt(),
        prepaidUpgradeStarCount: json['prepaid_upgrade_star_count'] == null
            ? null
            : (json['prepaid_upgrade_star_count']! as num).toInt(),
        isUpgradeSeparate: json['is_upgrade_separate'] == null
            ? null
            : json['is_upgrade_separate']! as bool,
        uniqueGiftNumber: json['unique_gift_number'] == null
            ? null
            : (json['unique_gift_number']! as num).toInt(),
      );

  /// Information about the regular gift
  final Gift gift;

  /// Optional. Unique identifier of the gift for the bot; for gifts received on
  /// behalf of business accounts only
  final String? ownedGiftId;

  /// Optional. Sender of the gift if it is a known user
  final User? senderUser;

  /// Date the gift was sent in Unix time
  final int sendDate;

  /// Optional. Text of the message that was added to the gift
  final String? text;

  /// Optional. Special entities that appear in the text
  final List<MessageEntity>? entities;

  /// Optional. True, if the sender and gift text are shown only to the gift
  /// receiver; otherwise, everyone will be able to see them
  final bool? isPrivate;

  /// Optional. True, if the gift is displayed on the account's profile page;
  /// for gifts received on behalf of business accounts only
  final bool? isSaved;

  /// Optional. True, if the gift can be upgraded to a unique gift; for gifts
  /// received on behalf of business accounts only
  final bool? canBeUpgraded;

  /// Optional. True, if the gift was refunded and isn't available anymore
  final bool? wasRefunded;

  /// Optional. Number of Telegram Stars that can be claimed by the receiver
  /// instead of the gift; omitted if the gift cannot be converted to Telegram
  /// Stars; for gifts received on behalf of business accounts only
  final int? convertStarCount;

  /// Optional. Number of Telegram Stars that were paid for the ability to
  /// upgrade the gift
  final int? prepaidUpgradeStarCount;

  /// Optional. True, if the gift's upgrade was purchased after the gift was
  /// sent; for gifts received on behalf of business accounts only
  final bool? isUpgradeSeparate;

  /// Optional. Unique number reserved for this gift when upgraded. See the
  /// number field in UniqueGift.
  final int? uniqueGiftNumber;

  @override
  String get type => 'regular';

  @override
  Map<String, Object?> toJson() => {
    'type': 'regular',
    'gift': gift.toJson(),
    'owned_gift_id': ?ownedGiftId,
    'sender_user': ?senderUser?.toJson(),
    'send_date': sendDate,
    'text': ?text,
    if (entities case final entities?)
      'entities': [for (final e in entities) e.toJson()],
    'is_private': ?isPrivate,
    'is_saved': ?isSaved,
    'can_be_upgraded': ?canBeUpgraded,
    'was_refunded': ?wasRefunded,
    'convert_star_count': ?convertStarCount,
    'prepaid_upgrade_star_count': ?prepaidUpgradeStarCount,
    'is_upgrade_separate': ?isUpgradeSeparate,
    'unique_gift_number': ?uniqueGiftNumber,
  };
}

/// Describes a unique gift received and owned by a user or a chat.
final class OwnedGiftUnique implements OwnedGift {
  /// An OwnedGiftUnique of its fields.
  const OwnedGiftUnique({
    required this.gift,
    required this.sendDate,
    this.ownedGiftId,
    this.senderUser,
    this.isSaved,
    this.canBeTransferred,
    this.transferStarCount,
    this.nextTransferDate,
  });

  /// Reads an OwnedGiftUnique from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory OwnedGiftUnique.fromJson(Map<String, Object?> json) =>
      OwnedGiftUnique(
        gift: UniqueGift.fromJson(json['gift']! as Map<String, Object?>),
        ownedGiftId: json['owned_gift_id'] == null
            ? null
            : json['owned_gift_id']! as String,
        senderUser: json['sender_user'] == null
            ? null
            : User.fromJson(json['sender_user']! as Map<String, Object?>),
        sendDate: (json['send_date']! as num).toInt(),
        isSaved: json['is_saved'] == null ? null : json['is_saved']! as bool,
        canBeTransferred: json['can_be_transferred'] == null
            ? null
            : json['can_be_transferred']! as bool,
        transferStarCount: json['transfer_star_count'] == null
            ? null
            : (json['transfer_star_count']! as num).toInt(),
        nextTransferDate: json['next_transfer_date'] == null
            ? null
            : (json['next_transfer_date']! as num).toInt(),
      );

  /// Information about the unique gift
  final UniqueGift gift;

  /// Optional. Unique identifier of the received gift for the bot; for gifts
  /// received on behalf of business accounts only
  final String? ownedGiftId;

  /// Optional. Sender of the gift if it is a known user
  final User? senderUser;

  /// Date the gift was sent in Unix time
  final int sendDate;

  /// Optional. True, if the gift is displayed on the account's profile page;
  /// for gifts received on behalf of business accounts only
  final bool? isSaved;

  /// Optional. True, if the gift can be transferred to another owner; for gifts
  /// received on behalf of business accounts only
  final bool? canBeTransferred;

  /// Optional. Number of Telegram Stars that must be paid to transfer the gift;
  /// omitted if the bot cannot transfer the gift
  final int? transferStarCount;

  /// Optional. Point in time (Unix timestamp) when the gift can be transferred.
  /// If it is in the past, then the gift can be transferred now.
  final int? nextTransferDate;

  @override
  String get type => 'unique';

  @override
  Map<String, Object?> toJson() => {
    'type': 'unique',
    'gift': gift.toJson(),
    'owned_gift_id': ?ownedGiftId,
    'sender_user': ?senderUser?.toJson(),
    'send_date': sendDate,
    'is_saved': ?isSaved,
    'can_be_transferred': ?canBeTransferred,
    'transfer_star_count': ?transferStarCount,
    'next_transfer_date': ?nextTransferDate,
  };
}

/// Contains the list of gifts received and owned by a user or a chat.
final class OwnedGifts {
  /// An OwnedGifts of its fields.
  const OwnedGifts({
    required this.totalCount,
    required this.gifts,
    this.nextOffset,
  });

  /// Reads an OwnedGifts from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory OwnedGifts.fromJson(Map<String, Object?> json) => OwnedGifts(
    totalCount: (json['total_count']! as num).toInt(),
    gifts: [
      for (final e in json['gifts']! as List<Object?>)
        OwnedGift.fromJson(e! as Map<String, Object?>),
    ],
    nextOffset: json['next_offset'] == null
        ? null
        : json['next_offset']! as String,
  );

  /// The total number of gifts owned by the user or the chat
  final int totalCount;

  /// The list of gifts
  final List<OwnedGift> gifts;

  /// Optional. Offset for the next request. If empty, then there are no more
  /// results.
  final String? nextOffset;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'total_count': totalCount,
    'gifts': [for (final e in gifts) e.toJson()],
    'next_offset': ?nextOffset,
  };
}

/// This object describes the access settings of a bot.
final class BotAccessSettings {
  /// A BotAccessSettings of its fields.
  const BotAccessSettings({required this.isAccessRestricted, this.addedUsers});

  /// Reads a BotAccessSettings from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BotAccessSettings.fromJson(Map<String, Object?> json) =>
      BotAccessSettings(
        isAccessRestricted: json['is_access_restricted']! as bool,
        addedUsers: json['added_users'] == null
            ? null
            : [
                for (final e in json['added_users']! as List<Object?>)
                  User.fromJson(e! as Map<String, Object?>),
              ],
      );

  /// True, if only selected users can access the bot. The bot's owner can
  /// always access it.
  final bool isAccessRestricted;

  /// Optional. The list of other users who have access to the bot if the access
  /// is restricted
  final List<User>? addedUsers;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'is_access_restricted': isAccessRestricted,
    if (addedUsers case final addedUsers?)
      'added_users': [for (final e in addedUsers) e.toJson()],
  };
}

/// This object describes the types of gifts that can be gifted to a user or a
/// chat.
final class AcceptedGiftTypes {
  /// An AcceptedGiftTypes of its fields.
  const AcceptedGiftTypes({
    required this.unlimitedGifts,
    required this.limitedGifts,
    required this.uniqueGifts,
    required this.premiumSubscription,
    required this.giftsFromChannels,
  });

  /// Reads an AcceptedGiftTypes from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory AcceptedGiftTypes.fromJson(Map<String, Object?> json) =>
      AcceptedGiftTypes(
        unlimitedGifts: json['unlimited_gifts']! as bool,
        limitedGifts: json['limited_gifts']! as bool,
        uniqueGifts: json['unique_gifts']! as bool,
        premiumSubscription: json['premium_subscription']! as bool,
        giftsFromChannels: json['gifts_from_channels']! as bool,
      );

  /// True, if unlimited regular gifts are accepted
  final bool unlimitedGifts;

  /// True, if limited regular gifts are accepted
  final bool limitedGifts;

  /// True, if unique gifts or gifts that can be upgraded to unique for free are
  /// accepted
  final bool uniqueGifts;

  /// True, if a Telegram Premium subscription is accepted
  final bool premiumSubscription;

  /// True, if transfers of unique gifts from channels are accepted
  final bool giftsFromChannels;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'unlimited_gifts': unlimitedGifts,
    'limited_gifts': limitedGifts,
    'unique_gifts': uniqueGifts,
    'premium_subscription': premiumSubscription,
    'gifts_from_channels': giftsFromChannels,
  };
}

/// Describes an amount of Telegram Stars.
final class StarAmount {
  /// A StarAmount of its fields.
  const StarAmount({required this.amount, this.nanostarAmount});

  /// Reads a StarAmount from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory StarAmount.fromJson(Map<String, Object?> json) => StarAmount(
    amount: (json['amount']! as num).toInt(),
    nanostarAmount: json['nanostar_amount'] == null
        ? null
        : (json['nanostar_amount']! as num).toInt(),
  );

  /// Integer amount of Telegram Stars, rounded to 0; can be negative
  final int amount;

  /// Optional. The number of 1/1000000000 shares of Telegram Stars; from
  /// -999999999 to 999999999; can be negative if and only if amount is
  /// non-positive
  final int? nanostarAmount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'amount': amount,
    'nanostar_amount': ?nanostarAmount,
  };
}

/// This object represents a bot command.
final class BotCommand {
  /// A BotCommand of its fields.
  const BotCommand({
    required this.command,
    required this.description,
    this.isEphemeral,
  });

  /// Reads a BotCommand from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BotCommand.fromJson(Map<String, Object?> json) => BotCommand(
    command: json['command']! as String,
    description: json['description']! as String,
    isEphemeral: json['is_ephemeral'] == null
        ? null
        : json['is_ephemeral']! as bool,
  );

  /// Text of the command; 1-32 characters. Can contain only lowercase English
  /// letters, digits and underscores.
  final String command;

  /// Description of the command; 1-256 characters
  final String description;

  /// Optional. True, if the command sends an ephemeral message, which can be
  /// seen only by the sender of the message and the bot
  final bool? isEphemeral;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'command': command,
    'description': description,
    'is_ephemeral': ?isEphemeral,
  };
}

/// This object represents the scope to which bot commands are applied.
/// Currently, the following 7 scopes are supported:
sealed class BotCommandScope {
  const BotCommandScope();

  /// Reads the member the JSON describes; an unknown one is [UnknownBotCommandScope].
  factory BotCommandScope.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'default':
        return BotCommandScopeDefault.fromJson(json);
      case 'all_private_chats':
        return BotCommandScopeAllPrivateChats.fromJson(json);
      case 'all_group_chats':
        return BotCommandScopeAllGroupChats.fromJson(json);
      case 'all_chat_administrators':
        return BotCommandScopeAllChatAdministrators.fromJson(json);
      case 'chat':
        return BotCommandScopeChat.fromJson(json);
      case 'chat_administrators':
        return BotCommandScopeChatAdministrators.fromJson(json);
      case 'chat_member':
        return BotCommandScopeChatMember.fromJson(json);
      default:
        return UnknownBotCommandScope(json);
    }
  }

  /// The kind of BotCommandScope.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A BotCommandScope of a kind newer than the model, kept as Telegram sent it.
final class UnknownBotCommandScope extends BotCommandScope {
  /// The member [json].
  const UnknownBotCommandScope(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents the default scope of bot commands. Default commands are used if
/// no commands with a narrower scope are specified for the user.
final class BotCommandScopeDefault implements BotCommandScope {
  /// A BotCommandScopeDefault of its fields.
  const BotCommandScopeDefault();

  /// Reads a BotCommandScopeDefault from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BotCommandScopeDefault.fromJson(Map<String, Object?> _) =>
      const BotCommandScopeDefault();

  @override
  String get type => 'default';

  @override
  Map<String, Object?> toJson() => {'type': 'default'};
}

/// Represents the scope of bot commands, covering all private chats.
final class BotCommandScopeAllPrivateChats implements BotCommandScope {
  /// A BotCommandScopeAllPrivateChats of its fields.
  const BotCommandScopeAllPrivateChats();

  /// Reads a BotCommandScopeAllPrivateChats from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory BotCommandScopeAllPrivateChats.fromJson(Map<String, Object?> _) =>
      const BotCommandScopeAllPrivateChats();

  @override
  String get type => 'all_private_chats';

  @override
  Map<String, Object?> toJson() => {'type': 'all_private_chats'};
}

/// Represents the scope of bot commands, covering all group and supergroup
/// chats.
final class BotCommandScopeAllGroupChats implements BotCommandScope {
  /// A BotCommandScopeAllGroupChats of its fields.
  const BotCommandScopeAllGroupChats();

  /// Reads a BotCommandScopeAllGroupChats from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BotCommandScopeAllGroupChats.fromJson(Map<String, Object?> _) =>
      const BotCommandScopeAllGroupChats();

  @override
  String get type => 'all_group_chats';

  @override
  Map<String, Object?> toJson() => {'type': 'all_group_chats'};
}

/// Represents the scope of bot commands, covering all group and supergroup chat
/// administrators.
final class BotCommandScopeAllChatAdministrators implements BotCommandScope {
  /// A BotCommandScopeAllChatAdministrators of its fields.
  const BotCommandScopeAllChatAdministrators();

  /// Reads a BotCommandScopeAllChatAdministrators from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory BotCommandScopeAllChatAdministrators.fromJson(
    Map<String, Object?> _,
  ) => const BotCommandScopeAllChatAdministrators();

  @override
  String get type => 'all_chat_administrators';

  @override
  Map<String, Object?> toJson() => {'type': 'all_chat_administrators'};
}

/// Represents the scope of bot commands, covering a specific chat.
final class BotCommandScopeChat implements BotCommandScope {
  /// A BotCommandScopeChat of its fields.
  const BotCommandScopeChat({required this.chatId});

  /// Reads a BotCommandScopeChat from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BotCommandScopeChat.fromJson(Map<String, Object?> json) =>
      BotCommandScopeChat(chatId: json['chat_id']!);

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username. Channel direct messages chats and channel chats
  /// aren't supported.
  final Object chatId;

  @override
  String get type => 'chat';

  @override
  Map<String, Object?> toJson() => {'type': 'chat', 'chat_id': chatId};
}

/// Represents the scope of bot commands, covering all administrators of a
/// specific group or supergroup chat.
final class BotCommandScopeChatAdministrators implements BotCommandScope {
  /// A BotCommandScopeChatAdministrators of its fields.
  const BotCommandScopeChatAdministrators({required this.chatId});

  /// Reads a BotCommandScopeChatAdministrators from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory BotCommandScopeChatAdministrators.fromJson(
    Map<String, Object?> json,
  ) => BotCommandScopeChatAdministrators(chatId: json['chat_id']!);

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username. Channel direct messages chats and channel chats
  /// aren't supported.
  final Object chatId;

  @override
  String get type => 'chat_administrators';

  @override
  Map<String, Object?> toJson() => {
    'type': 'chat_administrators',
    'chat_id': chatId,
  };
}

/// Represents the scope of bot commands, covering a specific member of a group
/// or supergroup chat.
final class BotCommandScopeChatMember implements BotCommandScope {
  /// A BotCommandScopeChatMember of its fields.
  const BotCommandScopeChatMember({required this.chatId, required this.userId});

  /// Reads a BotCommandScopeChatMember from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BotCommandScopeChatMember.fromJson(Map<String, Object?> json) =>
      BotCommandScopeChatMember(
        chatId: json['chat_id']!,
        userId: (json['user_id']! as num).toInt(),
      );

  /// Unique identifier for the target chat or username of the target supergroup
  /// in the format @username. Channel direct messages chats and channel chats
  /// aren't supported.
  final Object chatId;

  /// Unique identifier of the target user
  final int userId;

  @override
  String get type => 'chat_member';

  @override
  Map<String, Object?> toJson() => {
    'type': 'chat_member',
    'chat_id': chatId,
    'user_id': userId,
  };
}

/// This object represents the bot's name.
final class BotName {
  /// A BotName of its fields.
  const BotName({required this.name});

  /// Reads a BotName from the JSON of the Bot API; unknown fields are ignored.
  factory BotName.fromJson(Map<String, Object?> json) =>
      BotName(name: json['name']! as String);

  /// The bot's name
  final String name;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'name': name};
}

/// This object represents the bot's description.
final class BotDescription {
  /// A BotDescription of its fields.
  const BotDescription({required this.description});

  /// Reads a BotDescription from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BotDescription.fromJson(Map<String, Object?> json) =>
      BotDescription(description: json['description']! as String);

  /// The bot's description
  final String description;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'description': description};
}

/// This object represents the bot's short description.
final class BotShortDescription {
  /// A BotShortDescription of its fields.
  const BotShortDescription({required this.shortDescription});

  /// Reads a BotShortDescription from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BotShortDescription.fromJson(Map<String, Object?> json) =>
      BotShortDescription(
        shortDescription: json['short_description']! as String,
      );

  /// The bot's short description
  final String shortDescription;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'short_description': shortDescription};
}

/// This object describes the bot's menu button in a private chat. It should be
/// one of
///
/// If a menu button other than MenuButtonDefault is set for a private chat,
/// then it is applied in the chat. Otherwise the default menu button is
/// applied. By default, the menu button opens the list of bot commands.
sealed class MenuButton {
  const MenuButton();

  /// Reads the member the JSON describes; an unknown one is [UnknownMenuButton].
  factory MenuButton.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'commands':
        return MenuButtonCommands.fromJson(json);
      case 'web_app':
        return MenuButtonWebApp.fromJson(json);
      case 'default':
        return MenuButtonDefault.fromJson(json);
      default:
        return UnknownMenuButton(json);
    }
  }

  /// The kind of MenuButton.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A MenuButton of a kind newer than the model, kept as Telegram sent it.
final class UnknownMenuButton extends MenuButton {
  /// The member [json].
  const UnknownMenuButton(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents a menu button, which opens the bot's list of commands.
final class MenuButtonCommands implements MenuButton {
  /// A MenuButtonCommands of its fields.
  const MenuButtonCommands();

  /// Reads a MenuButtonCommands from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory MenuButtonCommands.fromJson(Map<String, Object?> _) =>
      const MenuButtonCommands();

  @override
  String get type => 'commands';

  @override
  Map<String, Object?> toJson() => {'type': 'commands'};
}

/// Represents a menu button, which launches a Web App.
final class MenuButtonWebApp implements MenuButton {
  /// A MenuButtonWebApp of its fields.
  const MenuButtonWebApp({required this.text, required this.webApp});

  /// Reads a MenuButtonWebApp from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MenuButtonWebApp.fromJson(Map<String, Object?> json) =>
      MenuButtonWebApp(
        text: json['text']! as String,
        webApp: WebAppInfo.fromJson(json['web_app']! as Map<String, Object?>),
      );

  /// Text on the button
  final String text;

  /// Description of the Web App that will be launched when the user presses the
  /// button. The Web App will be able to send an arbitrary message on behalf of
  /// the user using the method answerWebAppQuery. Alternatively, a t.me link to
  /// a Web App of the bot can be specified in the object instead of the Web
  /// App's URL, in which case the Web App will be opened as if the user pressed
  /// the link.
  final WebAppInfo webApp;

  @override
  String get type => 'web_app';

  @override
  Map<String, Object?> toJson() => {
    'type': 'web_app',
    'text': text,
    'web_app': webApp.toJson(),
  };
}

/// Describes that no specific value for the menu button was set.
final class MenuButtonDefault implements MenuButton {
  /// A MenuButtonDefault of its fields.
  const MenuButtonDefault();

  /// Reads a MenuButtonDefault from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory MenuButtonDefault.fromJson(Map<String, Object?> _) =>
      const MenuButtonDefault();

  @override
  String get type => 'default';

  @override
  Map<String, Object?> toJson() => {'type': 'default'};
}

/// This object describes the source of a chat boost. It can be one of
sealed class ChatBoostSource {
  const ChatBoostSource();

  /// Reads the member the JSON describes; an unknown one is [UnknownChatBoostSource].
  factory ChatBoostSource.fromJson(Map<String, Object?> json) {
    switch (json['source']) {
      case 'premium':
        return ChatBoostSourcePremium.fromJson(json);
      case 'gift_code':
        return ChatBoostSourceGiftCode.fromJson(json);
      case 'giveaway':
        return ChatBoostSourceGiveaway.fromJson(json);
      default:
        return UnknownChatBoostSource(json);
    }
  }

  /// The kind of ChatBoostSource.
  String get source;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A ChatBoostSource of a kind newer than the model, kept as Telegram sent it.
final class UnknownChatBoostSource extends ChatBoostSource {
  /// The member [json].
  const UnknownChatBoostSource(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get source => json['source'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The boost was obtained by subscribing to Telegram Premium or by gifting a
/// Telegram Premium subscription to another user.
final class ChatBoostSourcePremium implements ChatBoostSource {
  /// A ChatBoostSourcePremium of its fields.
  const ChatBoostSourcePremium({required this.user});

  /// Reads a ChatBoostSourcePremium from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatBoostSourcePremium.fromJson(Map<String, Object?> json) =>
      ChatBoostSourcePremium(
        user: User.fromJson(json['user']! as Map<String, Object?>),
      );

  /// User that boosted the chat
  final User user;

  @override
  String get source => 'premium';

  @override
  Map<String, Object?> toJson() => {'source': 'premium', 'user': user.toJson()};
}

/// The boost was obtained by the creation of Telegram Premium gift codes to
/// boost a chat. Each such code boosts the chat 4 times for the duration of the
/// corresponding Telegram Premium subscription.
final class ChatBoostSourceGiftCode implements ChatBoostSource {
  /// A ChatBoostSourceGiftCode of its fields.
  const ChatBoostSourceGiftCode({required this.user});

  /// Reads a ChatBoostSourceGiftCode from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatBoostSourceGiftCode.fromJson(Map<String, Object?> json) =>
      ChatBoostSourceGiftCode(
        user: User.fromJson(json['user']! as Map<String, Object?>),
      );

  /// User for whom the gift code was created
  final User user;

  @override
  String get source => 'gift_code';

  @override
  Map<String, Object?> toJson() => {
    'source': 'gift_code',
    'user': user.toJson(),
  };
}

/// The boost was obtained by the creation of a Telegram Premium or a Telegram
/// Star giveaway. This boosts the chat 4 times for the duration of the
/// corresponding Telegram Premium subscription for Telegram Premium giveaways
/// and prize_star_count / 500 times for one year for Telegram Star giveaways.
final class ChatBoostSourceGiveaway implements ChatBoostSource {
  /// A ChatBoostSourceGiveaway of its fields.
  const ChatBoostSourceGiveaway({
    required this.giveawayMessageId,
    this.user,
    this.prizeStarCount,
    this.isUnclaimed,
  });

  /// Reads a ChatBoostSourceGiveaway from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory ChatBoostSourceGiveaway.fromJson(Map<String, Object?> json) =>
      ChatBoostSourceGiveaway(
        giveawayMessageId: (json['giveaway_message_id']! as num).toInt(),
        user: json['user'] == null
            ? null
            : User.fromJson(json['user']! as Map<String, Object?>),
        prizeStarCount: json['prize_star_count'] == null
            ? null
            : (json['prize_star_count']! as num).toInt(),
        isUnclaimed: json['is_unclaimed'] == null
            ? null
            : json['is_unclaimed']! as bool,
      );

  /// Identifier of a message in the chat with the giveaway; the message could
  /// have been deleted already. May be 0 if the message isn't sent yet.
  final int giveawayMessageId;

  /// Optional. User that won the prize in the giveaway if any; for Telegram
  /// Premium giveaways only
  final User? user;

  /// Optional. The number of Telegram Stars to be split between giveaway
  /// winners; for Telegram Star giveaways only
  final int? prizeStarCount;

  /// Optional. True, if the giveaway was completed, but there was no user to
  /// win the prize
  final bool? isUnclaimed;

  @override
  String get source => 'giveaway';

  @override
  Map<String, Object?> toJson() => {
    'source': 'giveaway',
    'giveaway_message_id': giveawayMessageId,
    'user': ?user?.toJson(),
    'prize_star_count': ?prizeStarCount,
    'is_unclaimed': ?isUnclaimed,
  };
}

/// This object contains information about a chat boost.
final class ChatBoost {
  /// A ChatBoost of its fields.
  const ChatBoost({
    required this.boostId,
    required this.addDate,
    required this.expirationDate,
    required this.source,
  });

  /// Reads a ChatBoost from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatBoost.fromJson(Map<String, Object?> json) => ChatBoost(
    boostId: json['boost_id']! as String,
    addDate: (json['add_date']! as num).toInt(),
    expirationDate: (json['expiration_date']! as num).toInt(),
    source: ChatBoostSource.fromJson(json['source']! as Map<String, Object?>),
  );

  /// Unique identifier of the boost
  final String boostId;

  /// Point in time (Unix timestamp) when the chat was boosted
  final int addDate;

  /// Point in time (Unix timestamp) when the boost will automatically expire,
  /// unless the booster's Telegram Premium subscription is prolonged
  final int expirationDate;

  /// Source of the added boost
  final ChatBoostSource source;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'boost_id': boostId,
    'add_date': addDate,
    'expiration_date': expirationDate,
    'source': source.toJson(),
  };
}

/// This object represents a boost added to a chat or changed.
final class ChatBoostUpdated {
  /// A ChatBoostUpdated of its fields.
  const ChatBoostUpdated({required this.chat, required this.boost});

  /// Reads a ChatBoostUpdated from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatBoostUpdated.fromJson(Map<String, Object?> json) =>
      ChatBoostUpdated(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        boost: ChatBoost.fromJson(json['boost']! as Map<String, Object?>),
      );

  /// Chat which was boosted
  final Chat chat;

  /// Information about the chat boost
  final ChatBoost boost;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'boost': boost.toJson(),
  };
}

/// This object represents a boost removed from a chat.
final class ChatBoostRemoved {
  /// A ChatBoostRemoved of its fields.
  const ChatBoostRemoved({
    required this.chat,
    required this.boostId,
    required this.removeDate,
    required this.source,
  });

  /// Reads a ChatBoostRemoved from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatBoostRemoved.fromJson(Map<String, Object?> json) =>
      ChatBoostRemoved(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        boostId: json['boost_id']! as String,
        removeDate: (json['remove_date']! as num).toInt(),
        source: ChatBoostSource.fromJson(
          json['source']! as Map<String, Object?>,
        ),
      );

  /// Chat which was boosted
  final Chat chat;

  /// Unique identifier of the boost
  final String boostId;

  /// Point in time (Unix timestamp) when the boost was removed
  final int removeDate;

  /// Source of the removed boost
  final ChatBoostSource source;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'chat': chat.toJson(),
    'boost_id': boostId,
    'remove_date': removeDate,
    'source': source.toJson(),
  };
}

/// Describes a service message about the chat owner leaving the chat.
final class ChatOwnerLeft {
  /// A ChatOwnerLeft of its fields.
  const ChatOwnerLeft({this.newOwner});

  /// Reads a ChatOwnerLeft from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatOwnerLeft.fromJson(Map<String, Object?> json) => ChatOwnerLeft(
    newOwner: json['new_owner'] == null
        ? null
        : User.fromJson(json['new_owner']! as Map<String, Object?>),
  );

  /// Optional. The user who will become the new owner of the chat if the
  /// previous owner does not return to the chat
  final User? newOwner;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'new_owner': ?newOwner?.toJson()};
}

/// Describes a service message about an ownership change in the chat.
final class ChatOwnerChanged {
  /// A ChatOwnerChanged of its fields.
  const ChatOwnerChanged({required this.newOwner});

  /// Reads a ChatOwnerChanged from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ChatOwnerChanged.fromJson(Map<String, Object?> json) =>
      ChatOwnerChanged(
        newOwner: User.fromJson(json['new_owner']! as Map<String, Object?>),
      );

  /// The new owner of the chat
  final User newOwner;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'new_owner': newOwner.toJson()};
}

/// This object represents a list of boosts added to a chat by a user.
final class UserChatBoosts {
  /// An UserChatBoosts of its fields.
  const UserChatBoosts({required this.boosts});

  /// Reads an UserChatBoosts from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory UserChatBoosts.fromJson(Map<String, Object?> json) => UserChatBoosts(
    boosts: [
      for (final e in json['boosts']! as List<Object?>)
        ChatBoost.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// The list of boosts added to the chat by the user
  final List<ChatBoost> boosts;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'boosts': [for (final e in boosts) e.toJson()],
  };
}

/// Represents the rights of a business bot.
final class BusinessBotRights {
  /// A BusinessBotRights of its fields.
  const BusinessBotRights({
    this.canReply,
    this.canReadMessages,
    this.canDeleteSentMessages,
    this.canDeleteAllMessages,
    this.canEditName,
    this.canEditBio,
    this.canEditProfilePhoto,
    this.canEditUsername,
    this.canChangeGiftSettings,
    this.canViewGiftsAndStars,
    this.canConvertGiftsToStars,
    this.canTransferAndUpgradeGifts,
    this.canTransferStars,
    this.canManageStories,
  });

  /// Reads a BusinessBotRights from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory BusinessBotRights.fromJson(Map<String, Object?> json) =>
      BusinessBotRights(
        canReply: json['can_reply'] == null ? null : json['can_reply']! as bool,
        canReadMessages: json['can_read_messages'] == null
            ? null
            : json['can_read_messages']! as bool,
        canDeleteSentMessages: json['can_delete_sent_messages'] == null
            ? null
            : json['can_delete_sent_messages']! as bool,
        canDeleteAllMessages: json['can_delete_all_messages'] == null
            ? null
            : json['can_delete_all_messages']! as bool,
        canEditName: json['can_edit_name'] == null
            ? null
            : json['can_edit_name']! as bool,
        canEditBio: json['can_edit_bio'] == null
            ? null
            : json['can_edit_bio']! as bool,
        canEditProfilePhoto: json['can_edit_profile_photo'] == null
            ? null
            : json['can_edit_profile_photo']! as bool,
        canEditUsername: json['can_edit_username'] == null
            ? null
            : json['can_edit_username']! as bool,
        canChangeGiftSettings: json['can_change_gift_settings'] == null
            ? null
            : json['can_change_gift_settings']! as bool,
        canViewGiftsAndStars: json['can_view_gifts_and_stars'] == null
            ? null
            : json['can_view_gifts_and_stars']! as bool,
        canConvertGiftsToStars: json['can_convert_gifts_to_stars'] == null
            ? null
            : json['can_convert_gifts_to_stars']! as bool,
        canTransferAndUpgradeGifts:
            json['can_transfer_and_upgrade_gifts'] == null
            ? null
            : json['can_transfer_and_upgrade_gifts']! as bool,
        canTransferStars: json['can_transfer_stars'] == null
            ? null
            : json['can_transfer_stars']! as bool,
        canManageStories: json['can_manage_stories'] == null
            ? null
            : json['can_manage_stories']! as bool,
      );

  /// Optional. True, if the bot can send and edit messages in the private chats
  /// that had incoming messages in the last 24 hours
  final bool? canReply;

  /// Optional. True, if the bot can mark incoming private messages as read
  final bool? canReadMessages;

  /// Optional. True, if the bot can delete messages sent by the bot
  final bool? canDeleteSentMessages;

  /// Optional. True, if the bot can delete all private messages in managed
  /// chats
  final bool? canDeleteAllMessages;

  /// Optional. True, if the bot can edit the first and last name of the
  /// business account
  final bool? canEditName;

  /// Optional. True, if the bot can edit the bio of the business account
  final bool? canEditBio;

  /// Optional. True, if the bot can edit the profile photo of the business
  /// account
  final bool? canEditProfilePhoto;

  /// Optional. True, if the bot can edit the username of the business account
  final bool? canEditUsername;

  /// Optional. True, if the bot can change the privacy settings pertaining to
  /// gifts for the business account
  final bool? canChangeGiftSettings;

  /// Optional. True, if the bot can view gifts and the amount of Telegram Stars
  /// owned by the business account
  final bool? canViewGiftsAndStars;

  /// Optional. True, if the bot can convert regular gifts owned by the business
  /// account to Telegram Stars
  final bool? canConvertGiftsToStars;

  /// Optional. True, if the bot can transfer and upgrade gifts owned by the
  /// business account
  final bool? canTransferAndUpgradeGifts;

  /// Optional. True, if the bot can transfer Telegram Stars received by the
  /// business account to its own account, or use them to upgrade and transfer
  /// gifts
  final bool? canTransferStars;

  /// Optional. True, if the bot can post, edit and delete stories on behalf of
  /// the business account
  final bool? canManageStories;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'can_reply': ?canReply,
    'can_read_messages': ?canReadMessages,
    'can_delete_sent_messages': ?canDeleteSentMessages,
    'can_delete_all_messages': ?canDeleteAllMessages,
    'can_edit_name': ?canEditName,
    'can_edit_bio': ?canEditBio,
    'can_edit_profile_photo': ?canEditProfilePhoto,
    'can_edit_username': ?canEditUsername,
    'can_change_gift_settings': ?canChangeGiftSettings,
    'can_view_gifts_and_stars': ?canViewGiftsAndStars,
    'can_convert_gifts_to_stars': ?canConvertGiftsToStars,
    'can_transfer_and_upgrade_gifts': ?canTransferAndUpgradeGifts,
    'can_transfer_stars': ?canTransferStars,
    'can_manage_stories': ?canManageStories,
  };
}

/// Describes the connection of the bot with a business account.
final class BusinessConnection {
  /// A BusinessConnection of its fields.
  const BusinessConnection({
    required this.id,
    required this.user,
    required this.userChatId,
    required this.date,
    required this.isEnabled,
    this.rights,
  });

  /// Reads a BusinessConnection from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory BusinessConnection.fromJson(Map<String, Object?> json) =>
      BusinessConnection(
        id: json['id']! as String,
        user: User.fromJson(json['user']! as Map<String, Object?>),
        userChatId: (json['user_chat_id']! as num).toInt(),
        date: (json['date']! as num).toInt(),
        rights: json['rights'] == null
            ? null
            : BusinessBotRights.fromJson(
                json['rights']! as Map<String, Object?>,
              ),
        isEnabled: json['is_enabled']! as bool,
      );

  /// Unique identifier of the business connection
  final String id;

  /// Business account user that created the business connection
  final User user;

  /// Identifier of a private chat with the user who created the business
  /// connection. This number may have more than 32 significant bits and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a 64-bit integer or
  /// double-precision float type is safe for storing this identifier.
  final int userChatId;

  /// Date the connection was established in Unix time
  final int date;

  /// Optional. Rights of the business bot
  final BusinessBotRights? rights;

  /// True, if the connection is active
  final bool isEnabled;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'user': user.toJson(),
    'user_chat_id': userChatId,
    'date': date,
    'rights': ?rights?.toJson(),
    'is_enabled': isEnabled,
  };
}

/// This object is received when messages are deleted from a connected business
/// account.
final class BusinessMessagesDeleted {
  /// A BusinessMessagesDeleted of its fields.
  const BusinessMessagesDeleted({
    required this.businessConnectionId,
    required this.chat,
    required this.messageIds,
  });

  /// Reads a BusinessMessagesDeleted from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory BusinessMessagesDeleted.fromJson(Map<String, Object?> json) =>
      BusinessMessagesDeleted(
        businessConnectionId: json['business_connection_id']! as String,
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        messageIds: [
          for (final e in json['message_ids']! as List<Object?>)
            (e! as num).toInt(),
        ],
      );

  /// Unique identifier of the business connection
  final String businessConnectionId;

  /// Information about a chat in the business account. The bot may not have
  /// access to the chat or the corresponding user.
  final Chat chat;

  /// The list of identifiers of deleted messages in the chat of the business
  /// account
  final List<int> messageIds;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'business_connection_id': businessConnectionId,
    'chat': chat.toJson(),
    'message_ids': messageIds,
  };
}

/// Describes an inline message sent by a Web App on behalf of a user.
final class SentWebAppMessage {
  /// A SentWebAppMessage of its fields.
  const SentWebAppMessage({this.inlineMessageId});

  /// Reads a SentWebAppMessage from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SentWebAppMessage.fromJson(Map<String, Object?> json) =>
      SentWebAppMessage(
        inlineMessageId: json['inline_message_id'] == null
            ? null
            : json['inline_message_id']! as String,
      );

  /// Optional. Identifier of the sent inline message. Available only if there
  /// is an inline keyboard attached to the message.
  final String? inlineMessageId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'inline_message_id': ?inlineMessageId};
}

/// Describes an inline message sent by a guest bot.
final class SentGuestMessage {
  /// A SentGuestMessage of its fields.
  const SentGuestMessage({required this.inlineMessageId});

  /// Reads a SentGuestMessage from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SentGuestMessage.fromJson(Map<String, Object?> json) =>
      SentGuestMessage(inlineMessageId: json['inline_message_id']! as String);

  /// Identifier of the sent inline message
  final String inlineMessageId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'inline_message_id': inlineMessageId};
}

/// Describes an inline message to be sent by a user of a Mini App.
final class PreparedInlineMessage {
  /// A PreparedInlineMessage of its fields.
  const PreparedInlineMessage({required this.id, required this.expirationDate});

  /// Reads a PreparedInlineMessage from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory PreparedInlineMessage.fromJson(Map<String, Object?> json) =>
      PreparedInlineMessage(
        id: json['id']! as String,
        expirationDate: (json['expiration_date']! as num).toInt(),
      );

  /// Unique identifier of the prepared message
  final String id;

  /// Expiration date of the prepared message, in Unix time. Expired prepared
  /// messages can no longer be used.
  final int expirationDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'expiration_date': expirationDate,
  };
}

/// Describes a keyboard button to be used by a user of a Mini App.
final class PreparedKeyboardButton {
  /// A PreparedKeyboardButton of its fields.
  const PreparedKeyboardButton({required this.id});

  /// Reads a PreparedKeyboardButton from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory PreparedKeyboardButton.fromJson(Map<String, Object?> json) =>
      PreparedKeyboardButton(id: json['id']! as String);

  /// Unique identifier of the keyboard button
  final String id;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'id': id};
}

/// Describes why a request was unsuccessful.
final class ResponseParameters {
  /// A ResponseParameters of its fields.
  const ResponseParameters({this.migrateToChatId, this.retryAfter});

  /// Reads a ResponseParameters from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory ResponseParameters.fromJson(Map<String, Object?> json) =>
      ResponseParameters(
        migrateToChatId: json['migrate_to_chat_id'] == null
            ? null
            : (json['migrate_to_chat_id']! as num).toInt(),
        retryAfter: json['retry_after'] == null
            ? null
            : (json['retry_after']! as num).toInt(),
      );

  /// Optional. The group has been migrated to a supergroup with the specified
  /// identifier. This number may have more than 32 significant bits and some
  /// programming languages may have difficulty/silent defects in interpreting
  /// it. But it has at most 52 significant bits, so a signed 64-bit integer or
  /// double-precision float type is safe for storing this identifier.
  final int? migrateToChatId;

  /// Optional. In case of exceeding flood control, the number of seconds left
  /// to wait before the request can be repeated
  final int? retryAfter;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'migrate_to_chat_id': ?migrateToChatId,
    'retry_after': ?retryAfter,
  };
}

/// This object represents the content of a media message to be sent. It should
/// be one of
sealed class InputMedia {
  const InputMedia();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputMedia].
  factory InputMedia.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'animation':
        return InputMediaAnimation.fromJson(json);
      case 'audio':
        return InputMediaAudio.fromJson(json);
      case 'document':
        return InputMediaDocument.fromJson(json);
      case 'live_photo':
        return InputMediaLivePhoto.fromJson(json);
      case 'photo':
        return InputMediaPhoto.fromJson(json);
      case 'video':
        return InputMediaVideo.fromJson(json);
      default:
        return UnknownInputMedia(json);
    }
  }

  /// The kind of InputMedia.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputMedia of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputMedia extends InputMedia {
  /// The member [json].
  const UnknownInputMedia(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents an animation file (GIF or H.264/MPEG-4 AVC video without sound)
/// to be sent.
final class InputMediaAnimation
    implements
        InputPollMedia,
        InputPollOptionMedia,
        InputMedia,
        InputRichMedia {
  /// An InputMediaAnimation of its fields.
  const InputMediaAnimation({
    required this.media,
    this.thumbnail,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.width,
    this.height,
    this.duration,
    this.hasSpoiler,
  });

  /// Reads an InputMediaAnimation from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputMediaAnimation.fromJson(Map<String, Object?> json) =>
      InputMediaAnimation(
        media: InputFile.id(json['media']! as String),
        thumbnail: json['thumbnail'] == null
            ? null
            : InputFile.id(json['thumbnail']! as String),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        width: json['width'] == null ? null : (json['width']! as num).toInt(),
        height: json['height'] == null
            ? null
            : (json['height']! as num).toInt(),
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toInt(),
        hasSpoiler: json['has_spoiler'] == null
            ? null
            : json['has_spoiler']! as bool,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Thumbnail of the file sent; can be ignored if thumbnail
  /// generation for the file is supported server-side. The thumbnail should be
  /// in JPEG format and less than 200 kB in size. A thumbnail's width and
  /// height should not exceed 320. Ignored if the file is not uploaded using
  /// multipart/form-data. Thumbnails can't be reused and can only be uploaded
  /// as a new file, so you can pass “attach://&lt;file_attach_name&gt;” if the
  /// thumbnail was uploaded using multipart/form-data under
  /// &lt;file_attach_name&gt;. More information on Sending Files »
  final InputFile? thumbnail;

  /// Optional. Caption of the animation to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the animation caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Animation width
  final int? width;

  /// Optional. Animation height
  final int? height;

  /// Optional. Animation duration in seconds
  final int? duration;

  /// Optional. Pass True if the animation needs to be covered with a spoiler
  /// animation
  final bool? hasSpoiler;

  @override
  String get type => 'animation';

  @override
  Map<String, Object?> toJson() => {
    'type': 'animation',
    'media': media,
    'thumbnail': ?thumbnail,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'width': ?width,
    'height': ?height,
    'duration': ?duration,
    'has_spoiler': ?hasSpoiler,
  };
}

/// Represents an audio file to be treated as music to be sent.
final class InputMediaAudio
    implements InputPollMedia, InputMedia, InputRichMedia {
  /// An InputMediaAudio of its fields.
  const InputMediaAudio({
    required this.media,
    this.thumbnail,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.duration,
    this.performer,
    this.title,
  });

  /// Reads an InputMediaAudio from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputMediaAudio.fromJson(Map<String, Object?> json) =>
      InputMediaAudio(
        media: InputFile.id(json['media']! as String),
        thumbnail: json['thumbnail'] == null
            ? null
            : InputFile.id(json['thumbnail']! as String),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toInt(),
        performer: json['performer'] == null
            ? null
            : json['performer']! as String,
        title: json['title'] == null ? null : json['title']! as String,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Thumbnail of the file sent; can be ignored if thumbnail
  /// generation for the file is supported server-side. The thumbnail should be
  /// in JPEG format and less than 200 kB in size. A thumbnail's width and
  /// height should not exceed 320. Ignored if the file is not uploaded using
  /// multipart/form-data. Thumbnails can't be reused and can only be uploaded
  /// as a new file, so you can pass “attach://&lt;file_attach_name&gt;” if the
  /// thumbnail was uploaded using multipart/form-data under
  /// &lt;file_attach_name&gt;. More information on Sending Files »
  final InputFile? thumbnail;

  /// Optional. Caption of the audio to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the audio caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Duration of the audio in seconds
  final int? duration;

  /// Optional. Performer of the audio
  final String? performer;

  /// Optional. Title of the audio
  final String? title;

  @override
  String get type => 'audio';

  @override
  Map<String, Object?> toJson() => {
    'type': 'audio',
    'media': media,
    'thumbnail': ?thumbnail,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'duration': ?duration,
    'performer': ?performer,
    'title': ?title,
  };
}

/// Represents a general file to be sent.
final class InputMediaDocument
    implements InputPollMedia, InputMedia, InputRichMedia {
  /// An InputMediaDocument of its fields.
  const InputMediaDocument({
    required this.media,
    this.thumbnail,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.disableContentTypeDetection,
  });

  /// Reads an InputMediaDocument from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputMediaDocument.fromJson(Map<String, Object?> json) =>
      InputMediaDocument(
        media: InputFile.id(json['media']! as String),
        thumbnail: json['thumbnail'] == null
            ? null
            : InputFile.id(json['thumbnail']! as String),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        disableContentTypeDetection:
            json['disable_content_type_detection'] == null
            ? null
            : json['disable_content_type_detection']! as bool,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Thumbnail of the file sent; can be ignored if thumbnail
  /// generation for the file is supported server-side. The thumbnail should be
  /// in JPEG format and less than 200 kB in size. A thumbnail's width and
  /// height should not exceed 320. Ignored if the file is not uploaded using
  /// multipart/form-data. Thumbnails can't be reused and can only be uploaded
  /// as a new file, so you can pass “attach://&lt;file_attach_name&gt;” if the
  /// thumbnail was uploaded using multipart/form-data under
  /// &lt;file_attach_name&gt;. More information on Sending Files »
  final InputFile? thumbnail;

  /// Optional. Caption of the document to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the document caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Disables automatic server-side content type detection for files
  /// uploaded using multipart/form-data. Always True, if the document is sent
  /// as part of an album.
  final bool? disableContentTypeDetection;

  @override
  String get type => 'document';

  @override
  Map<String, Object?> toJson() => {
    'type': 'document',
    'media': media,
    'thumbnail': ?thumbnail,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'disable_content_type_detection': ?disableContentTypeDetection,
  };
}

/// Represents an HTTP link to be sent.
final class InputMediaLink implements InputPollOptionMedia {
  /// An InputMediaLink of its fields.
  const InputMediaLink({required this.url});

  /// Reads an InputMediaLink from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputMediaLink.fromJson(Map<String, Object?> json) =>
      InputMediaLink(url: json['url']! as String);

  /// HTTP URL of the link
  final String url;

  @override
  String get type => 'link';

  @override
  Map<String, Object?> toJson() => {'type': 'link', 'url': url};
}

/// Represents a live photo to be sent.
final class InputMediaLivePhoto
    implements InputPollMedia, InputPollOptionMedia, InputMedia {
  /// An InputMediaLivePhoto of its fields.
  const InputMediaLivePhoto({
    required this.media,
    required this.photo,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasSpoiler,
  });

  /// Reads an InputMediaLivePhoto from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputMediaLivePhoto.fromJson(Map<String, Object?> json) =>
      InputMediaLivePhoto(
        media: InputFile.id(json['media']! as String),
        photo: InputFile.id(json['photo']! as String),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        hasSpoiler: json['has_spoiler'] == null
            ? null
            : json['has_spoiler']! as bool,
      );

  /// Video of the live photo to send. Pass a file_id to send a file that exists
  /// on the Telegram servers (recommended) or pass
  /// “attach://&lt;file_attach_name&gt;” to upload a new one using
  /// multipart/form-data under &lt;file_attach_name&gt; name. More information
  /// on Sending Files ». Sending live photos by a URL is currently unsupported.
  final InputFile media;

  /// The static photo to send. Pass a file_id to send a file that exists on the
  /// Telegram servers (recommended) or pass “attach://&lt;file_attach_name&gt;”
  /// to upload a new one using multipart/form-data under
  /// &lt;file_attach_name&gt; name. More information on Sending Files ».
  /// Sending live photos by a URL is currently unsupported.
  final InputFile photo;

  /// Optional. Caption of the live photo to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the live photo caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Pass True if the live photo needs to be covered with a spoiler
  /// animation
  final bool? hasSpoiler;

  @override
  String get type => 'live_photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'live_photo',
    'media': media,
    'photo': photo,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_spoiler': ?hasSpoiler,
  };
}

/// Represents a location to be sent.
final class InputMediaLocation implements InputPollMedia, InputPollOptionMedia {
  /// An InputMediaLocation of its fields.
  const InputMediaLocation({
    required this.latitude,
    required this.longitude,
    this.horizontalAccuracy,
  });

  /// Reads an InputMediaLocation from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputMediaLocation.fromJson(Map<String, Object?> json) =>
      InputMediaLocation(
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        horizontalAccuracy: json['horizontal_accuracy'] == null
            ? null
            : (json['horizontal_accuracy']! as num).toDouble(),
      );

  /// Latitude of the location
  final double latitude;

  /// Longitude of the location
  final double longitude;

  /// Optional. The radius of uncertainty for the location, measured in meters;
  /// 0-1500
  final double? horizontalAccuracy;

  @override
  String get type => 'location';

  @override
  Map<String, Object?> toJson() => {
    'type': 'location',
    'latitude': latitude,
    'longitude': longitude,
    'horizontal_accuracy': ?horizontalAccuracy,
  };
}

/// Represents a photo to be sent.
final class InputMediaPhoto
    implements
        InputPollMedia,
        InputPollOptionMedia,
        InputMedia,
        InputRichMedia {
  /// An InputMediaPhoto of its fields.
  const InputMediaPhoto({
    required this.media,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.hasSpoiler,
  });

  /// Reads an InputMediaPhoto from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputMediaPhoto.fromJson(Map<String, Object?> json) =>
      InputMediaPhoto(
        media: InputFile.id(json['media']! as String),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        hasSpoiler: json['has_spoiler'] == null
            ? null
            : json['has_spoiler']! as bool,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Caption of the photo to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the photo caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Pass True if the photo needs to be covered with a spoiler
  /// animation
  final bool? hasSpoiler;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'photo',
    'media': media,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'has_spoiler': ?hasSpoiler,
  };
}

/// Represents a sticker file to be sent.
final class InputMediaSticker implements InputPollOptionMedia {
  /// An InputMediaSticker of its fields.
  const InputMediaSticker({required this.media, this.emoji});

  /// Reads an InputMediaSticker from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputMediaSticker.fromJson(Map<String, Object?> json) =>
      InputMediaSticker(
        media: InputFile.id(json['media']! as String),
        emoji: json['emoji'] == null ? null : json['emoji']! as String,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a .WEBP
  /// sticker from the Internet, or pass “attach://&lt;file_attach_name&gt;” to
  /// upload a new .WEBP, .TGS, or .WEBM sticker using multipart/form-data under
  /// &lt;file_attach_name&gt; name. More information on Sending Files »
  final InputFile media;

  /// Optional. Emoji associated with the sticker; only for just uploaded
  /// stickers
  final String? emoji;

  @override
  String get type => 'sticker';

  @override
  Map<String, Object?> toJson() => {
    'type': 'sticker',
    'media': media,
    'emoji': ?emoji,
  };
}

/// Represents a venue to be sent.
final class InputMediaVenue implements InputPollMedia, InputPollOptionMedia {
  /// An InputMediaVenue of its fields.
  const InputMediaVenue({
    required this.latitude,
    required this.longitude,
    required this.title,
    required this.address,
    this.foursquareId,
    this.foursquareType,
    this.googlePlaceId,
    this.googlePlaceType,
  });

  /// Reads an InputMediaVenue from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputMediaVenue.fromJson(Map<String, Object?> json) =>
      InputMediaVenue(
        latitude: (json['latitude']! as num).toDouble(),
        longitude: (json['longitude']! as num).toDouble(),
        title: json['title']! as String,
        address: json['address']! as String,
        foursquareId: json['foursquare_id'] == null
            ? null
            : json['foursquare_id']! as String,
        foursquareType: json['foursquare_type'] == null
            ? null
            : json['foursquare_type']! as String,
        googlePlaceId: json['google_place_id'] == null
            ? null
            : json['google_place_id']! as String,
        googlePlaceType: json['google_place_type'] == null
            ? null
            : json['google_place_type']! as String,
      );

  /// Latitude of the location
  final double latitude;

  /// Longitude of the location
  final double longitude;

  /// Name of the venue
  final String title;

  /// Address of the venue
  final String address;

  /// Optional. Foursquare identifier of the venue
  final String? foursquareId;

  /// Optional. Foursquare type of the venue, if known. (For example,
  /// “arts_entertainment/default”, “arts_entertainment/aquarium” or
  /// “food/icecream”.)
  final String? foursquareType;

  /// Optional. Google Places identifier of the venue
  final String? googlePlaceId;

  /// Optional. Google Places type of the venue. (See supported types.)
  final String? googlePlaceType;

  @override
  String get type => 'venue';

  @override
  Map<String, Object?> toJson() => {
    'type': 'venue',
    'latitude': latitude,
    'longitude': longitude,
    'title': title,
    'address': address,
    'foursquare_id': ?foursquareId,
    'foursquare_type': ?foursquareType,
    'google_place_id': ?googlePlaceId,
    'google_place_type': ?googlePlaceType,
  };
}

/// Represents a video to be sent.
final class InputMediaVideo
    implements
        InputPollMedia,
        InputPollOptionMedia,
        InputMedia,
        InputRichMedia {
  /// An InputMediaVideo of its fields.
  const InputMediaVideo({
    required this.media,
    this.thumbnail,
    this.cover,
    this.startTimestamp,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.showCaptionAboveMedia,
    this.width,
    this.height,
    this.duration,
    this.supportsStreaming,
    this.hasSpoiler,
  });

  /// Reads an InputMediaVideo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory InputMediaVideo.fromJson(Map<String, Object?> json) =>
      InputMediaVideo(
        media: InputFile.id(json['media']! as String),
        thumbnail: json['thumbnail'] == null
            ? null
            : InputFile.id(json['thumbnail']! as String),
        cover: json['cover'] == null
            ? null
            : InputFile.id(json['cover']! as String),
        startTimestamp: json['start_timestamp'] == null
            ? null
            : (json['start_timestamp']! as num).toInt(),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        showCaptionAboveMedia: json['show_caption_above_media'] == null
            ? null
            : json['show_caption_above_media']! as bool,
        width: json['width'] == null ? null : (json['width']! as num).toInt(),
        height: json['height'] == null
            ? null
            : (json['height']! as num).toInt(),
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toInt(),
        supportsStreaming: json['supports_streaming'] == null
            ? null
            : json['supports_streaming']! as bool,
        hasSpoiler: json['has_spoiler'] == null
            ? null
            : json['has_spoiler']! as bool,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Thumbnail of the file sent; can be ignored if thumbnail
  /// generation for the file is supported server-side. The thumbnail should be
  /// in JPEG format and less than 200 kB in size. A thumbnail's width and
  /// height should not exceed 320. Ignored if the file is not uploaded using
  /// multipart/form-data. Thumbnails can't be reused and can only be uploaded
  /// as a new file, so you can pass “attach://&lt;file_attach_name&gt;” if the
  /// thumbnail was uploaded using multipart/form-data under
  /// &lt;file_attach_name&gt;. More information on Sending Files »
  final InputFile? thumbnail;

  /// Optional. Cover for the video in the message. Pass a file_id to send a
  /// file that exists on the Telegram servers (recommended), pass an HTTP URL
  /// for Telegram to get a file from the Internet, or pass
  /// “attach://&lt;file_attach_name&gt;” to upload a new one using
  /// multipart/form-data under &lt;file_attach_name&gt; name. More information
  /// on Sending Files »
  final InputFile? cover;

  /// Optional. Start timestamp for the video in the message
  final int? startTimestamp;

  /// Optional. Caption of the video to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the video caption. See formatting
  /// options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Pass True if the caption must be shown above the message media
  final bool? showCaptionAboveMedia;

  /// Optional. Video width
  final int? width;

  /// Optional. Video height
  final int? height;

  /// Optional. Video duration in seconds
  final int? duration;

  /// Optional. Pass True if the uploaded video is suitable for streaming
  final bool? supportsStreaming;

  /// Optional. Pass True if the video needs to be covered with a spoiler
  /// animation
  final bool? hasSpoiler;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'media': media,
    'thumbnail': ?thumbnail,
    'cover': ?cover,
    'start_timestamp': ?startTimestamp,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'show_caption_above_media': ?showCaptionAboveMedia,
    'width': ?width,
    'height': ?height,
    'duration': ?duration,
    'supports_streaming': ?supportsStreaming,
    'has_spoiler': ?hasSpoiler,
  };
}

/// Represents a voice message file to be sent.
final class InputMediaVoiceNote implements InputRichMedia {
  /// An InputMediaVoiceNote of its fields.
  const InputMediaVoiceNote({
    required this.media,
    this.caption,
    this.parseMode,
    this.captionEntities,
    this.duration,
  });

  /// Reads an InputMediaVoiceNote from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputMediaVoiceNote.fromJson(Map<String, Object?> json) =>
      InputMediaVoiceNote(
        media: InputFile.id(json['media']! as String),
        caption: json['caption'] == null ? null : json['caption']! as String,
        parseMode: json['parse_mode'] == null
            ? null
            : json['parse_mode']! as String,
        captionEntities: json['caption_entities'] == null
            ? null
            : [
                for (final e in json['caption_entities']! as List<Object?>)
                  MessageEntity.fromJson(e! as Map<String, Object?>),
              ],
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toInt(),
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Caption of the voice message to be sent, 0-1024 characters after
  /// entities parsing
  final String? caption;

  /// Optional. Mode for parsing entities in the voice message caption. See
  /// formatting options for more details.
  final String? parseMode;

  /// Optional. List of special entities that appear in the caption, which can
  /// be specified instead of parse_mode
  final List<MessageEntity>? captionEntities;

  /// Optional. Duration of the voice message in seconds
  final int? duration;

  @override
  String get type => 'voice_note';

  @override
  Map<String, Object?> toJson() => {
    'type': 'voice_note',
    'media': media,
    'caption': ?caption,
    'parse_mode': ?parseMode,
    if (captionEntities case final captionEntities?)
      'caption_entities': [for (final e in captionEntities) e.toJson()],
    'duration': ?duration,
  };
}

/// This object describes the paid media to be sent. Currently, it can be one of
sealed class InputPaidMedia {
  const InputPaidMedia();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputPaidMedia].
  factory InputPaidMedia.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'live_photo':
        return InputPaidMediaLivePhoto.fromJson(json);
      case 'photo':
        return InputPaidMediaPhoto.fromJson(json);
      case 'video':
        return InputPaidMediaVideo.fromJson(json);
      default:
        return UnknownInputPaidMedia(json);
    }
  }

  /// The kind of InputPaidMedia.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputPaidMedia of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputPaidMedia extends InputPaidMedia {
  /// The member [json].
  const UnknownInputPaidMedia(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The paid media to send is a live photo.
final class InputPaidMediaLivePhoto implements InputPaidMedia {
  /// An InputPaidMediaLivePhoto of its fields.
  const InputPaidMediaLivePhoto({required this.media, required this.photo});

  /// Reads an InputPaidMediaLivePhoto from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputPaidMediaLivePhoto.fromJson(Map<String, Object?> json) =>
      InputPaidMediaLivePhoto(
        media: InputFile.id(json['media']! as String),
        photo: InputFile.id(json['photo']! as String),
      );

  /// Video of the live photo to send. Pass a file_id to send a file that exists
  /// on the Telegram servers (recommended) or pass
  /// “attach://&lt;file_attach_name&gt;” to upload a new one using
  /// multipart/form-data under &lt;file_attach_name&gt; name. More information
  /// on Sending Files ». Sending live photos by a URL is currently unsupported.
  final InputFile media;

  /// The static photo to send. Pass a file_id to send a file that exists on the
  /// Telegram servers (recommended) or pass “attach://&lt;file_attach_name&gt;”
  /// to upload a new one using multipart/form-data under
  /// &lt;file_attach_name&gt; name. More information on Sending Files ».
  /// Sending live photos by a URL is currently unsupported.
  final InputFile photo;

  @override
  String get type => 'live_photo';

  @override
  Map<String, Object?> toJson() => {
    'type': 'live_photo',
    'media': media,
    'photo': photo,
  };
}

/// The paid media to send is a photo.
final class InputPaidMediaPhoto implements InputPaidMedia {
  /// An InputPaidMediaPhoto of its fields.
  const InputPaidMediaPhoto({required this.media});

  /// Reads an InputPaidMediaPhoto from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputPaidMediaPhoto.fromJson(Map<String, Object?> json) =>
      InputPaidMediaPhoto(media: InputFile.id(json['media']! as String));

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {'type': 'photo', 'media': media};
}

/// The paid media to send is a video.
final class InputPaidMediaVideo implements InputPaidMedia {
  /// An InputPaidMediaVideo of its fields.
  const InputPaidMediaVideo({
    required this.media,
    this.thumbnail,
    this.cover,
    this.startTimestamp,
    this.width,
    this.height,
    this.duration,
    this.supportsStreaming,
  });

  /// Reads an InputPaidMediaVideo from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory InputPaidMediaVideo.fromJson(Map<String, Object?> json) =>
      InputPaidMediaVideo(
        media: InputFile.id(json['media']! as String),
        thumbnail: json['thumbnail'] == null
            ? null
            : InputFile.id(json['thumbnail']! as String),
        cover: json['cover'] == null
            ? null
            : InputFile.id(json['cover']! as String),
        startTimestamp: json['start_timestamp'] == null
            ? null
            : (json['start_timestamp']! as num).toInt(),
        width: json['width'] == null ? null : (json['width']! as num).toInt(),
        height: json['height'] == null
            ? null
            : (json['height']! as num).toInt(),
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toInt(),
        supportsStreaming: json['supports_streaming'] == null
            ? null
            : json['supports_streaming']! as bool,
      );

  /// File to send. Pass a file_id to send a file that exists on the Telegram
  /// servers (recommended), pass an HTTP URL for Telegram to get a file from
  /// the Internet, or pass “attach://&lt;file_attach_name&gt;” to upload a new
  /// one using multipart/form-data under &lt;file_attach_name&gt; name. More
  /// information on Sending Files »
  final InputFile media;

  /// Optional. Thumbnail of the file sent; can be ignored if thumbnail
  /// generation for the file is supported server-side. The thumbnail should be
  /// in JPEG format and less than 200 kB in size. A thumbnail's width and
  /// height should not exceed 320. Ignored if the file is not uploaded using
  /// multipart/form-data. Thumbnails can't be reused and can only be uploaded
  /// as a new file, so you can pass “attach://&lt;file_attach_name&gt;” if the
  /// thumbnail was uploaded using multipart/form-data under
  /// &lt;file_attach_name&gt;. More information on Sending Files »
  final InputFile? thumbnail;

  /// Optional. Cover for the video in the message. Pass a file_id to send a
  /// file that exists on the Telegram servers (recommended), pass an HTTP URL
  /// for Telegram to get a file from the Internet, or pass
  /// “attach://&lt;file_attach_name&gt;” to upload a new one using
  /// multipart/form-data under &lt;file_attach_name&gt; name. More information
  /// on Sending Files »
  final InputFile? cover;

  /// Optional. Start timestamp for the video in the message
  final int? startTimestamp;

  /// Optional. Video width
  final int? width;

  /// Optional. Video height
  final int? height;

  /// Optional. Video duration in seconds
  final int? duration;

  /// Optional. Pass True if the uploaded video is suitable for streaming
  final bool? supportsStreaming;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'media': media,
    'thumbnail': ?thumbnail,
    'cover': ?cover,
    'start_timestamp': ?startTimestamp,
    'width': ?width,
    'height': ?height,
    'duration': ?duration,
    'supports_streaming': ?supportsStreaming,
  };
}

/// This object describes a profile photo to set. Currently, it can be one of
sealed class InputProfilePhoto {
  const InputProfilePhoto();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputProfilePhoto].
  factory InputProfilePhoto.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'static':
        return InputProfilePhotoStatic.fromJson(json);
      case 'animated':
        return InputProfilePhotoAnimated.fromJson(json);
      default:
        return UnknownInputProfilePhoto(json);
    }
  }

  /// The kind of InputProfilePhoto.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputProfilePhoto of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputProfilePhoto extends InputProfilePhoto {
  /// The member [json].
  const UnknownInputProfilePhoto(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// A static profile photo in the .JPG format.
final class InputProfilePhotoStatic implements InputProfilePhoto {
  /// An InputProfilePhotoStatic of its fields.
  const InputProfilePhotoStatic({required this.photo});

  /// Reads an InputProfilePhotoStatic from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputProfilePhotoStatic.fromJson(Map<String, Object?> json) =>
      InputProfilePhotoStatic(photo: InputFile.id(json['photo']! as String));

  /// The static profile photo. Profile photos can't be reused and can only be
  /// uploaded as a new file, so you can pass
  /// “attach://&lt;file_attach_name&gt;” if the photo was uploaded using
  /// multipart/form-data under &lt;file_attach_name&gt;. More information on
  /// Sending Files »
  final InputFile photo;

  @override
  String get type => 'static';

  @override
  Map<String, Object?> toJson() => {'type': 'static', 'photo': photo};
}

/// An animated profile photo in the MPEG4 format.
final class InputProfilePhotoAnimated implements InputProfilePhoto {
  /// An InputProfilePhotoAnimated of its fields.
  const InputProfilePhotoAnimated({
    required this.animation,
    this.mainFrameTimestamp,
  });

  /// Reads an InputProfilePhotoAnimated from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputProfilePhotoAnimated.fromJson(Map<String, Object?> json) =>
      InputProfilePhotoAnimated(
        animation: InputFile.id(json['animation']! as String),
        mainFrameTimestamp: json['main_frame_timestamp'] == null
            ? null
            : (json['main_frame_timestamp']! as num).toDouble(),
      );

  /// The animated profile photo. Profile photos can't be reused and can only be
  /// uploaded as a new file, so you can pass
  /// “attach://&lt;file_attach_name&gt;” if the photo was uploaded using
  /// multipart/form-data under &lt;file_attach_name&gt;. More information on
  /// Sending Files »
  final InputFile animation;

  /// Optional. Timestamp in seconds of the frame that will be used as the
  /// static profile photo. Defaults to 0.0.
  final double? mainFrameTimestamp;

  @override
  String get type => 'animated';

  @override
  Map<String, Object?> toJson() => {
    'type': 'animated',
    'animation': animation,
    'main_frame_timestamp': ?mainFrameTimestamp,
  };
}

/// This object describes the content of a story to post. Currently, it can be
/// one of
sealed class InputStoryContent {
  const InputStoryContent();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputStoryContent].
  factory InputStoryContent.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'photo':
        return InputStoryContentPhoto.fromJson(json);
      case 'video':
        return InputStoryContentVideo.fromJson(json);
      default:
        return UnknownInputStoryContent(json);
    }
  }

  /// The kind of InputStoryContent.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputStoryContent of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputStoryContent extends InputStoryContent {
  /// The member [json].
  const UnknownInputStoryContent(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Describes a photo to post as a story.
final class InputStoryContentPhoto implements InputStoryContent {
  /// An InputStoryContentPhoto of its fields.
  const InputStoryContentPhoto({required this.photo});

  /// Reads an InputStoryContentPhoto from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputStoryContentPhoto.fromJson(Map<String, Object?> json) =>
      InputStoryContentPhoto(photo: InputFile.id(json['photo']! as String));

  /// The photo to post as a story. The photo must be of the size 1080x1920 and
  /// must not exceed 10 MB. The photo can't be reused and can only be uploaded
  /// as a new file, so you can pass “attach://&lt;file_attach_name&gt;” if the
  /// photo was uploaded using multipart/form-data under
  /// &lt;file_attach_name&gt;. More information on Sending Files »
  final InputFile photo;

  @override
  String get type => 'photo';

  @override
  Map<String, Object?> toJson() => {'type': 'photo', 'photo': photo};
}

/// Describes a video to post as a story.
final class InputStoryContentVideo implements InputStoryContent {
  /// An InputStoryContentVideo of its fields.
  const InputStoryContentVideo({
    required this.video,
    this.duration,
    this.coverFrameTimestamp,
    this.isAnimation,
  });

  /// Reads an InputStoryContentVideo from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory InputStoryContentVideo.fromJson(Map<String, Object?> json) =>
      InputStoryContentVideo(
        video: InputFile.id(json['video']! as String),
        duration: json['duration'] == null
            ? null
            : (json['duration']! as num).toDouble(),
        coverFrameTimestamp: json['cover_frame_timestamp'] == null
            ? null
            : (json['cover_frame_timestamp']! as num).toDouble(),
        isAnimation: json['is_animation'] == null
            ? null
            : json['is_animation']! as bool,
      );

  /// The video to post as a story. The video must be of the size 720x1280,
  /// streamable, encoded with H.265 codec, with key frames added each second in
  /// the MPEG4 format, and must not exceed 30 MB. The video can't be reused and
  /// can only be uploaded as a new file, so you can pass
  /// “attach://&lt;file_attach_name&gt;” if the video was uploaded using
  /// multipart/form-data under &lt;file_attach_name&gt;. More information on
  /// Sending Files »
  final InputFile video;

  /// Optional. Precise duration of the video in seconds; 0-60
  final double? duration;

  /// Optional. Timestamp in seconds of the frame that will be used as the
  /// static cover for the story. Defaults to 0.0.
  final double? coverFrameTimestamp;

  /// Optional. Pass True if the video has no sound
  final bool? isAnimation;

  @override
  String get type => 'video';

  @override
  Map<String, Object?> toJson() => {
    'type': 'video',
    'video': video,
    'duration': ?duration,
    'cover_frame_timestamp': ?coverFrameTimestamp,
    'is_animation': ?isAnimation,
  };
}

/// One of InlineKeyboardMarkup or ReplyKeyboardMarkup or ReplyKeyboardRemove or
/// ForceReply.
sealed class ReplyMarkup {
  const ReplyMarkup();

  /// Reads the member the JSON describes; an unknown one is [UnknownReplyMarkup].
  factory ReplyMarkup.fromJson(Map<String, Object?> json) {
    if (json.containsKey('inline_keyboard')) {
      return InlineKeyboardMarkup.fromJson(json);
    }
    if (json.containsKey('keyboard')) {
      return ReplyKeyboardMarkup.fromJson(json);
    }
    if (json.containsKey('remove_keyboard')) {
      return ReplyKeyboardRemove.fromJson(json);
    }
    if (json.containsKey('force_reply')) {
      return ForceReply.fromJson(json);
    }
    return UnknownReplyMarkup(json);
  }

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A ReplyMarkup of a kind newer than the model, kept as Telegram sent it.
final class UnknownReplyMarkup extends ReplyMarkup {
  /// The member [json].
  const UnknownReplyMarkup(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  Map<String, Object?> toJson() => json;
}

/// One of InputMediaAnimation or InputMediaAudio or InputMediaDocument or
/// InputMediaPhoto or InputMediaVideo or InputMediaVoiceNote.
sealed class InputRichMedia {
  const InputRichMedia();

  /// Reads the member the JSON describes; an unknown one is [UnknownInputRichMedia].
  factory InputRichMedia.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'animation':
        return InputMediaAnimation.fromJson(json);
      case 'audio':
        return InputMediaAudio.fromJson(json);
      case 'document':
        return InputMediaDocument.fromJson(json);
      case 'photo':
        return InputMediaPhoto.fromJson(json);
      case 'video':
        return InputMediaVideo.fromJson(json);
      case 'voice_note':
        return InputMediaVoiceNote.fromJson(json);
      default:
        return UnknownInputRichMedia(json);
    }
  }

  /// The kind of InputRichMedia.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// An InputRichMedia of a kind newer than the model, kept as Telegram sent it.
final class UnknownInputRichMedia extends InputRichMedia {
  /// The member [json].
  const UnknownInputRichMedia(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The contents a [Message] may carry, by their class: a contact, a location, a document, the photo sizes, a service message, ...
final Map<Type, Object? Function(Message message)> messageContents = {
  DirectMessagesTopic: (message) => message.directMessagesTopic,
  SuggestedPostInfo: (message) => message.suggestedPostInfo,
  RichMessage: (message) => message.richMessage,
  Animation: (message) => message.animation,
  Audio: (message) => message.audio,
  Document: (message) => message.document,
  LivePhoto: (message) => message.livePhoto,
  PaidMediaInfo: (message) => message.paidMedia,
  List<PhotoSize>: (message) => message.photo,
  Sticker: (message) => message.sticker,
  Video: (message) => message.video,
  VideoNote: (message) => message.videoNote,
  Voice: (message) => message.voice,
  Widget: (message) => message.widget,
  Checklist: (message) => message.checklist,
  Contact: (message) => message.contact,
  Dice: (message) => message.dice,
  Game: (message) => message.game,
  Poll: (message) => message.poll,
  Venue: (message) => message.venue,
  Location: (message) => message.location,
  List<User>: (message) => message.newChatMembers,
  ChatOwnerLeft: (message) => message.chatOwnerLeft,
  ChatOwnerChanged: (message) => message.chatOwnerChanged,
  MessageAutoDeleteTimerChanged: (message) =>
      message.messageAutoDeleteTimerChanged,
  MaybeInaccessibleMessage: (message) => message.pinnedMessage,
  Invoice: (message) => message.invoice,
  SuccessfulPayment: (message) => message.successfulPayment,
  RefundedPayment: (message) => message.refundedPayment,
  UsersShared: (message) => message.usersShared,
  ChatShared: (message) => message.chatShared,
  UniqueGiftInfo: (message) => message.uniqueGift,
  WriteAccessAllowed: (message) => message.writeAccessAllowed,
  PassportData: (message) => message.passportData,
  ProximityAlertTriggered: (message) => message.proximityAlertTriggered,
  ChatBoostAdded: (message) => message.boostAdded,
  ChatBackground: (message) => message.chatBackgroundSet,
  ChecklistTasksDone: (message) => message.checklistTasksDone,
  ChecklistTasksAdded: (message) => message.checklistTasksAdded,
  CommunityChatAdded: (message) => message.communityChatAdded,
  CommunityChatJoined: (message) => message.communityChatJoined,
  CommunityChatRemoved: (message) => message.communityChatRemoved,
  DirectMessagePriceChanged: (message) => message.directMessagePriceChanged,
  ForumTopicCreated: (message) => message.forumTopicCreated,
  ForumTopicEdited: (message) => message.forumTopicEdited,
  ForumTopicClosed: (message) => message.forumTopicClosed,
  ForumTopicReopened: (message) => message.forumTopicReopened,
  GeneralForumTopicHidden: (message) => message.generalForumTopicHidden,
  GeneralForumTopicUnhidden: (message) => message.generalForumTopicUnhidden,
  GiveawayCreated: (message) => message.giveawayCreated,
  Giveaway: (message) => message.giveaway,
  GiveawayWinners: (message) => message.giveawayWinners,
  GiveawayCompleted: (message) => message.giveawayCompleted,
  ManagedBotCreated: (message) => message.managedBotCreated,
  PaidMessagePriceChanged: (message) => message.paidMessagePriceChanged,
  PaidMessagesWaived: (message) => message.paidMessagesWaived,
  PollOptionAdded: (message) => message.pollOptionAdded,
  PollOptionDeleted: (message) => message.pollOptionDeleted,
  SuggestedPostApproved: (message) => message.suggestedPostApproved,
  SuggestedPostApprovalFailed: (message) => message.suggestedPostApprovalFailed,
  SuggestedPostDeclined: (message) => message.suggestedPostDeclined,
  SuggestedPostPaid: (message) => message.suggestedPostPaid,
  SuggestedPostRefunded: (message) => message.suggestedPostRefunded,
  TonWalletTransfer: (message) => message.tonWalletTransfer,
  VideoChatScheduled: (message) => message.videoChatScheduled,
  VideoChatStarted: (message) => message.videoChatStarted,
  VideoChatEnded: (message) => message.videoChatEnded,
  VideoChatParticipantsInvited: (message) =>
      message.videoChatParticipantsInvited,
  WebAppData: (message) => message.webAppData,
};
