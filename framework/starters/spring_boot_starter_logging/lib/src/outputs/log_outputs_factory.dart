// The outputs of `logging.async.enabled`: a log isolate where
// `Isolate.spawn` exists, the event loop elsewhere.
export 'log_outputs_factory_event_loop.dart'
    if (dart.library.isolate) 'log_outputs_factory_isolate.dart';
