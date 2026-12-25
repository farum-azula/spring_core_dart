## Unreleased

- **Fixed:** reading a prebuilt index on the web no longer stops the page: a file of 14 MB held its thread for about 140 ms, several lost frames; it is now read in pieces of 4 ms.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Changed:** the repository is now `farum-azula/spring_dart`; the package's `repository` and the links of its README point there. Nothing in the code changed.

## 0.12.4

- **Breaking:** the package is `spring_search_core` (it was `spring_search_dart`), in `framework/core/spring_search_core`, as the family's core packages are named: a git dependency takes the new name and `path:`, and imports become `package:spring_search_core/spring_search_core.dart`. Its auto-configuration module is `springSearchCoreAutoConfiguration`.
- Docs: the README's git dependency names the package's real `path:`.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- No changes of its own; released with the family version 0.11.1.

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- Documentation: the dartdoc of `SearchIndexInvalidatedEvent` reads `SearchDocumentSource` instances, an inline code span no longer glued to a plural.

## 0.10.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.10.0.

## 0.9.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.9.0.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- No changes of its own; released with the family version 0.8.0.

## 0.7.4

- `SearchIndexInvalidatedEvent` names itself (`eventName`), readable in a release build.

## 0.7.3

- A hit's highlights are found when first asked for (`SearchHit.lazy`): a search finds them for the hits shown, not for every document that matched, which with an index read from its file analyzed every one of them again (800 ms on a slow laptop for a common word). The index file is a line per piece (format 2), read with a pause every few milliseconds (`SearchIndex.fromJsonParts`), so reading it does not hold the thread that draws.
- The index the build writes (`spring.search.prebuilt`, on by default): for the pages of `spring.search.markdown` the generator writes the index of each language to `lib/resources/spring_gen/search/<language>.json` (a Flutter asset, never embedded), and the `SearchService` reads it instead of reading every page and building the index: one download and a fraction of a second instead of hundreds of files and seconds of work on the thread that draws. A file is used only when its analyzer and its Markdown entries are the app's, and not when the app has sources of its own for that language. `SearchIndex.toJson`/`SearchIndex.fromJson`, `SearchIndexFiles`, `SearchIndexWriter` and `bin/search_index.dart` (what the generator runs); a term's postings are decoded when a search first needs them.
- `LanguageSearchDocumentSource`: a source that knows its languages before reading; `MarkdownSearchSource` is one, and the search reads only the files of the language searched (and the default language's for a page without a translation), so a site whose pages are downloaded fetches those of one language. A location of any root (`asset:docs/**/*.md`) gives its paths relative to its folder.
- The documents are read once and the index of a language is built when that language is first searched: a search waits for its own language only (`SearchService.isIndexed(language)`, `prepare(language:)`).
- `spring.search.indexing: background`: the indexes build right after the start, while the app runs, the default language first.
- `spring.search.indexing` (`first-search` by default, `start`): `start` builds the indexes while the application starts (the `searchIndexRunner`, an `ApplicationRunner`), so a Flutter app builds them behind its splash. `SearchService.prepare()` starts the build now (when the search opens) and `prepared` tells whether it started; a search waits for the same build.
- The indexes build a few dozen documents at a time with a pause between (`SearchIndex.buildAsync`), so an app keeps drawing its frames while they build: the first search no longer freezes the screen. Reading the documents pauses the same way, since resources held in memory give their text without a real pause.
- `SearchRanker.rank` gets the `SearchQuery` searched (`rank(hit, score, query)`): a ranker can put the page whose name the query is first, which the hit alone cannot tell.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- Not published yet (`tool/publish.dart` skips it): a git dependency of this repository. The `SearchService` bean searches the documents of the `SearchDocumentSource` beans and of `spring.search.markdown` (Markdown resources cut into sections with GitHub's anchors, translations `name.ja.md` next to the file). Analyzers per language (`SearchAnalyzer` beans, `spring.search.analyzers`): words in any script and Chinese, Japanese and Korean in pairs of characters, camel-case parts, accents, English stop words and endings. BM25 per field (`spring.search.fields`), every word or one of them (`spring.search.operator`), the word being typed as a prefix, typos (`spring.search.fuzzy`), phrases in double quotes, `SearchRanker` beans, one hit per page (`spring.search.collapse-by`), highlights and snippets. `SearchIndexInvalidatedEvent` builds the index again.
