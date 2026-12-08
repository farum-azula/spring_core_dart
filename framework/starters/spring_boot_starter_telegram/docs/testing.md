# Testing a bot

Read on 2 December 2026 from [Mini Apps](https://core.telegram.org/bots/webapps),
[Bot Features](https://core.telegram.org/bots/features) and the
[Bot API](https://core.telegram.org/bots/api), with
[TON's guide](https://docs.ton.org/v3/guidelines/dapps/tma/guidelines/testing-apps).

## Telegram's test environment

- A separate Telegram: its own users and its own BotFather; a bot is
  made there again.
- The Bot API of the test environment: `https://api.telegram.org/bot<token>/test/METHOD_NAME`.
- Plain HTTP is allowed for Mini App URLs, `WebAppInfo.url` and
  `LoginUrl.url`.
- Flood limits are not raised there, and may be stricter.
- Every bot may use the attachment menu there (`/setattach`).
- A `file_id` belongs to one bot: a test bot uploads its own files.
- Logging in to it:
  - iOS: ten taps on Settings, Accounts, Login to another account, Test.
  - Telegram Desktop: Settings, Shift + Alt + right click on "Add
    Account", "Test Server".
  - macOS: ten clicks on Settings for the debug menu, ⌘ + click on "Add
    Account".
- Whether Telegram Serverless works for bots of the test environment is
  not documented.

## The local Bot API server

[tdlib/telegram-bot-api](https://github.com/tdlib/telegram-bot-api): see
[bot-api.md](bot-api.md). Not needed to test the starter.

## How the starter is tested

1. **Without Telegram** (the bulk, in CI): a tester of the starter
   replaces the Bot API at the HTTP level, feeds the application updates
   (commands, presses, payments) and records the calls it makes; no
   network, no token. Both styles: `springBootTest(...)` and
   `@SpringBootTest`.
2. **By hand, self-hosted on a laptop:** `hosting: self`, long polling
   (no public address needed) and a bot of the test environment; the
   token in an environment variable, never in a file of the repository.
3. **On Telegram Serverless:** once a bot has access; the CLI works
   through Telegram's cloud (see [serverless.md](serverless.md)).
