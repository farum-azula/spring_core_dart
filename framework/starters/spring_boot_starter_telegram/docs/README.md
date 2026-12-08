# What Telegram's bots can do, and the design of the starter

Telegram's documentation, read once and written down here, so the work
on the starter does not read the sites again. Each page says what it
covers, and what was not read or not verified.

- **Read on:** 2 December 2026.
- **Bot API:** 10.5 (22 November 2026).
- **Telegram Serverless CLI:** `@tgcloud/cli` 0.2.0 (6 October 2026).

## Telegram's side

| Page | What it covers |
|---|---|
| [bot-api.md](bot-api.md) | The versions of 2026, getting updates (every update type, polling, webhooks), the methods by section, making requests, files, errors, limits, formatting, the local Bot API server |
| [keyboards-and-callbacks.md](keyboards-and-callbacks.md) | Every kind of button of both keyboards, what each sends back, callback queries and their answers, editing and deleting, ephemeral messages |
| [commands-and-settings.md](commands-and-settings.md) | Commands and their scopes, deep links, the menu button, `setMySettings`, privacy mode, topics, business, bot-to-bot and guest bots |
| [messages.md](messages.md) | Every field of `Message`: the kinds of content and the service messages a bot must route |
| [inline-mode.md](inline-mode.md) | Inline queries and their answers, the result types, chosen results, Mini App queries, prepared messages and buttons |
| [payments.md](payments.md) | Invoices, Telegram Stars, the checkout queries, subscriptions, paid media, refunds |
| [other-interactions.md](other-interactions.md) | Polls and quizzes, checklists, dice, reactions, games, gifts, suggested posts, widgets, streaming drafts |
| [mini-apps.md](mini-apps.md) | Mini Apps: how they are launched, the init data and its validation, the `Telegram.WebApp` object, events, storage, sensors, theme, testing and debugging |
| [serverless.md](serverless.md) | Telegram Serverless: the runtime, its SDK, limits, deployment, Mini App hosting, what a Dart build needs there |
| [testing.md](testing.md) | The test environment, the local Bot API server, how the starter is tested |
| [spring-starters.md](spring-starters.md) | The Java starters for Telegram bots that exist (none is Spring's own) |

## The starter

| Page | What it covers |
|---|---|
| [spec.md](spec.md) | The specification: principles, packages, phases and how each is accepted, what the owner still confirms |
| [spec-bot.md](spec-bot.md) | The bot's requirements (`BOT-…`) |
| [spec-mini-app.md](spec-mini-app.md) | The Mini App's requirements (`APP-…`): a Flutter web front and its endpoints |
| [spec-hosting.md](spec-hosting.md) | Hosting and the build (`HOST-…`): the properties, self-hosted and Telegram Serverless |
| [architecture.md](architecture.md) | How: the layers, the types and their extension points, the modules and build switches, the generator's part, the order of work |
| [design.md](design.md) | Why: the owner's decisions and the reasoning behind the specification |

## Sources

- [Telegram Bot API](https://core.telegram.org/bots/api) and its
  [changelog](https://core.telegram.org/bots/api-changelog)
- [Telegram Bot Features](https://core.telegram.org/bots/features)
- [Telegram Mini Apps](https://core.telegram.org/bots/webapps)
- [Telegram Serverless](https://core.telegram.org/bots/serverless)
- [`@tgcloud/cli` on npm](https://www.npmjs.com/package/@tgcloud/cli)
- [Telegram Can Host Your Bot (HackerNoon, 21 October 2026)](https://hackernoon.com/telegram-can-host-your-bot-should-you-give-up-your-vps):
  a third party's experience of the early access

The pages give Telegram's facts in our words; Telegram's documentation
is the reference when they disagree. When a new Bot API version comes
out, read its changelog entry and update the pages it touches.
