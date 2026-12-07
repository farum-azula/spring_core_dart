# The AI guide — Spring AI in Dart, chapter by chapter

> Run by hand against a local Ollama: the starter it shows
> ([`spring_boot_starter_ai`](../../framework/starters/ai/spring_boot_starter_ai/README.md)) is
> tested live on Ollama only, so far. CI analyzes it and checks its
> generated code.

One Spring Boot application, a chapter per Spring profile. Each chapter
is a runner that logs what it shows (`@Log()`, Spring's logger, the
levels in `logging.level.*`), written both ways: **declarative**
(beans, annotations and properties, what an application usually writes)
and **programmatic** (the same objects made in code). Every chapter runs
on a local [Ollama](https://ollama.com), no key needed.

## Before you run it

```sh
ollama serve                    # if it is not running already
ollama pull qwen3:1.7b          # the chat model of every chapter
ollama pull nomic-embed-text    # the embedding model of rag

cd example/ai_guide
dart run build_runner build     # after changing beans
dart run bin/main.dart          # the list of chapters
dart run bin/main.dart --spring.profiles.active=chat
```

Run it from `example/ai_guide`: the `mcp-client` chapter starts
`bin/main.dart` from there.

```text
bin/main.dart                            @SpringBootApplication: every chapter's entry point
lib/src/app.dart                         @ComponentScan of lib/src/
lib/src/<chapter>/                       a chapter's beans, each with @Profile(['<chapter>'])
lib/src/contents/                        the list of chapters, the runner of a run without one
lib/resources/application.yml            what every chapter shares: Ollama, and what is in the build
lib/resources/application-<chapter>.yml  a chapter's own settings, when it has some
lib/resources/handbook.md                the document of the rag chapter
```

## The chapters

| Chapter | What it shows | Open | Run |
|---|---|---|---|
| chat | `ChatClient`: a call, a stream, template params, a `Prompt` with the provider's options, the usage | [`lib/src/chat/`](lib/src/chat/), [`application-chat.yml`](lib/resources/application-chat.yml) | `--spring.profiles.active=chat` |
| tools | `@Tool` methods of a bean, a `FunctionToolCallback`, values for the tools only (`ToolContext`) | [`lib/src/tools/`](lib/src/tools/) | `--spring.profiles.active=tools` |
| structured-output | `entity<T>()` of an `@Introspected` class, checked against its schema (`validateSchema`), a list, Ollama's own `format`, a converter | [`lib/src/structured_output/`](lib/src/structured_output/) | `--spring.profiles.active=structured-output` |
| rag | ETL (a text read, split by tokens, embedded, stored), `QuestionAnswerAdvisor`, `RetrievalAugmentationAdvisor` with a rewritten question and a metadata filter | [`lib/src/rag/`](lib/src/rag/), [`application-rag.yml`](lib/resources/application-rag.yml), [`handbook.md`](lib/resources/handbook.md) | `--spring.profiles.active=rag` |
| sessions | a conversation remembered: a `SessionRepository` bean, `SessionMemoryAdvisor`, what the session kept | [`lib/src/sessions/`](lib/src/sessions/), [`application-sessions.yml`](lib/resources/application-sessions.yml) | `--spring.profiles.active=sessions` |
| mcp-server | an MCP server on stdio: `@McpTool`, `@McpResource` (with `ttlMs` and `cacheScope`), `@McpPrompt`, a specification bean | [`lib/src/mcp_server/`](lib/src/mcp_server/), [`application-mcp-server.yml`](lib/resources/application-mcp-server.yml) | started by `mcp-client` (or an IDE) |
| mcp-client | an MCP client that starts the `mcp-server` chapter as a process: its tools for the model, which tool context goes to the server, the client used directly | [`lib/src/mcp_client/`](lib/src/mcp_client/), [`application-mcp-client.yml`](lib/resources/application-mcp-client.yml) | `--spring.profiles.active=mcp-client` |
| prompt-cache | the prompt cache: a long fixed system text, its tokens read from the cache on the next questions | [`lib/src/prompt_cache/`](lib/src/prompt_cache/), [`application-prompt-cache.yml`](lib/resources/application-prompt-cache.yml) | `--spring.profiles.active=prompt-cache` |

Each command is `dart run bin/main.dart` with the option of its row. The
file of a chapter's runner (`*_chapter.dart`) says at its top what it
does and where the rest is.

**mcp-server** has no runner: the server answers on stdin and stdout
until its client closes them, so `bin/main.dart` leaves its context
open. stdout is the protocol's, so its profile sends the logs to stderr
(`logging.console.target: stderr`) and prints no banner; the server's
lifecycle refuses to start otherwise. An IDE or Claude Desktop starts it
with the same command, `dart run bin/main.dart
--spring.profiles.active=mcp-server`, in `example/ai_guide`.

**mcp-client** names that command as its connection `library`
(`spring.ai.mcp.client.stdio.connections.library`), lists the server's
tools, lets the model call them, and then reads a resource and calls a
tool through the `McpClient` itself. The server's process gets only a
few variables of the guide's environment (`HOME`, `PATH`, `TMPDIR`, ...;
the starter's README lists them): a variable it needs besides goes in
the connection's `env` (`PUB_CACHE: /srv/pub-cache`). On Windows the
command runs through the shell: `command: cmd.exe`, `args: [/c, dart,
run, bin/main.dart, --spring.profiles.active=mcp-server]`.

## One build, a profile per chapter

Each optional module of the starter has a build switch
(`@AutoConfigurationModule(build: AutoConfigurationBuild(...))`): the
generator compiles it in or leaves all of its code out by a property,
which it reads when it writes the application from `application.yml`
(or `application.properties`) **without a profile**. A profile is chosen
when the application starts, after the build, so the generator never
reads `application-<chapter>.yml` nor a document limited by
`spring.config.activate.on-profile`; a switch set only there leaves its
module out of the build, with a warning.

So the first document of [`application.yml`](lib/resources/application.yml)
names every module some chapter uses:

| Build switch | Module | Chapter |
|---|---|---|
| `spring.ai.model.chat: ollama` | Ollama's chat model | all but mcp-server |
| `spring.ai.model.embedding: ollama` | Ollama's embedding model | rag |
| `spring.ai.tokenizer.encoding: cl100k_base` | the `Tokenizer` | rag |
| `spring.ai.session.enabled: true` | the `SessionService` | sessions |
| `spring.ai.mcp.server.enabled: true`, `stdio: true` | the MCP server on stdio | mcp-server |
| `spring.ai.mcp.client.enabled: true` | the MCP clients | mcp-client |

At run time the same properties are the modules' conditions
(`@ConditionalOnProperty`). The documents after the first one switch the
modules that act on their own off in the chapters that are not theirs:

```yaml
---
spring:
  config:
    activate:
      on-profile: '!mcp-server'   # every run but the server's
  ai:
    mcp:
      server:
        enabled: false
```

and the same for the MCP client (`!mcp-client`: it would start the
server's process) and the sessions (`!sessions`). The build skips these
documents and still reads `true`. The chat model, the embedding model and
the tokenizer are beans of every chapter, which do nothing until they
are called. The chapters' own beans carry `@Profile(['<chapter>'])`, and
the list printed by a run without a chapter is a runner of the
`default` profile, the one Spring activates when no other is.

An application of its own names in `application.yml` only what it uses:
nothing else of the starter is in its build.

## Another provider

The chapters name Ollama in `application.yml`; another provider is a few
lines there, and its module in the build instead. Anthropic, whose
prompt cache works when the request says where (the prompt-cache chapter
then prints its cached tokens):

```yaml
spring:
  ai:
    model:
      chat: anthropic
    anthropic:
      api-key: ${ANTHROPIC_API_KEY}
      chat:
        model: claude-sonnet-5-5
        # The prompt cache is Anthropic's when the request says where:
        cache-options:
          strategy: system-and-tools
```

Anthropic has no embedding model: rag keeps `spring.ai.model.embedding:
ollama` or takes another provider's. The chat chapter's programmatic
part passes `OllamaChatOptions`; with another provider it passes that
provider's options (`AnthropicChatOptions`). OpenAI, Google GenAI,
Mistral AI and DeepSeek are written the same way (see the starter's
[README](../../framework/starters/ai/spring_boot_starter_ai/README.md)); a server that speaks
OpenAI's API (LM Studio, vLLM, Docker Model Runner) is `openai` with its
`base-url`.
