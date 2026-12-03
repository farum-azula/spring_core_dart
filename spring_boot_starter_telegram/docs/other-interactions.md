# Other interactive elements

Read on 2 December 2026 from the [Bot API](https://core.telegram.org/bots/api)
(10.5) and [Bot Features](https://core.telegram.org/bots/features). How
the bot receives each, and how it answers.

## Polls and quizzes

- Sent with `sendPoll`: `question` 1–300, 1–12 options (text 1–100),
  `type` `regular` or `quiz`, `is_anonymous`, `allows_multiple_answers`,
  `allows_revoting`, `members_only`, `correct_option_ids` (quiz),
  `explanation` 0–200.
- The bot gets `poll` for polls it sent or stopped by hand, `poll_answer`
  for votes in its non-anonymous polls (`poll_id`, `user` or
  `voter_chat`, `option_ids`, `option_persistent_ids`; empty when a vote
  is taken back). `stopPoll` ends one.
- A user can make a poll for the bot with a `request_poll` keyboard
  button (see [keyboards-and-callbacks.md](keyboards-and-callbacks.md)).

## Checklists

`sendChecklist` and `editMessageChecklist` (business): `InputChecklist`
`title` 1–255 after entities, `tasks` 1–30 (`text` 1–100, `id` positive
and unique). Service messages `checklist_tasks_done` and
`checklist_tasks_added`; replies may point at a task
(`reply_to_checklist_task_id`).

## Dice

`sendDice`: 1–6 for the die, darts and bowling; 1–5 for basketball and
football; 1–64 for the slot machine. A die in a private chat can be
deleted only after 24 hours.

## Reactions

`setMessageReaction`, `deleteMessageReaction`,
`deleteAllMessageReactions`. The updates `message_reaction` and
`message_reaction_count` need admin rights and an explicit
`allowed_updates` entry; reactions set by bots send none.

## Games (HTML5)

Made in BotFather (`/newgame`, `/listgames`, `/editgame`,
`/deletegame`). `sendGame`; the `callback_game` button sends a
`callback_query` with `game_short_name`, answered by
`answerCallbackQuery(url: <the game>)`; `setGameScore`,
`getGameHighScores`. The Games section of the API was summarized only,
not verified.

## Gifts

The message fields `gift`, `unique_gift`, `gift_upgrade_sent`;
`getAvailableGifts`, `sendGift`, `giftPremiumSubscription`,
`getUniqueGift` and the business account's gift methods (see
[bot-api.md](bot-api.md)).

## Suggested posts

The message field `suggested_post_info` and the service messages
`suggested_post_approved`, `_approval_failed`, `_declined`, `_paid`,
`_refunded`; `approveSuggestedPost`, `declineSuggestedPost`.

## Widgets (10.4)

HTML widgets in messages: `sendWidget`, `sendSharedWidget`,
`editMessageWidgetData`, `editSharedWidgetData`.
- **WidgetQuery** (the `widget_query` update): `id`, `from`,
  `chat_instance`, `type`, `data` (1–64 bytes); `chat`, `message_id`,
  `inline_message_id`, `chat_type`, `widget_id`.
- **SharedWidgetQuery** (`shared_widget_query`): `id`, `from`, `type`,
  `data`, `widget_id`.
- At most 5 queries per 5 seconds per user, across all widgets.
- **answerWidgetQuery:** `widget_query_id` (within 15 seconds), `data`
  (0–1024 bytes); it does not change the widget.

## Streaming drafts

`sendMessageDraft` (open to every bot since 9.5) and
`sendRichMessageDraft` show a reply as it is written, in private chats;
the user's Stop sends `stopped_message_generation`
(`MessageGenerationStopped`: `chat`, `message_thread_id`, `draft_id`).

## Stories, live photos, stickers

- Stories: `postStory`, `repostStory`, `editStory`, `deleteStory`.
- Live photos (10.0): `sendLivePhoto`, the `live_photo` message field.
- Stickers and custom emoji: the sticker set methods (see
  [bot-api.md](bot-api.md)).
