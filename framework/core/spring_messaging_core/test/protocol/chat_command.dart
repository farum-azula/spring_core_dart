import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Maps a method to the chat messages whose header `command` is the
/// destination given.
@BeanMethodAnnotation()
class const ChatCommand(super.destination) extends MessageMapping;
