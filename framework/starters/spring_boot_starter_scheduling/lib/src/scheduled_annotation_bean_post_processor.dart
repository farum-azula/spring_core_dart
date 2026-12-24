import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_scheduling/src/config/scheduling_properties.dart';
import 'package:spring_boot_starter_scheduling/src/cron_expression.dart';
import 'package:spring_boot_starter_scheduling/src/externally_triggered_scheduler.dart';
import 'package:spring_boot_starter_scheduling/src/scheduled.dart';
import 'package:spring_boot_starter_scheduling/src/scheduled_task_decorator.dart';
import 'package:spring_boot_starter_scheduling/src/task_scheduler.dart';
import 'package:spring_boot_starter_scheduling/src/trigger.dart';

const _log = SpringLog('spring.scheduling');

/// The bean that turns `@Scheduled` methods into running tasks. The
/// starter registers it; applications only look at it to list their
/// scheduled tasks, for example on an admin page or in a test.
///
/// It reads the methods from `BeanDefinition.annotatedMethods`, which the
/// generator writes. Each `@Scheduled` is checked when its bean is
/// created, so a wrong attribute fails the start naming `Class.method`.
/// The tasks start when the context has been refreshed; a bean created
/// later, such as a `@Lazy` one, starts its tasks at once. Closing the
/// context cancels them. Only singletons are scheduled: `@Scheduled` on a
/// bean of another scope is ignored with a warning.
///
/// The method is called on the bean as other beans see it, so AOP advice
/// (`@Around`, `@Cacheable`, ...) applies. What every run of every method
/// needs around it (the locks of `spring.task.scheduling.lock.*`) comes
/// from the [ScheduledTaskDecorator] beans. A scheduler whose runs come
/// from outside the process (an [ExternallyTriggeredScheduler], such as
/// the Supabase starter's pg_cron one) is handed each task through
/// `register` instead of `schedule`, in every isolate.
///
/// ```dart
/// // An admin command lists the scheduled tasks and their next runs.
/// final processor = context.getBean<ScheduledAnnotationBeanPostProcessor>();
/// for (final task in processor.scheduledTasks) {
///   log.info('${task.name}: next at ${task.nextExecution}');
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// ScheduledAnnotationBeanPostProcessor processor =
///     context.getBean(ScheduledAnnotationBeanPostProcessor.class);
/// processor.getScheduledTasks().forEach(task -> log.info("{}", task));
/// ```
final class ScheduledAnnotationBeanPostProcessor extends BeanPostProcessor
    with SmartLifecycle
    implements BeanFactoryAware, DisposableBean, TimerDrivenWork {
  /// A processor that runs the methods on [scheduler], unless they name
  /// another one, wrapped by [decorators], and resolves `${...}` in the
  /// attributes with [environment].
  ScheduledAnnotationBeanPostProcessor(
    TaskScheduler scheduler,
    this.environment, {
    SchedulingIsolates isolates = SchedulingIsolates.primary,
    List<ScheduledTaskDecorator> decorators = const [],
  }) : _scheduler = (() => scheduler),
       _isolates = (() => isolates),
       _decorators = (() => decorators);

  /// The same, with the scheduler and the isolates looked up on first use:
  /// a post-processor that takes beans when it is made makes them before
  /// the other post-processors, which then skip them (Spring's "not
  /// eligible for getting processed by all BeanPostProcessors").
  ScheduledAnnotationBeanPostProcessor.lazy(
    TaskScheduler Function() scheduler,
    this.environment, {
    required SchedulingIsolates Function() isolates,
    List<ScheduledTaskDecorator> Function()? decorators,
  }) : _scheduler = scheduler,
       // A named parameter cannot be private, so no `this._isolates`.
       // ignore: prefer_initializing_formals
       _isolates = isolates,
       _decorators = decorators ?? (() => const []);

  final TaskScheduler Function() _scheduler;
  final SchedulingIsolates Function() _isolates;
  final List<ScheduledTaskDecorator> Function() _decorators;

  /// Which isolates of a server's pool run the methods
  /// (`spring.task.scheduling.isolates`): in another isolate than the
  /// first, none with [SchedulingIsolates.primary].
  late final SchedulingIsolates isolates = _isolates();

  /// The default scheduler of `@Scheduled` methods, used when they give
  /// no `scheduler:`.
  late final TaskScheduler scheduler = _scheduler();

  /// What wraps every run, the first outermost: the
  /// [ScheduledTaskDecorator] beans, in their order, found when the first
  /// task starts.
  late final List<ScheduledTaskDecorator> decorators = List.unmodifiable(
    _decorators(),
  );

  /// Resolves the `${...}` placeholders of the attributes.
  final PropertyResolver environment;

  BeanFactory? _beanFactory;
  final _definitions = <_ScheduledMethod>[];
  final _tasks = <ScheduledTask>[];
  var _running = false;

  /// The tasks started for `@Scheduled` methods, one per annotation, in
  /// start order. A one-time task stays listed after its run; the list is
  /// empty before the context is refreshed and after it closes.
  List<ScheduledTask> get scheduledTasks => List.unmodifiable(_tasks);

  /// The `@Scheduled` methods found, with their triggers; not those whose
  /// runs come from outside the process ([ExternallyTriggeredScheduler]).
  @override
  Iterable<String> get timerDrivenWork => [
    for (final method in _definitions)
      if (_schedulerOf(method) is! ExternallyTriggeredScheduler)
        '@Scheduled ${method.name} (${method.trigger})',
  ];

  @override
  void setBeanFactory(BeanFactory beanFactory) => _beanFactory = beanFactory;

  @override
  Object postProcessAfterInitialization(Object bean, String beanName) {
    final factory = _beanFactory;
    if (factory is! BeanDefinitionRegistry ||
        !(factory! as BeanDefinitionRegistry).containsBeanDefinition(
          beanName,
        )) {
      return bean;
    }
    final definition = (factory as BeanDefinitionRegistry).getBeanDefinition(
      beanName,
    );
    final methods = [
      for (final method in definition.annotatedMethods)
        if (method.annotations.whereType<Scheduled>().isNotEmpty) method,
    ];
    if (methods.isEmpty) {
      return bean;
    }
    // The class as the generator wrote it (`...#BooksJobs`): the name of
    // a type at run time is shortened in a minified JavaScript build. A
    // `@Bean` method's source (`...#Config.jobs`) names another class.
    final owner = switch (definition.source?.split('#')) {
      [_, final name] when name.isNotEmpty && !name.contains('.') => name,
      _ => _typeName(definition.beanType),
    };
    // Tasks run from outside go to every isolate: any of them may be
    // asked for a run.
    if (isolates == SchedulingIsolates.primary &&
        !IsolateInfo.current.primary &&
        scheduler is! ExternallyTriggeredScheduler) {
      _log.debug(
        () =>
            '@Scheduled methods of $owner run in the primary isolate only '
            '(spring.task.scheduling.isolates=primary)',
      );
      return bean;
    }
    if (definition.scope != ScopeType.singleton) {
      _log.warning(
        "@Scheduled methods of $owner are ignored: bean '$beanName' has "
        "scope '${definition.scope}'; only singletons are scheduled",
      );
      return bean;
    }
    final found = <_ScheduledMethod>[];
    for (final method in methods) {
      final name = '$owner.${method.name}';
      if (method.parameterTypes.isNotEmpty || method.parameters.isNotEmpty) {
        throw StateError(
          'Invalid @Scheduled method $name: it must not take parameters',
        );
      }
      final annotations = method.annotations.whereType<Scheduled>().toList();
      for (final (index, annotation) in annotations.indexed) {
        final trigger = _trigger(annotation, name);
        if (trigger != null) {
          found.add(
            _ScheduledMethod(
              name,
              // The same on every server: the bean name, the method and,
              // for several @Scheduled, the place of this one.
              annotations.length == 1
                  ? '$beanName.${method.name}'
                  : '$beanName.${method.name}#${index + 1}',
              beanName,
              method,
              trigger,
              _schedulerName(annotation, name),
            ),
          );
        }
      }
    }
    _definitions.addAll(found);
    if (_running) {
      found.forEach(_start);
    }
    return bean;
  }

  // The qualifier (or bean name) of `scheduler:`, checked against the bean
  // definitions now; the bean itself is looked up when the task starts.
  String? _schedulerName(Scheduled scheduled, String method) {
    final text = scheduled.scheduler;
    if (text == null) {
      return null;
    }
    final String name;
    try {
      name = environment.resolveRequiredPlaceholders(text).trim();
    } on Object catch (error) {
      throw StateError(
        'Invalid @Scheduled on $method: scheduler "$text": '
        '$error',
      );
    }
    if (name.isEmpty) {
      return null; // like Spring's default "": the default scheduler
    }
    if (!_beanFactory!.containsBeanOfType(TaskScheduler, qualifier: name)) {
      throw StateError(
        "Invalid @Scheduled on $method: scheduler '$name': no TaskScheduler "
        'bean with this qualifier or name',
      );
    }
    return name;
  }

  // The trigger of one @Scheduled, or null when its cron is `-`.
  Trigger? _trigger(Scheduled scheduled, String method) {
    Never invalid(String reason) =>
        throw StateError('Invalid @Scheduled on $method: $reason');

    String resolve(String text, String attribute) {
      try {
        return environment.resolveRequiredPlaceholders(text).trim();
      } on Object catch (error) {
        invalid('$attribute "$text": $error');
      }
    }

    Duration? duration(Duration? value, String? text, String attribute) {
      // Like Spring: a text that is (or resolves to) blank is not set.
      final resolved = switch (text) {
        final text? when text.trim().isNotEmpty => switch (resolve(
          text,
          '${attribute}String',
        )) {
          '' => null,
          final resolved => resolved,
        },
        _ => null,
      };
      if (value != null && resolved != null) {
        invalid('give $attribute or ${attribute}String, not both');
      }
      var result = value;
      if (resolved != null) {
        try {
          result = DurationStyle.parse(resolved);
        } on FormatException catch (error) {
          invalid(
            '${attribute}String "$text" is not a duration '
            '(${error.message})',
          );
        }
      }
      if (result != null && result.isNegative) {
        invalid('$attribute must not be negative');
      }
      return result;
    }

    final rate = duration(
      scheduled.fixedRate,
      scheduled.fixedRateString,
      'fixedRate',
    );
    final delay = duration(
      scheduled.fixedDelay,
      scheduled.fixedDelayString,
      'fixedDelay',
    );
    final initialDelay = duration(
      scheduled.initialDelay,
      scheduled.initialDelayString,
      'initialDelay',
    );
    final kinds = [scheduled.cron != null, rate != null, delay != null];
    final count = kinds.where((k) => k).length;
    if (count == 0 && initialDelay != null) {
      // Spring 6.1: only an initial delay is a one-time task.
      return _OneTimeTrigger(initialDelay);
    }
    if (count != 1) {
      invalid(
        count == 0
            ? 'give one of cron, fixedRate or fixedDelay (or only '
                  'initialDelay to run once)'
            : 'give only one of cron, fixedRate or fixedDelay',
      );
    }
    if (scheduled.cron case final cron?) {
      if (initialDelay != null) {
        invalid('initialDelay is not supported with cron');
      }
      final expression = resolve(cron, 'cron');
      if (expression == Scheduled.cronDisabled) {
        _log.debug('@Scheduled $method is switched off (cron "-")');
        return null;
      }
      final zone = scheduled.zone == null
          ? null
          : resolve(scheduled.zone!, 'zone');
      final utc = switch (zone?.toUpperCase()) {
        null || '' => false,
        'UTC' || 'Z' || 'GMT' => true,
        _ => invalid(
          'zone "$zone" is not supported: use UTC or leave it out for '
          'local time (Dart has no time zone database)',
        ),
      };
      try {
        return CronTrigger(CronExpression.parse(expression), utc: utc);
      } on FormatException catch (error) {
        invalid(error.message);
      }
    }
    final period = rate ?? delay!;
    if (period == Duration.zero) {
      invalid('${rate != null ? 'fixedRate' : 'fixedDelay'} must be positive');
    }
    return PeriodicTrigger(
      period,
      fixedRate: rate != null,
      initialDelay: initialDelay ?? Duration.zero,
    );
  }

  TaskScheduler _schedulerOf(_ScheduledMethod scheduled) =>
      switch (scheduled.schedulerName) {
        final name? => _beanFactory!.getBean<TaskScheduler>(qualifier: name),
        null => scheduler,
      };

  void _start(_ScheduledMethod scheduled) {
    Object? target;
    final scheduler = _schedulerOf(scheduled);
    ScheduledFunction run = () {
      // Looked up at the first run: the bean as other beans see it (its
      // AOP proxy), which exists only once creation is finished.
      // A proxy that is only the interfaces of the bean is called past
      // when it advises nothing of the method, and refuses the run when
      // it does (`IntrospectedMethod.invoke`).
      target ??= _beanFactory!.getBeanByName(scheduled.beanName);
      final result = scheduled.method.invoke(target!, const []);
      // A returned Future is awaited; other results are ignored.
      return result is Future ? result : null;
    };
    final definition = ScheduledTaskDefinition(
      id: scheduled.id,
      name: scheduled.name,
      beanName: scheduled.beanName,
      methodName: scheduled.method.name,
      trigger: scheduled.trigger,
      scheduler: scheduler,
    );
    // The last decorator innermost, so the first wraps them all.
    for (final decorator in decorators.reversed) {
      run = decorator.decorate(run, definition);
    }
    _tasks.add(switch (scheduler) {
      final ExternallyTriggeredScheduler outside => outside.register(
        run,
        definition,
      ),
      _ => scheduler.schedule(run, scheduled.trigger, name: scheduled.name),
    });
  }

  /// Starts a task for every `@Scheduled` found so far. The context calls
  /// it at the end of its refresh; calling it again does nothing.
  @override
  void start() {
    if (_running) {
      return;
    }
    _running = true;
    _definitions.forEach(_start);
  }

  /// Cancels every task; runs going on finish. The context calls it when
  /// it closes. A later [start] schedules the methods again.
  @override
  void stop() {
    _running = false;
    for (final task in _tasks) {
      task.cancel();
    }
    _tasks.clear();
  }

  @override
  bool get isRunning => _running;

  @override
  bool get isAutoStartup => true;

  /// The last phase, so the tasks start after the other lifecycle beans
  /// and stop before them.
  @override
  int get phase => SmartLifecycle.defaultPhase;

  @override
  void destroy() => stop();

  static String _typeName(Type type) {
    final name = type.toString();
    final generic = name.indexOf('<');
    return generic < 0 ? name : name.substring(0, generic);
  }
}

final class _ScheduledMethod {
  _ScheduledMethod(
    this.name,
    this.id,
    this.beanName,
    this.method,
    this.trigger,
    this.schedulerName,
  );

  final String name;
  // ScheduledTaskDefinition.id.
  final String id;
  final String beanName;
  final IntrospectedMethod<Object> method;
  final Trigger trigger;
  // `@Scheduled(scheduler:)`; null: the default scheduler.
  final String? schedulerName;
}

// `@Scheduled(initialDelay: ...)` alone: one run, [delay] after the start
// (Spring's OneTimeTask).
final class _OneTimeTrigger implements Trigger {
  _OneTimeTrigger(this.delay);

  final Duration delay;

  @override
  DateTime? nextExecution(TriggerContext context) =>
      context.lastScheduledExecution == null ? context.now.add(delay) : null;

  @override
  String toString() => 'OneTimeTrigger(initialDelay: $delay)';
}
