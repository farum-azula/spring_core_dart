import 'package:spring_messaging_core/spring_messaging_core.dart';

/// The advice of the chat handlers only.
class const ChatControllerAdvice([super.name])
    extends ControllerAdvice
    implements ProtocolAdvice;
