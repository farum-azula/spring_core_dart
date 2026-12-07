// Customizer<HttpSecurity> beans (Spring Security 7's modular
// configuration): applied to every HttpSecurity the starter makes, the
// default chain's too, first, in their order; how a library adds its
// filter to the chains it does not build.
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support.dart';

/// An API key in `X-Api-Key` logs in as `robot`.
final class _ApiKeyFilter implements WebFilter {
  @override
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
    WebFilterChain chain,
  ) {
    if (request.headers['X-Api-Key'] != 'secret') {
      return chain.doFilter(request, response);
    }
    return SecurityContextHolder.runWithContext(
      () => chain.doFilter(request, response),
      SecurityContextImpl()
        ..authentication = UsernamePasswordAuthenticationToken.authenticated(
          'robot',
          null,
          [SimpleGrantedAuthority('ROLE_USER')],
        ),
    );
  }
}

final class _ApiKeyRequest extends SimpleRequestMatcher {
  @override
  bool matches(ServerHttpRequest request) =>
      request.headers['X-Api-Key'] != null;
}

void main() {
  test("a library's filter and CSRF rule in the default chain", () async {
    final seen = <String>[];
    await securityRunner(null, ['spring.security.user.password=pw'])
        .withBean<Customizer<HttpSecurity>>(
          () =>
              (http) => http
                  .addFilterBefore(_ApiKeyFilter(), BasicAuthenticationFilter)
                  .csrf(
                    (csrf) =>
                        csrf.ignoringRequestMatchersOf([_ApiKeyRequest()]),
                  ),
          name: 'apiKeySecurity',
        )
        .withBean<Customizer<HttpSecurity>>(
          () =>
              (http) => seen.add('second customizer'),
          name: 'secondSecurity',
        )
        .runAsync((started) async {
          expect(started.startupFailure, isNull);
          final mvc = MockMvc.of(started.context);
          await mvc
              .perform(
                request(
                  HttpMethod.get,
                  '/api/me',
                  headers: {'X-Api-Key': 'secret'},
                ),
              )
              .andExpect(status: 200);
          await mvc
              .perform(
                request(
                  HttpMethod.post,
                  '/api/data',
                  headers: {'X-Api-Key': 'secret'},
                  body: 'note',
                  contentType: 'text/plain',
                ),
              )
              .andExpect(status: 200);
          await mvc
              .perform(
                request(
                  HttpMethod.get,
                  '/api/me',
                  headers: {'Accept': 'application/json'},
                ),
              )
              .andExpect(status: 401);
          expect(seen, ['second customizer']);
        });
  });
}
