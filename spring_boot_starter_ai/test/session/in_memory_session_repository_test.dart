// The InMemorySessionRepository keeps the contract of every
// SessionRepository.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

import 'session_repository_contract.dart';

void main() {
  group('InMemorySessionRepository', () {
    sessionRepositoryContract(InMemorySessionRepository.new);
  });
}
