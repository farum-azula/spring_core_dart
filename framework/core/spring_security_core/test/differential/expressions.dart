import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// An argument whose properties the expressions read.
@Introspected()
class Item {
  Item(this.name, this.owner, {this.price = 0});

  final String name;
  final String owner;
  final double price;

  @override
  String toString() => 'Item($name, $owner, $price)';
}

/// Cached methods with one form of expression each, which the build
/// compiles; the differential test runs every one compiled and
/// interpreted and compares what the caches saw.
@Service()
@Introspected()
class Keys {
  final String prefix = 'k';

  @Cacheable('keys', key: '#id')
  int plain(int id) => id;

  @Cacheable('keys', key: '#id * 2 + 1 - #id / 2')
  int arithmetic(int id) => id;

  @Cacheable('keys', key: '#total / 2 + #id % 3')
  double mixed(int id, double total) => total;

  @Cacheable('keys', key: '#id * 1000000000')
  int large(int id) => id;

  @Cacheable('keys', key: '#total * #id')
  double product(int id, double total) => total;

  @Cacheable('keys', key: '#total > #id')
  bool compared(int id, double total) => true;

  @Cacheable('keys', key: "'user-' + #name + '-' + #id")
  String concatenated(String name, int id) => name;

  @Cacheable('keys', key: "methodName + ':' + caches[0] + ':' + #p0")
  int rootMembers(int id) => id;

  @Cacheable('keys', key: '#root.methodName + #root.args[0]')
  int rootArguments(int id) => id;

  @Cacheable('keys', key: 'target.prefix + #id')
  int targetMember(int id) => id;

  @Cacheable('keys', key: '#item.name + #item.price')
  String itemMembers(Item item) => item.name;

  @Cacheable('keys', key: "#item?.name ?: 'none'")
  String nullSafe(Item? item) => '$item';

  @Cacheable('keys', key: "#name ?: 'anonymous'")
  String elvis(String? name) => '$name';

  @Cacheable('keys', key: "#id > 10 ? 'big' : (#id < 0 ? 'negative' : 'small')")
  int ternary(int id) => id;

  @Cacheable('keys', key: '#tags[1]')
  int listIndex(List<String> tags) => tags.length;

  @Cacheable('keys', key: "#scores['a']")
  int mapIndex(Map<String, int> scores) => scores.length;

  @Cacheable('keys', key: '#name.toUpperCase() + #name.length()')
  String stringMethods(String name) => name;

  @Cacheable('keys', key: '#name.substring(1, 3)')
  String substring(String name) => name;

  @Cacheable('keys', key: '-#id')
  int negated(int id) => id;

  @Cacheable('keys', key: '#flag and #id ge 2 or #id == 0')
  int logic(bool flag, int id) => id;

  @Cacheable('keys', key: "#name > 'm'")
  String ordered(String name) => name;

  @Cacheable('keys', key: '#id == 1.0')
  int numberEquality(int id) => id;

  @Cacheable('keys', key: '#a0 + #p1')
  int positional(int first, int second) => first;

  @Cacheable('keys', key: '#id / 0')
  int divisionByZero(int id) => id;

  @Cacheable('keys', key: '#id', condition: '#id != 3 and #id < 100')
  int conditional(int id) => id;

  @Cacheable('keys', key: '#name', condition: "#name matches '[a-z]+'")
  String matching(String name) => name;

  @Cacheable('keys', key: '#id', unless: '#result == null')
  String? unlessNull(int id) => id.isEven ? null : 'value $id';

  @Cacheable('keys', key: '#id', unless: '#result.length() > 3')
  String unlessLength(int id) => 'x' * id;

  @CachePut(
    'keys',
    key: "'put-' + #id",
    condition: '#id > 0',
    unless: "#result == 'skip'",
  )
  String put(int id) => id == 2 ? 'skip' : 'value $id';

  @CacheEvict('keys', key: "'put-' + #id", condition: '#id % 2 == 0')
  void evict(int id) {}
}

/// Secured methods with one form of expression each, which the build
/// compiles; the differential test evaluates every one compiled and
/// interpreted, for several users and arguments.
@Service()
class Guards {
  @PreAuthorize("hasRole('USER')")
  void role() {}

  @PreAuthorize("hasRole('ROLE_ADMIN') or hasAuthority('SCOPE_read')")
  void roleOrAuthority() {}

  @PreAuthorize('isAuthenticated() and !isAnonymous()')
  void authenticated() {}

  @PreAuthorize('isFullyAuthenticated() or isRememberMe()')
  void fully() {}

  @PreAuthorize('#owner == authentication.name')
  void owner(String owner) {}

  @PreAuthorize("#owner == authentication?.name or hasRole('ADMIN')")
  void ownerOrAdmin(String? owner) {}

  @PreAuthorize("hasRole('USER') and #amount < 100 and #amount % 2 == 0")
  void amount(int amount) {}

  @PreAuthorize('(#ratio > 0.5) == #flag')
  void ratio(double ratio, bool flag) {}

  @PreAuthorize('#item.owner == authentication.name and #item.price <= 10.5')
  void item(Item item) {}

  @PreAuthorize('#item?.owner == authentication?.name')
  void nullableItem(Item? item) {}

  @PreAuthorize("authentication.name matches '[a-c]+'")
  void matching() {}

  @PreAuthorize("#name.startsWith('a') and #name.length() > 2")
  void name(String name) {}

  @PreAuthorize('principal.username == #owner')
  void principalName(String owner) {}

  @PreAuthorize('principal?.username == #owner')
  void nullablePrincipalName(String? owner) {}

  @PostAuthorize('returnObject == #owner')
  String echo(String owner) => owner;

  @PostAuthorize('returnObject.owner == authentication.name')
  Item find(String owner) => Item('book', owner);

  @PostAuthorize('returnObject != null and returnObject.length() > 2')
  String? maybe(String? value) => value;

  @PostFilter('filterObject.owner == authentication.name')
  List<Item> items() => [Item('a', 'ada'), Item('b', 'bob')];

  @PreFilter('filterObject.price > 1.0')
  void keep(List<Item> items) {}
}

/// Cached methods whose keys read the current user through Spring
/// Security's `EvaluationContextExtension`: names the build leaves to the
/// interpreter, as an extension gives them.
@Service()
class UserKeys {
  int loads = 0;

  @Cacheable('notes', key: 'authentication?.name')
  String mine() => 'notes ${++loads}';

  @Cacheable(
    'visible',
    key: "hasRole('ADMIN') ? 'admin' : authentication?.name",
  )
  String visible() => 'visible ${++loads}';
}
