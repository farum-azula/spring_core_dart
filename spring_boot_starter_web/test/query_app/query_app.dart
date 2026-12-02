// The controllers of the QUERY tests (RFC 10008, Spring Framework 7.1's
// HttpMethod.QUERY): written by the generator into
// spring_gen/query_app/query_app.spring.dart.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../spring_gen/query_app/query_app.spring.dart';

@ComponentScan()
final BeanModule queryTestBeans = $queryTestBeans;

@RestController()
@RequestMapping('/query')
class QueryController {
  // QUERY with a JSON body: a safe, idempotent read whose query is the
  // body.
  @RequestMapping.of(
    path: '/books',
    method: HttpMethod.query,
    consumes: MediaType.applicationJson,
  )
  Map<String, Object?> books(@RequestBody() Map<String, Object?> query) => {
    'title': query['title'],
  };

  // QUERY with form fields, read as request parameters.
  @RequestMapping.of(path: '/form', method: HttpMethod.query)
  String form(@RequestParam('q') String q) => 'q=$q';

  // The same path as GET: a HEAD is the GET's.
  @GetMapping('/form')
  String formByGet() => 'get';
}
