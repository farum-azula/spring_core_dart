/// Who a message on screen is from.
enum MessageAuthor {
  /// The person using the app.
  user,

  /// The model.
  model,

  /// The app itself: an error, or what it sent to the model.
  app,
}
