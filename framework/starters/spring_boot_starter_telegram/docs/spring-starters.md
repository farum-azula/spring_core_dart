# Java starters for Telegram bots

Searched on 2 December 2026. Spring has no starter of its own for
Telegram; the community's are:

- **TelegramBots (rubenlagus):** separate starters for long polling and
  webhooks (`telegrambots-springboot-longpolling-starter`,
  `telegrambots-springboot-webhook-starter`); the application gives a
  bean that consumes each `Update`, and a `TelegramClient` to call the
  Bot API.
- **telegram-bot-spring-template (murkaed):** Java 17, Spring Boot 3;
  `telegram.bot.mode` long polling (default) or webhook (a separate
  module); handlers are `@Component`s behind an interceptor, dispatcher
  and router pipeline.
- **ksilisk/telegram-bot-spring** (0.7.0): also a mode without ingress,
  for tests and replays, and a custom mode with an `UpdateIngress` bean.
- Older or of unclear maintenance: `telegram-spring-boot-starter`
  (xabgesagtx), `telegram-bot-api-spring-boot-starter` (orgyflame,
  WebFlux), `spring-boot-starter-telegram-bot` (pbalandin).

None is a standard, so the starter takes its shape from Spring itself
(see [design.md](design.md)) and depends on no third-party Telegram
library.

Links:
[TelegramBots webhook starter](https://central.sonatype.com/artifact/org.telegram/telegrambots-springboot-webhook-starter),
[TelegramBots long polling starter](https://www.javadoc.io/doc/org.telegram/telegrambots-springboot-longpolling-starter/7.0.0-rc0),
[murkaed/telegram-bot-spring-template](https://github.com/murkaed/telegram-bot-spring-template),
[ksilisk/telegram-bot-spring](https://awesome.ecosyste.ms/projects/github.com%2Fksilisk%2Ftelegram-bot-spring).
