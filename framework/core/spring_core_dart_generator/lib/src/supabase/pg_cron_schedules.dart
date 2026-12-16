/// The pg_cron schedule of a `@Scheduled` (the Supabase starter's
/// `spring.supabase.scheduling.mode: pg-cron`), for the build's check of
/// the literal schedules: the same table as the starter's
/// `PgCronSchedule`, which checks the others at the start; a test of the
/// starter holds the two to the same answers. Pure Dart: no analyzer.
library;

/// The pg_cron expression of a `@Scheduled` of [method] (`Class.method`),
/// or the problem that names the method and the fix when pg_cron cannot
/// run it.
({String? expression, String? problem}) pgCronScheduleOf(
  String method, {
  String? cron,
  String? zone,
  Duration? fixedRate,
  Duration? fixedDelay,
  Duration? initialDelay,
}) {
  try {
    return (
      expression: _pgCronExpression(
        cron: cron,
        zone: zone,
        fixedRate: fixedRate,
        fixedDelay: fixedDelay,
        initialDelay: initialDelay,
      ),
      problem: null,
    );
  } on _Problem catch (problem) {
    return (expression: null, problem: _message(method, problem));
  }
}

// The pg_cron schedule of one @Scheduled; throws a _Problem for a form
// pg_cron has no exact equivalent of.
String _pgCronExpression({
  String? cron,
  String? zone,
  Duration? fixedRate,
  Duration? fixedDelay,
  Duration? initialDelay,
}) {
  if (fixedDelay != null) {
    throw const _Problem(
      'fixedDelay counts from the end of each run, which pg_cron does not '
          'know',
      'Use fixedRate or a cron',
    );
  }
  if (initialDelay != null && initialDelay != Duration.zero) {
    if (cron == null && fixedRate == null) {
      throw const _Problem(
        'initialDelay alone (one run after the start) has no pg_cron '
            'counterpart',
        'Run the work from an ApplicationRunner, or give a cron',
      );
    }
    throw const _Problem(
      'initialDelay has no pg_cron counterpart: pg_cron runs at fixed '
          'times, not counted from the start of the application',
      'Leave initialDelay out',
    );
  }
  if (cron != null) {
    return _cronExpression(cron.trim(), zone?.trim() ?? '');
  }
  if (fixedRate != null) {
    return _rateExpression(fixedRate);
  }
  throw const _Problem(
    'it gives neither a cron nor a fixedRate',
    'Give one of them',
  );
}

final class _Problem implements Exception {
  const _Problem(this.problem, this.fix);

  final String problem;
  final String fix;
}

String _message(String method, _Problem problem) =>
    '@Scheduled $method cannot run through pg_cron '
    '(spring.supabase.scheduling.mode: pg-cron): ${problem.problem}. '
    '${problem.fix}';

const _pgCronMacros = {
  '@yearly': '0 0 0 1 1 *',
  '@annually': '0 0 0 1 1 *',
  '@monthly': '0 0 0 1 * *',
  '@weekly': '0 0 0 * * 0',
  '@daily': '0 0 0 * * *',
  '@midnight': '0 0 0 * * *',
  '@hourly': '0 0 * * * *',
};

const _pgCronMonths = {
  'JAN': 1,
  'FEB': 2,
  'MAR': 3,
  'APR': 4,
  'MAY': 5,
  'JUN': 6,
  'JUL': 7,
  'AUG': 8,
  'SEP': 9,
  'OCT': 10,
  'NOV': 11,
  'DEC': 12,
};

const _pgCronDays = {
  'MON': 1,
  'TUE': 2,
  'WED': 3,
  'THU': 4,
  'FRI': 5,
  'SAT': 6,
  'SUN': 7,
};

String _cronExpression(String cron, String zone) {
  if (zone.isNotEmpty &&
      !const {'UTC', 'GMT', 'Z'}.contains(zone.toUpperCase())) {
    throw _Problem(
      'zone "$zone": pg_cron runs every job in UTC (cron.timezone)',
      "Give the times in UTC, with zone: 'UTC' or no zone",
    );
  }
  final expanded = _pgCronMacros[cron.toLowerCase()] ?? cron;
  final fields = expanded.split(RegExp(r'\s+'));
  if (fields.length != 6) {
    throw _Problem(
      'cron "$cron" has ${fields.length} fields, and Spring\'s cron has 6 '
      'fields (second minute hour day-of-month month day-of-week)',
      fields.length == 5
          ? 'Put the second, 0, in front'
          : 'Write it with 6 fields',
    );
  }
  List<bool> values(
    int index,
    String name,
    int min,
    int max, {
    Map<String, int> names = const {},
    bool dayOfWeek = false,
  }) {
    try {
      return _pgCronValues(
        fields[index],
        min,
        max,
        names,
        dayOfWeek: dayOfWeek,
      );
    } on FormatException catch (error) {
      throw _Problem(
        'cron "$cron": the $name field "${fields[index]}": ${error.message}',
        'Correct the expression',
      );
    }
  }

  final seconds = values(0, 'second', 0, 59);
  if (!seconds[0] || seconds.where((set) => set).length != 1) {
    throw _Problem(
      'cron "$cron" runs at seconds other than 0 ("${fields[0]}"), and '
          'pg_cron runs a cron at whole minutes',
      'Use 0 as the second, or fixedRate for a run every 1 to 59 seconds',
    );
  }
  final minutes = values(1, 'minute', 0, 59);
  final hours = values(2, 'hour', 0, 23);
  final months = values(4, 'month', 1, 12, names: _pgCronMonths);
  final dayOfMonth = fields[3].toUpperCase();
  final dayOfWeek = fields[5].toUpperCase();
  final lastDay = dayOfMonth == 'L';
  for (final (field, name, specials) in [
    (dayOfMonth, 'day of month', RegExp('[LW]')),
    (dayOfWeek, 'day of week', RegExp('[L#]')),
  ]) {
    if (field.contains(specials) && !(field == 'L' && name == 'day of month')) {
      final element = field
          .split(',')
          .firstWhere(
            (element) => element.contains(specials),
          );
      throw _Problem(
        'cron "$cron": "$element" in the $name has no pg_cron equivalent',
        r'pg_cron knows L alone in the day of month (its $); run on every '
            'day that may be the one and check the date in the method',
      );
    }
  }
  final days = lastDay ? null : values(3, 'day of month', 1, 31);
  final weekdays = values(
    5,
    'day of week',
    0,
    7,
    names: _pgCronDays,
    dayOfWeek: true,
  );
  // Sunday is 0 in pg_cron's output; Spring's values hold it as 7.
  final week = List<bool>.generate(7, (day) => weekdays[day == 0 ? 7 : day]);
  final daysRestricted = lastDay || !_pgCronAll(days!, 1, 31);
  final weekRestricted = !_pgCronAll(week, 0, 6);
  if (daysRestricted && weekRestricted) {
    throw _Problem(
      'cron "$cron" restricts both the day of month and the day of week: '
          'pg_cron runs on either, Spring only on days that match both',
      'Restrict one of them, and check the other in the method',
    );
  }
  return [
    _pgCronField(minutes, 0, 59),
    _pgCronField(hours, 0, 23),
    if (lastDay) r'$' else _pgCronField(days!, 1, 31),
    _pgCronField(months, 1, 12),
    _pgCronField(week, 0, 6, steps: false),
  ].join(' ');
}

// The values of one field as Spring reads them: `*`, `?` (days), values,
// names, lists, ranges and steps. With [dayOfWeek], `*` is 1-7 (so `*/2`
// is MON, WED, FRI, SUN), 0 is Sunday like 7, and 7 at the start of a
// range is 0.
List<bool> _pgCronValues(
  String field,
  int min,
  int max,
  Map<String, int> names, {
  bool dayOfWeek = false,
}) {
  int value(String text) {
    final number = names[text.toUpperCase()] ?? int.tryParse(text);
    if (number == null) {
      throw FormatException(
        "'$text' is not a number${names.isEmpty ? '' : ' or a name'}",
      );
    }
    if (number < min || number > max) {
      throw FormatException('$number is out of range $min-$max');
    }
    return number;
  }

  final values = List.filled(max + 1, false);
  for (final part in field.split(',')) {
    if (part.isEmpty) {
      throw const FormatException('empty list element');
    }
    var range = part;
    var step = 1;
    final slash = part.indexOf('/');
    if (slash >= 0) {
      range = part.substring(0, slash);
      final parsed = int.tryParse(part.substring(slash + 1));
      if (parsed == null || parsed <= 0) {
        throw FormatException(
          "step '${part.substring(slash + 1)}' must be a positive number",
        );
      }
      step = parsed;
    }
    int from;
    int to;
    if (range == '*' || range == '?') {
      from = dayOfWeek ? 1 : min;
      to = max;
    } else if (range.contains('-')) {
      final bounds = range.split('-');
      if (bounds.length != 2 || bounds[0].isEmpty || bounds[1].isEmpty) {
        throw FormatException("'$range' is not a range");
      }
      from = value(bounds[0]);
      to = value(bounds[1]);
      if (dayOfWeek && from == 7) {
        from = 0;
      }
      if (from > to) {
        throw FormatException("range '$range' goes backwards");
      }
    } else {
      from = value(range);
      to = slash >= 0 ? max : from;
    }
    for (var v = from; v <= to; v += step) {
      values[v] = true;
    }
  }
  if (dayOfWeek && values[0]) {
    values
      ..[0] = false
      ..[7] = true;
  }
  return values;
}

bool _pgCronAll(List<bool> values, int min, int max) {
  for (var v = min; v <= max; v++) {
    if (!values[v]) {
      return false;
    }
  }
  return true;
}

// A field in pg_cron's words: `*`, `*/n` for every n-th value from the
// first (not for the day of week, which pg_cron counts from Sunday and
// Spring from Monday), else values and ranges of three or more.
String _pgCronField(List<bool> values, int min, int max, {bool steps = true}) {
  if (_pgCronAll(values, min, max)) {
    return '*';
  }
  final set = [
    for (var v = min; v <= max; v++)
      if (values[v]) v,
  ];
  if (steps && set.length >= 2 && set.first == min) {
    final step = set[1] - set[0];
    var progression = step > 1;
    for (var i = 0; progression && i < set.length; i++) {
      progression = set[i] == min + i * step;
    }
    if (progression && set.last + step > max) {
      return '*/$step';
    }
  }
  final parts = <String>[];
  for (var i = 0; i < set.length;) {
    var j = i;
    while (j + 1 < set.length && set[j + 1] == set[j] + 1) {
      j++;
    }
    if (j - i >= 2) {
      parts.add('${set[i]}-${set[j]}');
    } else {
      for (var k = i; k <= j; k++) {
        parts.add('${set[k]}');
      }
    }
    i = j + 1;
  }
  return parts.join(',');
}

String _rateExpression(Duration rate) {
  final micros = rate.inMicroseconds;
  if (micros > 0 && micros % Duration.microsecondsPerSecond == 0) {
    final seconds = micros ~/ Duration.microsecondsPerSecond;
    if (seconds <= 59) {
      return '$seconds seconds';
    }
    if (seconds % 60 == 0) {
      final minutes = seconds ~/ 60;
      if (minutes < 60 && 60 % minutes == 0) {
        return minutes == 1 ? '* * * * *' : '*/$minutes * * * *';
      }
      if (minutes % 60 == 0) {
        final hours = minutes ~/ 60;
        if (hours == 24) {
          return '0 0 * * *';
        }
        if (hours < 24 && 24 % hours == 0) {
          return hours == 1 ? '0 * * * *' : '0 */$hours * * *';
        }
      }
    }
  }
  throw _Problem(
    'fixedRate ${_pgCronDuration(rate)} has no pg_cron schedule',
    'Use 1 to 59 seconds, whole minutes that divide an hour (1, 2, 3, 4, 5, '
        '6, 10, 12, 15, 20 or 30), whole hours that divide a day (1, 2, 3, '
        '4, 6, 8, 12 or 24), or a cron',
  );
}

// [duration] in its largest exact unit: 90s, 7m, 5h, 2d, 1500ms.
String _pgCronDuration(Duration duration) {
  final micros = duration.inMicroseconds;
  for (final (unit, size) in const [
    ('d', Duration.microsecondsPerDay),
    ('h', Duration.microsecondsPerHour),
    ('m', Duration.microsecondsPerMinute),
    ('s', Duration.microsecondsPerSecond),
    ('ms', Duration.microsecondsPerMillisecond),
  ]) {
    if (micros != 0 && micros % size == 0) {
      return '${micros ~/ size}$unit';
    }
  }
  return '${micros}us';
}
