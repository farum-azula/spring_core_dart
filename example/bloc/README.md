# Bloc Showcase

[Bloc](https://pub.dev/packages/flutter_bloc) and Cubit in a Spring Boot
Flutter app, with no starter for them. A bloc is a class, so it is a
bean: its dependencies come by injection, its lifetime is its scope, and a
widget takes it from the context. The app has no `BlocProvider`, no
service locator and no `close()` of its own.

## What it shows

| Where | What |
|---|---|
| `lib/src/blocs/counter_cubit.dart` | a Cubit for the whole app: `@Component()`, one for the application |
| `lib/src/blocs/books_bloc.dart` (`books_event.dart`, `books_state.dart`) | a Bloc with events and states; its repository comes through the constructor |
| `lib/src/blocs/draft_cubit.dart` | a Cubit of one screen: `@Scope(NavigationScopes.route)`, made when the screen opens and closed when it does |
| `lib/src/blocs/closed_with_bean.dart` | a mixin with a `@PreDestroy` method that closes the bloc when its bean is destroyed |
| `lib/src/events/` | `SpringBlocObserver`: Bloc's observer as a bean, which publishes every bloc's events, state changes and errors as application events |
| `lib/src/journal.dart` | a bean that hears the blocs with `@EventListener` (all of them, or one by a `condition`) and subscribes to none |
| `lib/src/pages/` | the screens: `BlocBuilder(bloc: context.bean<CounterCubit>(), ...)`, Bloc's own widget given the bean |
| `test/blocs_test.dart` | the beans started with `springBootTest` and a repository replaced by `BeanOverride`; the blocs closed with the application; a screen's cubit closed with the screen |

## Two things to know

- **The container does not close a bloc by itself.** A bean's `close()`
  is not called when a component is destroyed, so each bloc has the
  `ClosedWithBean` mixin (one `@PreDestroy` method).
- **A bloc keeps the observer there was when it was made.** So the
  observer must take its place before the first bloc is created:
  `SpringBlocObserver` is a `BeanFactoryPostProcessor`, which the
  container runs before it makes any other bean.

## In code

**Blocs made by `@Bean` methods.** The blocs here are components. The
same beans can come from `@Bean` methods of a configuration class, for a
bloc of a package you cannot annotate, or one whose arguments are chosen
in code. A `@Bean` method's object gets its `close()` called when its
bean is destroyed (the inferred destroy method), so these blocs need
neither `@Component()` nor `ClosedWithBean`:

```dart
@Configuration()
class BlocConfig {
  @Bean()
  CounterCubit counterCubit() => CounterCubit();

  @Bean()
  BooksBloc booksBloc(BookRepository repository) => BooksBloc(repository);

  @Bean()
  @Scope(NavigationScopes.route)
  DraftCubit draftCubit() => DraftCubit();
}
```

**A bloc taken in code.** `context.bean<CounterCubit>()` is the widget's
way; elsewhere it is the context's `getBean`:
`app.getBean<CounterCubit>()` in a test, or
`SpringScope.of(context).getBean<CounterCubit>()`.

**The blocs heard in code.** Instead of the journal's `@EventListener`
methods, code that is not a bean (a widget's `State`) adds a listener to
the context and removes it when it goes away:

```dart
final registration = SpringScope.of(context, listen: false)
    .addListener<BlocStateChanged>(
      (change) => log.info('${change.bloc}: ${change.current} → ${change.next}'),
    );
// in dispose():
registration.remove();
```

## Run

```bash
flutter pub get
dart run build_runner build
flutter run -d chrome          # http://localhost:5076/, or another device
flutter test
```
