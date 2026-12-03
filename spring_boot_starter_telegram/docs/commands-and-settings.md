# Commands, deep links, the menu button and the bot's settings

Read on 2 December 2026 from the [Bot API](https://core.telegram.org/bots/api)
(10.5) and [Bot Features](https://core.telegram.org/bots/features).

## Commands

- A command is `/` and 1–32 characters: lowercase Latin letters, digits
  and `_`. Clients highlight commands and list them when the user types
  `/`.
- In groups a command may come as `/command@bot_username`; a bot in
  privacy mode sees general commands such as `/start` only when it was
  the last bot to post there.
- Global commands every bot should know: `/start`, `/help`, `/settings`
  (where it applies). The Start button shows the first time a user opens
  the chat.
- **The update does not say from which scope's list a command was
  chosen**: the bot checks who may run a command itself.

**BotCommand:** `command` (1–32), `description` (1–256), `is_ephemeral`
(the command answers with an ephemeral message only the sender and the
bot see).

**BotCommandScope** (7 types, `type` required):
`default`; `all_private_chats`; `all_group_chats`;
`all_chat_administrators`; `chat` (`chat_id`); `chat_administrators`
(`chat_id`); `chat_member` (`chat_id`, `user_id`). `chat_id` cannot be a
channel or a channel's direct-messages chat.

**Which list a user sees** (the first list set wins; "+ lang" tries the
list of the user's language first):
- Private chat: chat + lang, chat, all_private_chats + lang,
  all_private_chats, default + lang, default.
- Group or supergroup: chat_member + lang, chat_member,
  chat_administrators + lang (admins), chat_administrators (admins),
  chat + lang, chat, all_chat_administrators + lang (admins),
  all_chat_administrators (admins), all_group_chats + lang,
  all_group_chats, default + lang, default.

**Methods:** `setMyCommands` (`commands` up to 100, `scope` default
`default`, `language_code` ISO 639-1 or empty), `deleteMyCommands`
(`scope`, `language_code`), `getMyCommands` (same; an empty list when
none is set). BotFather's `/setcommands` does the same by hand.

## Deep links

- `https://t.me/<bot>?start=<param>`: the user presses Start and the bot
  gets `/start <param>`.
- `?startgroup=<param>`: the user picks a group; the bot gets
  `/start@<bot> <param>` there.
- A business chat's "Manage Bot" sends `/start bizChat<user_chat_id>`.
- The parameter: up to 64 characters of `A-Za-z0-9_-`; base64url for
  binary data.
- Mini App links (`startapp`, `startattach`) are in
  [mini-apps.md](mini-apps.md). `startchannel` and admin rights in links
  were not found on the pages read.

## The menu button

Private chats only. By default it opens the command list; it can be set
for one chat or as the default, and it can open a Mini App.
- `MenuButtonCommands` (`type: commands`), `MenuButtonWebApp`
  (`type: web_app`, `text`, `web_app`; a `t.me` link to a Mini App may
  replace the URL), `MenuButtonDefault` (`type: default`).
- `setChatMenuButton(chat_id?, menu_button?)` (no chat changes the
  default; no button is `MenuButtonDefault`), `getChatMenuButton(chat_id?)`.

## `setMySettings` (10.5)

What BotFather set by hand, now by the API; settings left out do not
change:
- `supports_inline_queries`, `inline_query_placeholder`,
  `needs_inline_query_location`.
- `inline_feedback_share_denominator`: 1, 10, 100 or 1000; 0 stops the
  `chosen_inline_result` updates.
- `can_join_groups`.
- `can_read_all_group_messages`: true turns privacy mode off.
- `can_connect_to_business`, `can_manage_bots`, `supports_guest_queries`,
  `supports_join_request_queries`.
- `has_topics_enabled`, `allows_users_to_create_topics`,
  `has_topic_sidebar` (topics in private chats).
- `can_communicate_with_bots`.
- `callback_query_mode`: `default`, `auto` or `inline` (see
  [keyboards-and-callbacks.md](keyboards-and-callbacks.md)).

Other settings by the API: `setMyName`, `setMyDescription`,
`setMyShortDescription` (each per language), `setMyProfilePhoto`,
`setMyDefaultAdministratorRights`. BotFather: username 5–32 characters
ending in "bot", description up to 512 characters, about text up to 120.

## Privacy mode

On by default, except for bots added to a group as admins (they get
every message). In privacy mode a bot in a group gets: commands meant
for it (`/command@this_bot`), general commands when it was the last bot
to post, messages sent through it in inline mode, and replies to its
own messages. Always: every service message, every message of a private
chat, every message of its channels. BotFather's `/setprivacy` (or
`setMySettings`) changes it; the bot must be added to the group again.

## Topics

`message_thread_id` marks the topic of a supergroup or of a private chat
(topics in private chats are turned on in BotFather or by
`setMySettings`). `https://t.me/<bot>/<message_thread_id>` opens a topic
(10.4).

## Business, bot-to-bot and guest bots

- **Business bots** (Secretary Mode in BotFather): the updates
  `business_connection`, `business_message`, `edited_business_message`,
  `deleted_business_messages`; rights such as `can_reply` and
  `can_read_messages`; send methods take `business_connection_id`.
- **Bot-to-bot** (Bot-to-Bot Communication Mode): a bot may mention
  `/command@OtherBot`, reply to another bot, or write to one in private
  when both have the mode; such bots with admin rights or privacy off get
  other bots' messages in groups. Telegram warns to guard against loops.
- **Guest bots** (10.0): a bot mentioned in, or replied to in, any chat
  gets a `guest_message` and may send one reply (`answerGuestQuery`),
  with no history and no later messages; at most three per message.
- **Managed bots** (9.6): bots that create and manage other bots
  (`getManagedBotToken`, `replaceManagedBotToken`, access settings).
- **Communities** (10.2): linked groups, channels and bots.
