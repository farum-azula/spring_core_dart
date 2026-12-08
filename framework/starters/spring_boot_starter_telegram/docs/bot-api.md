# The Bot API

Read on 2 December 2026 from [core.telegram.org/bots/api](https://core.telegram.org/bots/api)
and its [changelog](https://core.telegram.org/bots/api-changelog). The
current version is **10.5, 22 November 2026**. The whole page was read
except its tail (the Games and Telegram Passport sections), which is
summarized only.

## Versions of 2026

| Version | Date | What came |
|---|---|---|
| 10.5 | 22 Nov | `setMySettings`; `BotFullInfo` (what `getMe` returns now); callback queries may carry `inline_message_id` (`callback_query_mode`); invite links `t.me/botinvite/<bot>`; expandable block quotations take `blocks` |
| 10.4 | 9 Nov | HTML widgets (`sendWidget`, `sendSharedWidget`, `answerWidgetQuery`, `editMessageWidgetData`, `editSharedWidgetData`, `WidgetQuery`, `SharedWidgetQuery`); ephemeral replies to callback queries; TON wallet types; chat share themes; `getUniqueGift`; `deleteBusinessAccountGift`; entities `ton_address` and `bank_card_number` |
| 10.3 | 24 Aug | rich-message buttons, tables and quotes; `EphemeralMessageParameters`; `DisabledButton`; `force_reply` on keyboards; `can_stop`/`keep_on_stop` on drafts; the `stopped_message_generation` update; community join service message |
| 10.2 | 14 Jul | rich-message input blocks; ephemeral messages (`BotCommand.is_ephemeral`, `editEphemeralMessage*`, `deleteEphemeralMessage`); communities; the `subscription` update; Mini App methods only from the Mini App's own origin (enforced from 20 Jul) |
| 10.1 | 11 Jun | rich messages (`sendRichMessage`, `sendRichMessageDraft`, `RichText*`, `RichBlock*`); join-request queries (`answerChatJoinRequestQuery`, `sendChatJoinRequestWebApp`); poll links |
| 10.0 | 8 May | guest mode (`answerGuestQuery`, the `guest_message` update); live photos; poll media, explanations, country codes; business bots without Premium; managed bot access settings; `getUserPersonalChatMessages`; `deleteMessageReaction`, `deleteAllMessageReactions` |
| 9.6 | 3 Apr | managed bots (`getManagedBotToken`, `replaceManagedBotToken`); quizzes with several answers (`correct_option_ids`); revoting, shuffling, added options |
| 9.5 | 1 Mar | the `date_time` entity; `sendMessageDraft` for every bot; member tags (`setChatMemberTag`) |
| 9.4 | 9 Feb | custom emoji in bot messages; topics in private chats; button `style` and `icon_custom_emoji_id`; `setMyProfilePhoto`, `removeMyProfilePhoto`; `getUserProfileAudios` |

## Getting updates

Polling (`getUpdates`) and a webhook exclude each other. Telegram keeps
an update for at most 24 hours. Each `Update` has `update_id` and
exactly one of 29 payloads:

| Field | Type | Delivery |
|---|---|---|
| `message`, `edited_message` | Message | |
| `channel_post`, `edited_channel_post` | Message | channels the bot belongs to |
| `business_message`, `edited_business_message` | Message | business connections |
| `guest_message` | Message | guest mode |
| `business_connection` | BusinessConnection | |
| `deleted_business_messages` | BusinessMessagesDeleted | |
| `message_reaction` | MessageReactionUpdated | bot must be admin and list it in `allowed_updates`; reactions set by bots send none |
| `message_reaction_count` | MessageReactionCountUpdated | same |
| `inline_query` | InlineQuery | inline mode on |
| `chosen_inline_result` | ChosenInlineResult | inline feedback on |
| `callback_query` | CallbackQuery | |
| `widget_query`, `shared_widget_query` | WidgetQuery, SharedWidgetQuery | |
| `shipping_query` | ShippingQuery | flexible invoices only |
| `pre_checkout_query` | PreCheckoutQuery | |
| `purchased_paid_media` | PaidMediaPurchased | |
| `poll` | Poll | polls the bot sent, or stopped by hand |
| `poll_answer` | PollAnswer | non-anonymous polls the bot sent |
| `my_chat_member` | ChatMemberUpdated | in private chats only on block and unblock |
| `chat_member` | ChatMemberUpdated | bot must be admin and list it in `allowed_updates` |
| `chat_join_request` | ChatJoinRequest | bot needs `can_invite_users` |
| `chat_boost`, `removed_chat_boost` | ChatBoostUpdated, ChatBoostRemoved | bot must be admin |
| `managed_bot` | ManagedBotUpdated | |
| `subscription` | BotSubscriptionUpdated | |
| `stopped_message_generation` | MessageGenerationStopped | the user stopped a streaming draft |

`update_id` grows by one, but after a week without updates the next one
is random.

**`getUpdates`**
- `offset`: the first update to return, one more than the highest
  processed; a call with a higher offset confirms the earlier ones; a
  negative one counts back from the end.
- `limit`: 1–100, default 100.
- `timeout`: seconds of long polling, default 0 (short polling, for tests).
- `allowed_updates`: the types to receive. An empty list is every type
  but `chat_member`, `message_reaction` and `message_reaction_count`;
  left out, the previous setting stays.
- Fails while a webhook is set.

**`setWebhook`**
- `url` (required): HTTPS; empty removes the webhook. Ports 443, 80, 88,
  8443.
- `certificate`: the public key of a self-signed certificate, uploaded
  as a file.
- `ip_address`: a fixed IP instead of DNS.
- `max_connections`: 1–100, default 40.
- `allowed_updates`, `drop_pending_updates`.
- `secret_token`: 1–256 characters of `A-Za-z0-9_-`, sent back in the
  `X-Telegram-Bot-Api-Secret-Token` header of every request.
- A non-2XX answer is retried a limited number of times; `Retry-After` is
  honoured; a 410 for more than 23 hours may remove the webhook.
- Requests come from 149.154.160.0/20 and 91.108.4.0/22.
- `deleteWebhook(drop_pending_updates)`, `getWebhookInfo` (`url`,
  `has_custom_certificate`, `pending_update_count`, `ip_address`,
  `last_error_date`, `last_error_message`,
  `last_synchronization_error_date`, `max_connections`,
  `allowed_updates`).

**A method in the webhook's answer.** The answer to a webhook request
may be a method call: the name in `method`, the parameters as JSON, a
form or multipart. Its result and success are not known.

## Methods (about 197)

**General**
- Account: `getMe` (returns `BotFullInfo`), `logOut` (before a local
  server), `close` (before moving between local servers).
- Sending: `sendMessage`, `forwardMessage`, `forwardMessages` (1–100),
  `copyMessage`, `copyMessages` (1–100), `sendPhoto`, `sendLivePhoto`,
  `sendAudio`, `sendDocument`, `sendVideo`, `sendAnimation`, `sendVoice`,
  `sendVideoNote`, `sendPaidMedia` (1–25000 Stars), `sendMediaGroup`
  (2–10), `sendLocation`, `sendVenue`, `sendContact`, `sendPoll`,
  `sendChecklist` (business), `sendDice`, `sendMessageDraft` (30-second
  draft), `sendChatAction`, `sendWidget`, `sendSharedWidget`,
  `sendRichMessage`, `sendRichMessageDraft`, `sendSticker`, `sendGame`,
  `sendInvoice`, `createInvoiceLink`.
- Reactions and users: `setMessageReaction`, `getUserProfilePhotos`,
  `getUserProfileAudios`, `setUserEmojiStatus`, `getFile` (link to files
  up to 20 MB, valid at least an hour).
- Moderation: `banChatMember`, `unbanChatMember`, `restrictChatMember`,
  `promoteChatMember`, `setChatAdministratorCustomTitle`,
  `setChatMemberTag`, `banChatSenderChat`, `unbanChatSenderChat`,
  `setChatPermissions`.
- Invite links and join requests: `exportChatInviteLink`,
  `createChatInviteLink`, `editChatInviteLink`,
  `createChatSubscriptionInviteLink`, `editChatSubscriptionInviteLink`,
  `revokeChatInviteLink`, `approveChatJoinRequest`,
  `declineChatJoinRequest`, `answerChatJoinRequestQuery`,
  `sendChatJoinRequestWebApp`.
- Chats: `setChatPhoto`, `deleteChatPhoto`, `setChatTitle`,
  `setChatDescription`, `pinChatMessage`, `unpinChatMessage`,
  `unpinAllChatMessages`, `leaveChat`, `getChat`,
  `getChatAdministrators`, `getChatMemberCount`, `getChatMember`,
  `getChatShareThemeBackdrops`, `getUserPersonalChatMessages`,
  `setChatStickerSet`, `deleteChatStickerSet`.
- Forum topics: `getForumTopicIconStickers`, `createForumTopic`,
  `editForumTopic`, `closeForumTopic`, `reopenForumTopic`,
  `deleteForumTopic`, `unpinAllForumTopicMessages`,
  `editGeneralForumTopic`, `closeGeneralForumTopic`,
  `reopenGeneralForumTopic`, `hideGeneralForumTopic`,
  `unhideGeneralForumTopic`, `unpinAllGeneralForumTopicMessages`.
- Answers: `answerCallbackQuery`, `answerWidgetQuery` (within 15 s),
  `answerGuestQuery`.
- Boosts, business, managed bots: `getUserChatBoosts`,
  `getBusinessConnection`, `getManagedBotToken`,
  `replaceManagedBotToken`, `getManagedBotAccessSettings`,
  `setManagedBotAccessSettings`.
- The bot's settings: `setMySettings`, `setMyCommands`,
  `deleteMyCommands`, `getMyCommands`, `setMyName`, `getMyName`,
  `setMyDescription`, `getMyDescription`, `setMyShortDescription`,
  `getMyShortDescription`, `setMyProfilePhoto`, `removeMyProfilePhoto`,
  `setChatMenuButton`, `getChatMenuButton`,
  `setMyDefaultAdministratorRights`, `getMyDefaultAdministratorRights`.
- Gifts and verification: `getAvailableGifts`, `sendGift`,
  `giftPremiumSubscription`, `verifyUser`, `verifyChat`,
  `removeUserVerification`, `removeChatVerification`.
- Business accounts: `readBusinessMessage`, `deleteBusinessMessages`,
  `setBusinessAccountName`, `setBusinessAccountUsername`,
  `setBusinessAccountBio`, `setBusinessAccountProfilePhoto`,
  `removeBusinessAccountProfilePhoto`, `setBusinessAccountGiftSettings`,
  `getBusinessAccountStarBalance`, `transferBusinessAccountStars`,
  `getBusinessAccountGifts`, `getUserGifts`, `getChatGifts`,
  `getUniqueGift`, `convertGiftToStars`, `upgradeGift`, `transferGift`,
  `deleteBusinessAccountGift`.
- Stories: `postStory`, `repostStory`, `editStory`, `deleteStory`.
- Mini Apps: `answerWebAppQuery`, `savePreparedInlineMessage`,
  `savePreparedKeyboardButton`.

**Getting updates:** `getUpdates`, `setWebhook`, `deleteWebhook`,
`getWebhookInfo`.

**Updating messages:** `editMessageText`, `editMessageCaption`,
`editMessageMedia`, `editMessageLiveLocation`, `stopMessageLiveLocation`,
`editMessageChecklist`, `editMessageWidgetData`, `editSharedWidgetData`,
`editMessageReplyMarkup`, `stopPoll`, `editEphemeralMessageText`,
`editEphemeralMessageMedia`, `editEphemeralMessageCaption`,
`editEphemeralMessageReplyMarkup`, `approveSuggestedPost`,
`declineSuggestedPost`, `deleteMessage`, `deleteMessages` (1–100),
`deleteEphemeralMessage`, `deleteMessageReaction`,
`deleteAllMessageReactions`. Details in
[keyboards-and-callbacks.md](keyboards-and-callbacks.md).

**Stickers:** `getStickerSet`, `getCustomEmojiStickers`,
`uploadStickerFile`, `createNewStickerSet`, `addStickerToSet`,
`setStickerPositionInSet`, `deleteStickerFromSet`, `replaceStickerInSet`,
`setStickerEmojiList`, `setStickerKeywords`, `setStickerMaskPosition`,
`setStickerSetTitle`, `setStickerSetThumbnail`,
`setCustomEmojiStickerSetThumbnail`, `deleteStickerSet`.

**Inline mode:** `answerInlineQuery` (see [inline-mode.md](inline-mode.md)).

**Payments:** `sendInvoice`, `createInvoiceLink`, `answerShippingQuery`,
`answerPreCheckoutQuery`, `getMyStarBalance`, `getStarTransactions`,
`refundStarPayment`, `editUserStarSubscription` (see
[payments.md](payments.md)).

**Telegram Passport:** `setPassportDataErrors` only (summarized, not
verified).

**Games:** `sendGame`, `setGameScore`, `getGameHighScores` (summarized,
not verified).

## Making requests

- URL: `https://api.telegram.org/bot<token>/METHOD_NAME`, HTTPS and
  UTF-8; method names ignore case. The test environment adds `/test`:
  `…/bot<token>/test/METHOD_NAME` (see [testing.md](testing.md)).
- GET or POST; parameters as a query string,
  `application/x-www-form-urlencoded`, `application/json` (not for
  uploads) or `multipart/form-data` (uploads).
- Answer: JSON with `ok`. Success: `result`. Failure: `description` (for
  people), `error_code` (its values may change) and sometimes
  `parameters`: `migrate_to_chat_id` (a group became a supergroup) or
  `retry_after` (seconds to wait after flood control).

**Files, three ways**
1. `file_id`: a file already on Telegram, any size; its type cannot
   change (a video is not resent as a photo); thumbnails cannot be
   resent; a `file_id` works only for the bot that received it.
2. An HTTP URL that Telegram fetches: photos up to 5 MB, the rest up to
   20 MB; documents by URL only as PDF or ZIP; a voice note by URL only as
   `audio/ogg` up to 1 MB.
3. A multipart upload: photos up to 10 MB, other files up to 50 MB.
   `attach://<name>` names a part of the upload (thumbnails, covers,
   `InputMedia`, stickers, profile photos).

**Limits stated**
- Photo: at most 10 MB, width plus height at most 10000, ratio at most
  20:1. Thumbnail: JPEG under 200 kB, at most 320×320.
- Live photo video: at most 10 s and 10 MB, not by URL. Video note: up
  to a minute.
- Text 1–4096 characters, caption 0–1024. Poll: question 1–300, 1–12
  options, explanation 0–200.
- Broadcasting: 30 messages a second free; paid broadcast
  (`allow_paid_broadcast`) up to 1000 a second at 0.1 Star a message,
  with a balance of 10,000 Stars.
- Ephemeral replies within 15 s of what triggers them.
- Story: photo 1080×1920 up to 10 MB, video 720×1280 up to 30 MB.

## Formatting

**`parse_mode`:** `MarkdownV2`, `HTML` or the legacy `Markdown`; or
explicit `entities`. Offsets and lengths are in UTF-16 code units (as
Dart's strings).

**Entity types (22):** `mention`, `hashtag`, `cashtag`, `bot_command`,
`url`, `email`, `phone_number`, `bank_card_number`, `ton_address`,
`bold`, `italic`, `underline`, `strikethrough`, `spoiler`, `blockquote`,
`expandable_blockquote`, `code`, `pre`, `text_link`, `text_mention`,
`custom_emoji`, `date_time`. Fields: `type`, `offset`, `length`, `url`,
`user`, `language`, `custom_emoji_id`, `unix_time`, `date_time_format`.

**Nesting:** bold, italic, underline, strikethrough and spoiler may nest
in any entity but `pre` and `code`; block quotations do not nest; the
others do not contain each other.

**MarkdownV2:** `*bold*`, `_italic_`, `__underline__`, `~strike~`,
`||spoiler||`, `[text](url)`, `` `code` ``, fenced pre with a language,
`>` quotations, `**>` … `||` expandable quotations,
`![](tg://emoji?id=…)`, `![text](tg://time?unix=…&format=…)`. Outside
entities `_ * [ ] ( ) ~ ` > # + - = | { } . !` are escaped with `\`; a
backslash escapes any ASCII character 1–126.

**HTML:** `<b>`/`<strong>`, `<i>`/`<em>`, `<u>`/`<ins>`,
`<s>`/`<strike>`/`<del>`, `<span class="tg-spoiler">`/`<tg-spoiler>`,
`<a href>`, `<tg-emoji emoji-id>`, `<tg-time unix format>`, `<code>`,
`<pre>`, `<pre><code class="language-…">`, `<blockquote>`,
`<blockquote expandable>`. `<`, `>` and `&` are escaped; `&lt;`, `&gt;`,
`&amp;`, `&quot;` are known.

**Legacy Markdown:** bold, italic, links, mentions, code and pre; no
nesting.

**Date and time:** the format matches `r|w?[dD]?[tT]?`: `r` relative
(alone), `w` weekday, `d`/`D` short or long date, `t`/`T` short or long
time; empty shows the text as it is.

`tg://user?id=` mentions work only in links and inline buttons; custom
emoji need a Fragment username or a Premium owner.

**Rich messages (10.1+), not a parse mode:** input as `markdown`, `html`
or `blocks`, exactly one. Headings, lists, task lists, tables,
footnotes, formulas, `==marks==`, `<details>`, collages, slideshows,
button rows; HTML adds `<tg-map>`, `<tg-button>`, `<tg-button-row>`.
Media as `tg://photo?id=`, `tg://video?id=`, `tg://document?id=`,
`tg://audio?id=`. Limits: 32768 characters, 500 blocks, 16 levels, 50
media, 20 table columns; `skip_entity_detection`.

## The local Bot API server

[tdlib/telegram-bot-api](https://github.com/tdlib/telegram-bot-api), open
source. A local server: downloads of any size, uploads up to 2000 MB,
local paths and `file://`, a webhook on HTTP, any local IP and port, up
to 100000 webhook connections, `file_path` an absolute local path. Call
`logOut` on the cloud server first (no way back for 10 minutes); to move
between local servers, delete the webhook and call `close` (429 in the
first 10 minutes).
