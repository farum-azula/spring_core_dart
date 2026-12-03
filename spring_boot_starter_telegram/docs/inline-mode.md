# Inline mode, Mini App queries, prepared messages and buttons

Read on 2 December 2026 from the [Bot API](https://core.telegram.org/bots/api)
(10.5) and [Bot Features](https://core.telegram.org/bots/features).

## Inline mode

The user types `@bot words` in any chat; the bot answers with results
the user picks from. It is turned on in BotFather (`/setinline`, location
with `/setinlinegeo`, chosen results with `/setinlinefeedback`) or by
`setMySettings`.

**InlineQuery:** `id`, `from`, `query` (up to 256 characters), `offset`
(the bot's own paging), `chat_type` (`sender`, `private`, `group`,
`supergroup`, `channel`), `location` (when the bot asked for it).

**answerInlineQuery**
- `inline_query_id`, `results` (at most 50).
- `cache_time` (default 300), `is_personal`, `next_offset` (at most 64
  bytes).
- `button` (`InlineQueryResultsButton`): `text` and exactly one of
  `web_app` (opens a Mini App) or `start_parameter` (1–64 characters of
  `A-Za-z0-9_-`, opens the bot with `/start <param>`).

**InlineQueryResult types (20)**
- Cached (a `file_id`): `CachedAudio`, `CachedDocument`, `CachedGif`,
  `CachedMpeg4Gif`, `CachedPhoto`, `CachedSticker`, `CachedVideo`,
  `CachedVoice`.
- By URL or data: `Article`, `Audio`, `Contact`, `Document`, `Game`,
  `Gif`, `Location`, `Mpeg4Gif`, `Photo`, `Venue`, `Video`, `Voice`.
- Each has `type` and `id` (1–64 bytes). The main required fields:
  Article `title`, `input_message_content`; Photo `photo_url` (JPEG, at
  most 5 MB), `thumbnail_url`; Gif `gif_url`, `thumbnail_url`; Video
  `video_url`, `mime_type` (`text/html` or `video/mp4`), `thumbnail_url`,
  `title`; Document `title`, `document_url`, `mime_type` (PDF or ZIP);
  Location `latitude`, `longitude`, `title`; Venue the same plus
  `address`; Contact `phone_number`, `first_name`; Game
  `game_short_name`.

**InputMessageContent types (8):** `InputTextMessageContent`,
`InputRichMessageContent`, `InputLocationMessageContent`,
`InputVenueMessageContent`, `InputContactMessageContent`,
`InputInvoiceMessageContent`, `InputWidgetMessageContent`,
`InputSharedWidgetMessageContent` (widgets cannot be sent inline in
production yet).

**ChosenInlineResult:** `result_id`, `from`, `query`, `location`,
`inline_message_id` (only when the result has an inline keyboard). Needs
inline feedback on.

## Mini App queries

- **answerWebAppQuery:** `web_app_query_id`, `result`
  (`InlineQueryResult`); sends a message on the user's behalf from a Mini
  App opened by an inline button or the menu button, and closes it.
  Returns **SentWebAppMessage** (`inline_message_id`, when the message
  has an inline keyboard).

## Prepared messages and buttons (for Mini Apps)

- **savePreparedInlineMessage:** `user_id`, `result`,
  `allow_user_chats`, `allow_bot_chats`, `allow_group_chats`,
  `allow_channel_chats`. Returns **PreparedInlineMessage** (`id`,
  `expiration_date`), which the Mini App shares with `shareMessage`.
- **savePreparedKeyboardButton:** `user_id`, `button` (a `KeyboardButton`
  with `request_users`, `request_chat` or `request_managed_bot`). Returns
  **PreparedKeyboardButton** (`id`), which the Mini App opens with
  `requestChat`.
