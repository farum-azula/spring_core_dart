# Keyboards, buttons and callbacks

Read on 2 December 2026 from the [Bot API](https://core.telegram.org/bots/api)
(Bot API 10.5) and [Bot Features](https://core.telegram.org/bots/features).
Everything here was read on the page itself, but `CallbackGame`'s fields.

A bot has two independent keyboards: the **inline keyboard**, attached
to a message, and the **reply keyboard**, under the user's input field.
Every send method takes one of four `reply_markup`s.

## The markups

**InlineKeyboardMarkup**
- `inline_keyboard`: rows of `InlineKeyboardButton` (required).
- `force_reply`: optional; cannot change when the keyboard is edited.

**ReplyKeyboardMarkup** (not in channels or business messages)
- `keyboard`: rows of `KeyboardButton` (required).
- `is_persistent`, `resize_keyboard`, `one_time_keyboard`, `selective`,
  `force_reply`: optional, false by default.
- `input_field_placeholder`: 1–64 characters.

**ReplyKeyboardRemove:** `remove_keyboard` (true), `selective`.

**ForceReply:** `force_reply` (true), `input_field_placeholder` (1–64),
`selective`. The client opens a reply to the bot's message.

## Inline buttons (`InlineKeyboardButton`)

`text` is required. Exactly one action besides `text`,
`icon_custom_emoji_id` (Premium or Fragment) and `style` (`danger` red,
`success` green, `primary` blue; the app's own when left out).

| Action | What it does | What the bot gets | Constraints |
|---|---|---|---|
| `callback_data` (1–64 bytes) | sends the data | `callback_query` with `data` | must be answered |
| `url` | opens HTTP or `tg://`; `tg://user?id=` mentions a user | nothing | |
| `login_url` (`LoginUrl`) | logs the user in to a site | nothing (the site checks the hash) | not in ephemeral messages; comes back as a plain `url` button in sent messages |
| `web_app` (`WebAppInfo`) | opens a Mini App | via `answerWebAppQuery` | private chats; not business or ephemeral |
| `switch_inline_query` | inline mode in a chat the user picks | `inline_query` later | may be empty; not channels, channel DM chats, business |
| `switch_inline_query_current_chat` | inline mode in this chat | `inline_query` later | same |
| `switch_inline_query_chosen_chat` | inline mode in a chat of the allowed kinds | `inline_query` later | same |
| `copy_text` (`CopyTextButton`, 1–256) | copies text on the client | nothing | |
| `callback_game` (`CallbackGame`) | launches a game | `callback_query` with `game_short_name` | first button of the first row |
| `pay` | pays the invoice | payment updates | first button of the first row; invoice messages; the Star icon replaces "XTR" |
| `disabled` (`DisabledButton`, 10.3) | nothing | nothing | |

- **LoginUrl:** `url` (HTTPS, required), `forward_text`, `bot_username`,
  `request_write_access`.
- **WebAppInfo:** `url` (HTTPS; plain HTTP in the test environment).
- **SwitchInlineQueryChosenChat:** `query`, `allow_user_chats`,
  `allow_bot_chats`, `allow_group_chats`, `allow_channel_chats`.
- **CopyTextButton:** `text` (1–256). **DisabledButton:** no fields.

## Reply keyboard buttons (`KeyboardButton`)

`text` is required, plus at most one request; `icon_custom_emoji_id`
and `style` as above. All requests work in private chats only.

| Action | What the bot gets |
|---|---|
| text only | an ordinary message with the button's text |
| `request_contact` | `message.contact` |
| `request_location` | `message.location` |
| `request_poll` (`KeyboardButtonPollType`: `quiz`, `regular`, or either when left out) | `message.poll` |
| `request_users` (`KeyboardButtonRequestUsers`) | `message.users_shared` |
| `request_chat` (`KeyboardButtonRequestChat`) | `message.chat_shared` |
| `request_managed_bot` (`KeyboardButtonRequestManagedBot`) | the `managed_bot` update and `message.managed_bot_created`; the bot must have management on |
| `web_app` | `message.web_app_data` (up to 4096 bytes, sent by the Mini App's `sendData`) |

- **KeyboardButtonRequestUsers:** `request_id` (signed 32-bit, unique in
  the message), `user_is_bot`, `user_is_premium` (true or false choose,
  left out allows both), `max_quantity` (1–10, default 1),
  `request_name`, `request_username`, `request_photo`.
- **KeyboardButtonRequestChat:** `request_id`, `chat_is_channel`
  (required), `chat_is_forum`, `chat_has_username`, `chat_is_created`,
  `bot_is_member`, `request_title`, `request_username`, `request_photo`,
  `user_administrator_rights` and `bot_administrator_rights` (the user's a
  superset of the bot's).
- **KeyboardButtonRequestManagedBot:** `request_id`, `suggested_name`,
  `suggested_username` (ends in "bot"; Premium users may use "agent",
  "ai", "app", "game" or "gay").

Prepared buttons for Mini Apps: `savePreparedKeyboardButton` (see
[inline-mode.md](inline-mode.md)).

## Callback queries

**CallbackQuery**
- `id`, `from` (User), `chat_instance`: required.
- `message` (`MaybeInaccessibleMessage`): when the button belongs to a
  message the bot sent, unless `callback_query_mode` says otherwise.
- `inline_message_id`: for inline-mode messages, and for the bot's own
  messages depending on `callback_query_mode`.
- `data` or `game_short_name`: exactly one.

**MaybeInaccessibleMessage** is a `Message` or an `InaccessibleMessage`
(`chat`, `message_id`, `date` always 0).

**`callback_query_mode`** (`setMySettings`, 10.5): `default` (`message`
always, `InaccessibleMessage` when it is gone), `auto`
(`inline_message_id` when the message is inaccessible) or `inline`
(`inline_message_id` always). An edit in answer to a press must address
either.

**answerCallbackQuery**
- `callback_query_id` (required).
- `text`: 0–200 characters; empty shows nothing.
- `show_alert`: an alert instead of the notification at the top.
- `url`: the game's URL for a `callback_game` button, else links such as
  `t.me/your_bot?start=XXXX`.
- `cache_time`: default 0.
- Every press must be answered, even with nothing to show, or the client
  keeps a progress indicator. BotFather's status alerts warn bots that
  answer too few.

## Answering a press

1. `answerCallbackQuery`: a notification or an alert.
2. Editing the message the button is attached to.
3. An ephemeral reply only the presser sees (below).
4. A new message.

## Editing

Shared by `editMessageText`, `editMessageCaption`, `editMessageMedia`,
`editMessageReplyMarkup`, `editMessageLiveLocation`,
`stopMessageLiveLocation`:
- `business_connection_id`; `chat_id` and `message_id`, or
  `inline_message_id`.
- Only messages without a markup or with an inline keyboard can be
  edited. Business messages the bot did not send, without an inline
  keyboard, only within 48 hours.

- **editMessageText:** `text` 1–4096 after entity parsing, unless
  `rich_message`; `parse_mode`, `entities`, `link_preview_options`,
  `reply_markup`.
- **editMessageCaption:** `caption` 0–1024, `parse_mode`,
  `caption_entities`, `show_caption_above_media`, `reply_markup`.
- **editMessageMedia:** `media` (`InputMedia`), `reply_markup`; in an
  album the type stays compatible; no new upload for inline messages.
- **editMessageReplyMarkup:** `reply_markup`.
- **editMessageLiveLocation:** `latitude`, `longitude`, `live_period`
  (0x7FFFFFFF unlimited; at most a day more, within 90 days),
  `horizontal_accuracy` 0–1500, `heading` 1–360,
  `proximity_alert_radius` 1–100000.
- **stopPoll:** `chat_id`, `message_id`; returns the stopped `Poll`.

**Deleting**
- `deleteMessage`: sent less than 48 hours ago; service messages about
  creating a supergroup, channel or topic cannot be deleted; a dice
  message in a private chat only after 24 hours; bots delete their own
  messages in private chats and groups and incoming ones in private
  chats; group admins delete any.
- `deleteMessages`: 1–100 ids.

## Ephemeral messages (10.2+)

**EphemeralMessageParameters** (on the send methods: `sendMessage`,
`sendAnimation`, `sendAudio`, `sendContact`, `sendDocument`,
`sendLivePhoto`, `sendLocation`, `sendPhoto`, `sendSticker`, `sendVenue`,
`sendVideo`, `sendVideoNote`, `sendVoice`, `sendRichMessage`):
- `receiver_user_id`: required unless the message answers a callback.
- `callback_query_id`: an ephemeral reply to a press, shown to the
  presser only; `answerCallbackQuery` is still required.
- `replace_callback_query_message`: shown in place of the original.
- Within 15 seconds of the action (`callback_query_id` or
  `reply_parameters.ephemeral_message_id`); chat admins may send to any
  member at any time. Delivery is not guaranteed.

Methods: `editEphemeralMessageText`, `editEphemeralMessageMedia`,
`editEphemeralMessageCaption`, `editEphemeralMessageReplyMarkup`,
`deleteEphemeralMessage`, each with `chat_id`, `receiver_user_id` and
`ephemeral_message_id`. `BotCommand.is_ephemeral` marks commands that
answer ephemerally.
