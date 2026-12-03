# Telegram Serverless

Read on 2 December 2026 from [core.telegram.org/bots/serverless](https://core.telegram.org/bots/serverless),
the npm package [`@tgcloud/cli`](https://www.npmjs.com/package/@tgcloud/cli)
and [a third party's review](https://hackernoon.com/telegram-can-host-your-bot-should-you-give-up-your-vps).

Telegram runs a bot's code on its own servers: no server, container or
webhook of the bot's own. A closed test began in July 2026 (contest
participants); Mini App hosting came on 6 October 2026 with CLI 0.2.0,
the latest version on npm. Access is early access: BotFather, the bot,
Serverless. No price is published.

## The runtime

- Each call runs in a lightweight V8 isolate.
- Plain JavaScript ES modules; a handler's default export takes the
  payload (the `Message`, for example) and a per-call `ctx`.
- A module sees two things only: the platform's SDK and the project's
  other modules. No npm packages, no file system, **no WebAssembly**, no
  network but the SDK's `fetch`.
- The only global the page names is `console`; `setTimeout`, `crypto`,
  `TextEncoder`, `eval` are not mentioned.
- No build step, no `node_modules` at run time.

## The model

- Updates come by a webhook the platform manages. Each update type is a
  file `handlers/<type>.js` (`handlers/message.js`,
  `handlers/callback_query.js`, …); a type without a non-empty file is
  ignored.
- No cron or schedules are documented; the review computed time-based
  state when a request arrives.

## The SDK (`import { api, fetch, db } from 'sdk'`)

- `api.<method>(params)`: the whole Bot API; results unwrapped; failures
  throw `BotApiError` (`code`, `description`, `method`, `parameters`).
  `InputFile` for uploads, `api.getFileContent`, `api.getFileStream`. The
  bot's token is the platform's: the code never has it.
- `fetch`: a fetch-like client; bodies as strings, JSON, forms,
  `Uint8Array`, `InputFile`, `FormData`; responses as `.json()`,
  `.text()` or a stream.
- `db`: one SQLite store per bot; a query builder and schema DSL after
  Drizzle; raw SQL with `db.run`, `db.all`, `db.get`, `db.values`.
  Foreign keys are refused (`.references()` and `foreignKey()` throw).
  Deploying never touches the database: `migrate` applies the schema.

## Limits

Stated: uploads 50 MB (photos 10 MB), `getFile` 20 MB, a `fetch`
response at most 30 MB, batch inserts bounded by SQLite's variable limit.
Not stated: code size, files, CPU, wall time, memory, outbound requests.
The review saw, on its early-access account: full scans failing above
50,000 rows, single inserts of at most 10,000 rows.

## Project and deployment

```
tgcloud.jsonc        — the project; "static" names the Mini App folder
tgcloud/
  schema.js          — the database schema
  lib/               — shared modules (subfolders allowed)
  handlers/          — one file per update type (flat)
  endpoints/         — Mini App endpoints (flat)
```

- Relative imports end in `.js` and stay inside `tgcloud/`.
- The CLI needs Node 18+: `npm create @tgcloud/bot <dir>` or
  `npm install -g @tgcloud/cli`. Commands: `init`, `add`, `login`,
  `status`, `diff`, `push` (`--force`), `migrate` (`--dry-run`, `--safe`,
  `--yes`, `--local`), `run` (`--ctx`), `fetch`, `pull`, `reset`,
  `webhook` (`sync`, `--drop-pending`), `completion`, `upgrade`.
- The CLI's token: `TGCLOUD_TOKEN` for CI, else `.tgcloud/credentials`
  after `login`. Secrets for handler code are not documented.
- The CLI package depends only on `commander`, `chalk`, `ora`, `diff`
  and `json5`: no isolate runtime, no SQLite. So `run` and
  `migrate --local` most likely work through Telegram's cloud; there is
  no Docker image or self-hosted runtime. To be checked in a first run.

## Mini App hosting (6 October 2026)

- The folder named by `static` is served at `https://app<app_id>.tgcloud.ai/`.
- `endpoints/<name>.js` are called from the front end with
  `Telegram.WebApp.Serverless.call('<name>', input)`; the platform checks
  the init data first (`401` otherwise). They are named calls, not HTTP
  routes, and work only with Telegram's init data.

## What a Dart build needs there

- JavaScript (dart2js), as the runtime has no WebAssembly. The rest of
  the framework stays WebAssembly first: the missing WebAssembly is the
  platform's limit.
- The bundle goes in `tgcloud/lib/` and the handlers import it with a
  relative `.js` path. Whether dart2js output loads as a module there,
  and which globals it finds (`self`, timers and promises for Dart's
  microtasks), is not documented: the first run checks it.
- The bot's calls go through the SDK's `api` and `fetch`, its data
  through `db`: the starter passes them to the Dart side.
- Album messages arrive as separate calls; putting them together needs
  the store.
