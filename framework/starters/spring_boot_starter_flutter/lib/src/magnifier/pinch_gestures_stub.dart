/// Off the web there are no gesture events of Safari: nothing to listen
/// to, and nothing to stop.
void Function()? listenToPinchGestures({
  required void Function() start,
  required void Function(double factor, double x, double y) change,
  required void Function() end,
}) => null;
