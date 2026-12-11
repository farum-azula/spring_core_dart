import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// A cached method with a SpEL key and condition.
@Service()
class Catalog {
  @Cacheable('titles', key: '#isbn', condition: '#fresh == false')
  String title(String isbn, bool fresh) => 'title of $isbn';
}

/// Secured methods: a role, an argument compared with the user, and one
/// compared with a property of the principal, whose type is `Object`.
@Service()
class Vault {
  @PreAuthorize("hasRole('USER')")
  int open(int box) => box;

  @PreAuthorize('#owner == authentication.name')
  int openOwn(String owner) => 1;

  @PreAuthorize('principal.username == #owner')
  int openByUsername(String owner) => 1;
}

/// The event of the listener with a condition.
class Delivered {
  Delivered(this.weight);

  final int weight;
}

/// The condition of [Dock.onHeavy].
bool isHeavy(Delivered event) => event.weight > 10;

/// A listener that runs only for heavy deliveries.
@Component()
class Dock {
  /// How many heavy deliveries it saw.
  int heavy = 0;

  @EventListener(condition: isHeavy)
  void onHeavy(Delivered event) => heavy++;
}
