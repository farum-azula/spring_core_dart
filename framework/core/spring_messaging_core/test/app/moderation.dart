/// What `ModerationController` does: all a proxy of the controller can
/// be, since its class is final.
abstract interface class Moderation() {
  String pending();

  String remove(int id);
}
