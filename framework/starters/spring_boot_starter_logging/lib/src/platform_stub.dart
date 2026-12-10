/// The id of this process, for `${PID}` in log patterns: always `null`
/// on the web, which has no process id.
int? get processId => null;

/// The name of the current isolate, for `%thread`: always `main` on the
/// web.
const String isolateName = 'main';
