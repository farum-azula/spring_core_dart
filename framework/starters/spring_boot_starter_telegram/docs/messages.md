# The `Message` object

Read on 2 December 2026 from the [Bot API](https://core.telegram.org/bots/api)
(10.5). `message_id`, `date` and `chat` are required; every other field
is optional. A bot routes a message by which of these fields is present.

## Who, where, when

`message_id`, `message_thread_id`, `direct_messages_topic`, `from`
(User), `sender_chat` (Chat), `sender_boost_count`,
`sender_business_bot`, `sender_tag`, `receiver_user`,
`ephemeral_message_id`, `date`, `guest_query_id`,
`business_connection_id`, `chat`, `via_bot`, `guest_bot_caller_user`,
`guest_bot_caller_chat`, `is_topic_message`, `is_automatic_forward`.

## Replies and forwards

`forward_origin` (MessageOrigin), `reply_to_message`, `external_reply`
(ExternalReplyInfo), `quote` (TextQuote), `reply_to_story`,
`reply_to_checklist_task_id`, `reply_to_poll_option_id`.

## State

`edit_date`, `has_protected_content`, `is_from_offline`, `is_paid_post`,
`media_group_id` (the messages of one album share it), `author_signature`,
`paid_star_count`, `suggested_post_info`, `effect_id`,
`link_preview_options`.

## Kinds of content

- **Text:** `text`, `entities`.
- **Media:** `animation`, `audio`, `document`, `live_photo`, `photo`
  (PhotoSize[], the sizes of one photo), `sticker`, `video`, `video_note`,
  `voice`, `story`, `widget`, `rich_message`, `paid_media`.
- **Captions:** `caption`, `caption_entities`,
  `show_caption_above_media`, `has_media_spoiler`.
- **Interactive:** `poll`, `checklist`, `dice`, `game`, `contact`,
  `location`, `venue`, `invoice`.
- **Keyboard:** `reply_markup` (an inline keyboard; `login_url` buttons
  come back as `url` buttons).

## Service messages

- **Members and the chat:** `new_chat_members`, `left_chat_member`,
  `new_chat_title`, `new_chat_photo`, `delete_chat_photo`,
  `group_chat_created`, `supergroup_chat_created`,
  `channel_chat_created`, `migrate_to_chat_id`, `migrate_from_chat_id`,
  `chat_owner_left`, `chat_owner_changed`,
  `message_auto_delete_timer_changed`, `pinned_message`,
  `chat_background_set`, `boost_added`.
- **Answers to the bot's requests:** `users_shared`, `chat_shared`,
  `write_access_allowed`, `web_app_data`, `connected_website`,
  `managed_bot_created`.
- **Payments:** `successful_payment`, `refunded_payment`.
- **Gifts:** `gift`, `unique_gift`, `gift_upgrade_sent`.
- **Forum topics:** `forum_topic_created`, `forum_topic_edited`,
  `forum_topic_closed`, `forum_topic_reopened`,
  `general_forum_topic_hidden`, `general_forum_topic_unhidden`.
- **Video chats:** `video_chat_scheduled`, `video_chat_started`,
  `video_chat_ended`, `video_chat_participants_invited`.
- **Checklists:** `checklist_tasks_done`, `checklist_tasks_added`.
- **Polls:** `poll_option_added`, `poll_option_deleted`.
- **Suggested posts:** `suggested_post_approved`,
  `suggested_post_approval_failed`, `suggested_post_declined`,
  `suggested_post_paid`, `suggested_post_refunded`.
- **Giveaways:** `giveaway_created`, `giveaway`, `giveaway_winners`,
  `giveaway_completed`.
- **Communities:** `community_chat_added`, `community_chat_joined`,
  `community_chat_removed`.
- **Other:** `passport_data`, `proximity_alert_triggered`,
  `paid_message_price_changed`, `paid_messages_waived`,
  `direct_message_price_changed`, `ton_wallet_transfer`.

## Kinds of `Message` updates

The same `Message` type comes in seven updates: `message`,
`edited_message`, `channel_post`, `edited_channel_post`,
`business_message`, `edited_business_message`, `guest_message`. A
handler that wants one of them says which, as the type alone does not.
