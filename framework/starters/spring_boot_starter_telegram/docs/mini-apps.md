# Mini Apps

Read on 2 December 2026 from [core.telegram.org/bots/webapps](https://core.telegram.org/bots/webapps)
(whole page) and the Bot API. A Mini App is a web app opened inside
Telegram's client (a web view on the user's device); Telegram's servers
do not run it. The Mini Apps changelog ends at Bot API 10.1 (June 2026);
10.2 restricted Mini App methods to the app's own origin.

## Launching

| Way | Set up by | The app gets | Back to the bot |
|---|---|---|---|
| Main Mini App (profile's "Launch app") | BotFather | `t.me/<bot>?startapp[=param][&mode=compact]`: `start_param`, `chat_type`, `chat_instance` | not stated |
| Keyboard button (`KeyboardButton.web_app`), private chats | reply keyboard | empty init data | `sendData(data)`: `message.web_app_data`, up to 4096 bytes, closes the app; the only way `sendData` works |
| Inline button (`InlineKeyboardButton.web_app`), private chats, not business or ephemeral | inline keyboard | user, `query_id` | `answerWebAppQuery`: a message on the user's behalf, closes the app |
| Menu button | BotFather `/setmenubutton` or `setChatMenuButton` | same as inline button | same |
| Inline mode | `answerInlineQuery(button: web_app)` | no chat access | `switchInlineQuery(query, chooseChatTypes)` |
| Direct link `t.me/<bot>/<appname>[?startapp=…][&mode=compact]` | BotFather | `start_param`, `chat_type`, `chat_instance`; no chat access | `switchInlineQuery` |
| Attachment menu | BotFather `/setattach`: in production only for major ad platform advertisers, for every bot in the test environment | `query_id`, `user`, `receiver` (private chats), `chat` (groups, channels), `start_param` | `answerWebAppQuery` into that chat; `readTextFromClipboard` works only here |
| Chat join request (guard bot) | the `chat_join_request` update | `chat_join_request_query_id` | `sendChatJoinRequestWebApp`, then `answerChatJoinRequestQuery(approve / decline / queue)` |

Attachment menu links: `t.me/<bot>?startattach[=command]`,
`t.me/<username>?attach=<bot>[&startattach=command]`,
`t.me/+<phone>?attach=<bot>[&startattach=command]`,
`…&choose=users+bots+groups+channels`. A settings item in the app's
menu (BotFather) fires `settingsButtonClicked`.

## Init data

`Telegram.WebApp.initData` is the raw query string;
`initDataUnsafe` its parsed, **untrusted** form. Empty for keyboard
button and inline mode launches.

**WebAppInitData:** `query_id`, `chat_join_request_query_id` (10.1),
`user`, `receiver`, `chat`, `chat_type` (`sender`, `private`, `group`,
`supergroup`, `channel`), `chat_instance`, `start_param` (also the GET
parameter `tgWebAppStartParam`), `can_send_after`, `auth_date`
(required), `hash` (required), `signature` (required).

**WebAppUser:** `id` (up to 52 significant bits), `is_bot`, `first_name`,
`last_name`, `username`, `language_code`, `is_premium`,
`added_to_attachment_menu`, `allows_write_to_pm`, `photo_url`.
**WebAppChat:** `id`, `type`, `title`, `username`, `photo_url`.

### Validation by the bot's server (HMAC-SHA-256)

1. The app sends the raw `initData` to the server.
2. The data-check-string: every field but `hash`, sorted by key, as
   `key=value`, joined with `\n`.
3. `secret_key = HMAC_SHA256(key: "WebAppData", message: bot_token)`.
4. Valid when `hex(HMAC_SHA256(key: secret_key, message:
   data_check_string)) == hash`.
5. Reject an old `auth_date`; parse the JSON values only after this.

The page's pseudocode writes the arguments of step 3 the other way
round and does not say to leave `hash` out in this section (the
third-party one does): check both against a reference implementation
when it is written.

### Validation by a third party (Ed25519, no bot token)

- The data-check-string: `<bot_id>:WebAppData`, `\n`, then every field
  but `hash` and `signature`, sorted, as `key=value`, joined with `\n`.
- `signature` is its base64url Ed25519 signature; verify it with
  Telegram's public key:
  - production `e7bf03a2fa4602af4580703d88dda5bb59f32ed8b02a56c187fe7d34caed242d`
  - test environment `40055058a4ee38156a06562e52eece92a771bcd8346a8c4615cb7376eddf72ec`
- Check `auth_date`.

The page also disagrees with itself on which launches give
`start_param`, `chat_type` and `chat_instance` (the main app's section
says it does too).

## `Telegram.WebApp`

The script `https://telegram.org/js/telegram-web-app.js?65` loads first,
in `<head>`.

**Fields:** `initData`, `initDataUnsafe`, `version` (6.1), `platform`
(6.4), `colorScheme` (`light`/`dark`), `themeParams`, `isActive` (8.0),
`isExpanded`, `viewportHeight`, `viewportStableHeight` (pin UI to this
one), `headerColor`, `backgroundColor` (6.1), `bottomBarColor` (7.10),
`isClosingConfirmationEnabled` (6.2), `isVerticalSwipesEnabled` (7.7),
`isFullscreen`, `isOrientationLocked`, `safeAreaInset`,
`contentSafeAreaInset` (8.0), and the objects `BackButton`, `MainButton`,
`SecondaryButton` (7.10), `SettingsButton` (7.0), `HapticFeedback`,
`CloudStorage` (6.9), `BiometricManager` (7.2), `Accelerometer`,
`DeviceOrientation`, `Gyroscope`, `LocationManager` (8.0),
`DeviceStorage`, `SecureStorage` (9.0), `Serverless` (new).

**Methods**
- Version and look: `isVersionAtLeast`, `setHeaderColor`,
  `setBackgroundColor`, `setBottomBarColor`, `enable/disableClosingConfirmation`,
  `enable/disableVerticalSwipes`, `requestFullscreen`, `exitFullscreen`,
  `lock/unlockOrientation`, `addToHomeScreen`, `checkHomeScreenStatus`.
- Events: `onEvent`, `offEvent`.
- To the bot and Telegram: `sendData`, `switchInlineQuery`, `openLink`
  (external browser, user gesture), `openTelegramLink`, `openInvoice`,
  `shareToStory`, `shareMessage` (a prepared message), `setEmojiStatus`,
  `requestEmojiStatusAccess`, `downloadFile`, `requestWriteAccess`,
  `requestContact`, `requestChat` (9.6, a prepared button).
- Native UI: `hideKeyboard` (9.1), `showPopup`, `showAlert`,
  `showConfirm`, `showScanQrPopup`, `closeScanQrPopup`,
  `readTextFromClipboard` (attachment menu only).
- Life: `ready` (hide the placeholder early), `expand`, `close`.

**Events (44):** `activated`, `deactivated`, `themeChanged`,
`viewportChanged` (`isStateStable`), `safeAreaChanged`,
`contentSafeAreaChanged`, `mainButtonClicked`, `secondaryButtonClicked`,
`backButtonClicked`, `settingsButtonClicked`, `invoiceClosed` (`url`,
`status`: paid, cancelled, failed, pending), `popupClosed` (`button_id`),
`qrTextReceived` (`data`), `scanQrPopupClosed`, `clipboardTextReceived`,
`writeAccessRequested` and `contactRequested` (`status`),
`biometricManagerUpdated`, `biometricAuthRequested`
(`isAuthenticated`), `biometricTokenUpdated`, `fullscreenChanged`,
`fullscreenFailed`, `homeScreenAdded`, `homeScreenChecked`, the
`accelerometer*`, `deviceOrientation*` and `gyroscope*` events (started,
stopped, changed, failed), `locationManagerUpdated`,
`locationRequested`, `shareMessageSent`, `shareMessageFailed`,
`emojiStatusSet`, `emojiStatusFailed`, `emojiStatusAccessRequested`,
`fileDownloadRequested`.

## The objects

- **BackButton** (6.1): `isVisible`; `onClick`, `offClick`, `show`, `hide`.
- **BottomButton** (`MainButton`, `SecondaryButton`): `type`,
  `iconCustomEmojiId` (9.5), `text`, `color`, `textColor`, `isVisible`,
  `isActive`, `hasShineEffect`, `position` (secondary: left, right, top,
  bottom), `isProgressVisible`; `setText`, `onClick`, `offClick`, `show`,
  `hide`, `enable`, `disable`, `showProgress`, `hideProgress`,
  `setParams`.
- **SettingsButton** (7.0): `isVisible`; `onClick`, `offClick`, `show`,
  `hide`.
- **HapticFeedback:** `impactOccurred` (light, medium, heavy, rigid,
  soft), `notificationOccurred` (error, success, warning),
  `selectionChanged`.
- **CloudStorage** (6.9): per bot and user, up to 1024 items; key 1–128
  of `A-Za-z0-9_-`, value up to 4096 characters; `setItem`, `getItem`,
  `getItems`, `removeItem`, `removeItems`, `getKeys`.
- **DeviceStorage** (9.0): on the device, up to 5 MB; `setItem`,
  `getItem`, `removeItem`, `clear`.
- **SecureStorage** (9.0): Keychain or Keystore, up to 10 items;
  `setItem`, `getItem`, `restoreItem`, `removeItem`, `clear`.
- **BiometricManager** (7.2): `init`, `requestAccess`, `authenticate`
  (gives a token), `updateBiometricToken`, `openSettings`.
- **Accelerometer, Gyroscope, DeviceOrientation** (8.0): `start`
  (`refresh_rate` 20–1000 ms; orientation `need_absolute`), `stop`.
- **LocationManager** (8.0): `init`, `getLocation` (latitude, longitude,
  altitude, course, speed and their accuracies), `openSettings`.
- **Serverless:** `call(name, input, callback)` calls an endpoint of a
  Mini App hosted on Telegram Serverless; the platform checks `initData`
  on each call; errors `ENDPOINT_ERROR` and `UNAUTHORIZED` (see
  [serverless.md](serverless.md)).
- Popups: `PopupParams` (`title` 0–64, `message` 1–256, 1–3 buttons of
  type default, ok, close, cancel, destructive); `ScanQrPopupParams`;
  `EmojiStatusParams` (`duration`); `DownloadFileParams` (`url`,
  `file_name`); `StoryShareParams` (`text`, `widget_link`).

## Theme

**ThemeParams** (15, `#RRGGBB`, each a CSS variable
`--tg-theme-<key with dashes>`): `bg_color`, `text_color`, `hint_color`,
`link_color`, `button_color`, `button_text_color`, `secondary_bg_color`,
`header_bg_color`, `bottom_bar_bg_color`, `accent_text_color`,
`section_bg_color`, `section_header_text_color`,
`section_separator_color`, `subtitle_text_color`,
`destructive_text_color`.

Other CSS variables: `--tg-color-scheme`, `--tg-viewport-height`,
`--tg-viewport-stable-height`, `--tg-safe-area-inset-*`,
`--tg-content-safe-area-inset-*`.

## Testing and debugging

- The test environment allows plain HTTP for Mini App URLs,
  `WebAppInfo.url` and `LoginUrl.url` (see [testing.md](testing.md)).
- iOS: ten taps on Settings, "Allow Web View Inspection", Safari's
  Develop menu.
- Android: USB debugging; hold the version number twice in Settings,
  "Enable WebView Debug"; `chrome://inspect/#devices`.
- Telegram Desktop (beta): Settings, Advanced, Experimental, "Enable
  webview inspection".
- macOS (beta): five clicks on Settings, "Debug Mini Apps".
- Android's User-Agent ends in a performance class `LOW`, `AVERAGE` or
  `HIGH`.
