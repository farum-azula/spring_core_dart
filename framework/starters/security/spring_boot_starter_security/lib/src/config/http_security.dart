import 'dart:async';

import 'package:spring_boot_starter_oauth2_client/spring_boot_starter_oauth2_client.dart';
import 'package:spring_boot_starter_security/src/jwt/bearer.dart';
import 'package:spring_boot_starter_security/src/jwt/dpop.dart';
import 'package:spring_boot_starter_security/src/jwt/jwt_decoder.dart';
import 'package:spring_boot_starter_security/src/oauth2/authorization_request_redirect.dart';
import 'package:spring_boot_starter_security/src/oauth2/authorized_client_repository.dart';
import 'package:spring_boot_starter_security/src/oauth2/login.dart';
import 'package:spring_boot_starter_security/src/oauth2/oidc_id_token_decoder_factory.dart';
import 'package:spring_boot_starter_security/src/web/access.dart';
import 'package:spring_boot_starter_security/src/web/authentication.dart';
import 'package:spring_boot_starter_security/src/web/cookie_signer.dart';
import 'package:spring_boot_starter_security/src/web/csrf.dart';
import 'package:spring_boot_starter_security/src/web/entry_points.dart';
import 'package:spring_boot_starter_security/src/web/filter_chain.dart';
import 'package:spring_boot_starter_security/src/web/headers.dart';
import 'package:spring_boot_starter_security/src/web/request_cache.dart';
import 'package:spring_boot_starter_security/src/web/request_matcher.dart';
import 'package:spring_boot_starter_security/src/web/session_registry.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

const _log = SpringLog('spring.security.config');

/// A function that configures one part of [HttpSecurity]; each part's
/// method takes one, such as `csrf((c) => c.disable())`.
///
/// Spring (Java): `Customizer`, the same lambda style.
typedef Customizer<T> = void Function(T configurer);

/// Whether a chain keeps logins in the HTTP session.
///
/// Browser applications log in once and stay logged in through the
/// session cookie ([ifRequired]). APIs whose clients send credentials or
/// a token with every request should use no session at all
/// ([stateless]): no cookie, nothing kept on the server.
///
/// Spring (Java): `SessionCreationPolicy` (here without `always` and
/// `never`).
enum SessionCreationPolicy {
  /// A session is created when needed, for example at a form login, and
  /// keeps the user logged in; the default.
  ifRequired,

  /// Security never uses a session: the user is kept for the current
  /// request only, no page is saved for after a login, and there is no
  /// session fixation handling. For APIs with Basic or bearer tokens.
  stateless,
}

/// The positions of the built-in filters in a chain, in the order they
/// run; [HttpSecurity.addFilterBefore], [HttpSecurity.addFilterAfter] and
/// [HttpSecurity.addFilterAt] place your filters relative to them.
///
/// A lower number runs first: the security context is loaded, headers and
/// CORS come next, then CSRF, logout and the login methods, then the
/// anonymous user, the error translation and finally the access rules.
///
/// Spring (Java): `FilterOrderRegistration`.
abstract final class SecurityFilterOrder {
  /// [SecurityContextHolderFilter]: loads the stored user.
  static const securityContextHolder = 100;

  /// [HeaderWriterFilter]: the security headers.
  static const headerWriter = 200;

  /// [CorsFilter]: answers CORS pre-flights.
  static const cors = 300;

  /// [CsrfFilter]: refuses state-changing requests without a token.
  static const csrf = 400;

  /// [LogoutFilter]: `POST /logout`.
  static const logout = 500;

  /// [OAuth2AuthorizationRequestRedirectFilter]: the start of an OAuth 2.0
  /// login, `/oauth2/authorization/{registrationId}`.
  static const oauth2AuthorizationRequestRedirect = 520;

  /// [OAuth2LoginAuthenticationFilter]: the provider's callback,
  /// `/login/oauth2/code/{registrationId}`.
  static const oauth2Login = 560;

  /// [UsernamePasswordAuthenticationFilter]: the form login.
  static const formLogin = 600;

  /// [DefaultLoginPageGeneratingFilter]: the generated login page.
  static const loginPage = 700;

  /// [DefaultLogoutPageGeneratingFilter]: the logout confirmation page.
  static const logoutPage = 800;

  /// [DPoPAuthenticationFilter]: DPoP-bound tokens, just before the
  /// bearer tokens.
  static const dPoP = 890;

  /// [BearerTokenAuthenticationFilter]: bearer-token logins.
  static const bearerToken = 900;

  /// [BasicAuthenticationFilter]: HTTP Basic logins.
  static const basic = 1000;

  /// [SecurityContextHolderAwareRequestFilter]: `request.principal`.
  static const servletApi = 1100;

  /// [AnonymousAuthenticationFilter]: the anonymous user.
  static const anonymous = 1200;

  /// [ExceptionTranslationFilter]: turns security errors into 401 or
  /// 403.
  static const exceptionTranslation = 1300;

  /// [AuthorizationFilter]: the access rules, last.
  static const authorization = 1400;

  /// The position of the built-in filter class [type], or `null` for any
  /// other class, subclasses of built-in filters included.
  // The exact type: a subclass of a built-in filter is not that filter.
  // ignore: switch_on_type
  static int? of(Type type) => switch (type) {
    const (SecurityContextHolderFilter) => securityContextHolder,
    const (HeaderWriterFilter) => headerWriter,
    const (CorsFilter) => cors,
    const (CsrfFilter) => csrf,
    const (LogoutFilter) => logout,
    const (OAuth2AuthorizationRequestRedirectFilter) =>
      oauth2AuthorizationRequestRedirect,
    const (OAuth2LoginAuthenticationFilter) => oauth2Login,
    const (UsernamePasswordAuthenticationFilter) => formLogin,
    const (DefaultLoginPageGeneratingFilter) => loginPage,
    const (DefaultLogoutPageGeneratingFilter) => logoutPage,
    const (DPoPAuthenticationFilter) => dPoP,
    const (BearerTokenAuthenticationFilter) => bearerToken,
    const (BasicAuthenticationFilter) => basic,
    const (SecurityContextHolderAwareRequestFilter) => servletApi,
    const (AnonymousAuthenticationFilter) => anonymous,
    const (ExceptionTranslationFilter) => exceptionTranslation,
    const (AuthorizationFilter) => authorization,
    _ => null,
  };
}

/// The builder of a [SecurityFilterChain]: you say which requests need
/// which login and which rights, and [build] turns that into the filters.
///
/// Declare a `SecurityFilterChain` bean method that takes an
/// `HttpSecurity`; each such method gets a fresh one. Declaring one
/// replaces the starter's default chain.
///
/// ```dart
/// @Configuration()
/// class SecurityConfig {
///   @Bean()
///   SecurityFilterChain api(HttpSecurity http) => http
///       .authorizeHttpRequests((auth) => auth
///           .requestMatchers('/api/admin/**').hasRole('ADMIN')
///           // Anyone may read the catalogue.
///           .requestMatchersFor(HttpMethod.get, ['/api/books/**'])
///           .permitAll()
///           .anyRequest().authenticated())
///       .httpBasic()
///       .build();
/// }
/// ```
///
/// On by default, as in Spring: CSRF protection, security headers, the
/// user kept in the session, the page saved for after a login, anonymous
/// users, logout at `POST /logout` and the translation of security errors
/// into 401 and 403; here CORS with the router's configuration too. Login
/// methods (`httpBasic`, `formLogin`, `oauth2ResourceServer`) and the
/// access rules (`authorizeHttpRequests`) are added by calling them.
/// Without `authorizeHttpRequests` the chain lets every request through
/// (a warning is logged); with it, a request no rule matches is denied.
///
/// Spring (Java):
/// ```java
/// @Bean
/// SecurityFilterChain api(HttpSecurity http) throws Exception {
///   return http
///       .authorizeHttpRequests(auth -> auth
///           .requestMatchers("/api/admin/**").hasRole("ADMIN")
///           .requestMatchers(HttpMethod.GET, "/api/books/**").permitAll()
///           .anyRequest().authenticated())
///       .httpBasic(Customizer.withDefaults())
///       .build();
/// }
/// ```
final class HttpSecurity {
  /// A builder taking the application's optional beans from
  /// [beanFactory]; [contextPath] is `server.context-path`;
  /// [maximumSessions] and [maxSessionsPreventsLogin] are the defaults of
  /// [SessionManagementConfigurer.maximumSessions] and
  /// [SessionManagementConfigurer.maxSessionsPreventsLogin] (the
  /// `spring.security.session.*` properties).
  ///
  /// The starter creates it for each `SecurityFilterChain` bean method;
  /// create one yourself only in tests.
  HttpSecurity(
    this.beanFactory, {
    this.contextPath = '',
    int maximumSessions = SessionManagementConfigurer.defaultMaximumSessions,
    bool maxSessionsPreventsLogin = false,
  }) {
    _session
      ..maximumSessions(maximumSessions)
      ..maxSessionsPreventsLogin(maxSessionsPreventsLogin);
  }

  /// Where the optional beans come from: users, password encoder, JWT
  /// decoder, CORS configuration, role hierarchy, event publishers. A type
  /// with no bean, or with more than one, counts as absent.
  final BeanFactory? beanFactory;

  /// The application's context path, put in front of the redirects to the
  /// login page and after login or logout; `''` for none.
  final String contextPath;

  RequestMatcher _securityMatcher = AnyRequestMatcher.instance;
  AuthorizeHttpRequestsConfigurer? _authorize;
  final _mechanisms = <Object>[]; // in call order
  final _csrf = CsrfConfigurer._();
  final _cors = CorsConfigurer._();
  final _headers = HeadersConfigurer._();
  final _session = SessionManagementConfigurer._();
  final _exceptions = ExceptionHandlingConfigurer._();
  final _anonymous = AnonymousConfigurer._();
  final _logout = LogoutConfigurer._();
  final _requestCache = RequestCacheConfigurer._();
  final _context = SecurityContextConfigurer._();
  final _added = <(WebFilter, num)>[];
  AuthenticationManager? _authenticationManager;
  UserDetailsService? _userDetailsService;
  bool _built = false;

  // The application's bean, or null when there is none or more than one; a
  // bean that fails to be created fails the chain (and the startup), like
  // Spring, instead of being replaced by a default.
  T? _bean<T extends Object>() =>
      beanFactory?.getBeanProvider<T>().getIfUnique();

  // Signs the cookies kept instead of a session: the application's bean
  // (made from spring.security.cookie.secret), else the process's key.
  late final CookieSigner _cookieSigner =
      _bean<CookieSigner>() ?? CookieSigner.shared;

  String get _cookiePath => contextPath.isEmpty ? '/' : contextPath;

  // Where the CorsFilter takes its rules: the source given; else the
  // dispatcher's rules (Spring's HandlerMappingIntrospector), which are
  // those of the corsConfigurationSource bean alone where it has some, as
  // Spring Security applies that bean; without the web starter's router,
  // the bean. The dispatcher runs this chain, so it is looked up at the
  // first request.
  FutureOr<CorsConfiguration?> Function(ServerHttpRequest)
  _corsConfigurationFor() {
    if (_cors._source case final source?) {
      return source.getCorsConfiguration;
    }
    final bean = _corsConfigurationSourceBean();
    final router = _bean<RequestMappingHandlerMapping>();
    if (router == null) {
      return bean?.getCorsConfiguration ?? (_) => null;
    }
    final factory = beanFactory;
    DispatcherHandler? dispatcher;
    var looked = false;
    return (request) {
      if (!looked) {
        looked = true;
        dispatcher = factory
            ?.getBeanProvider<DispatcherHandler>()
            .getIfUnique();
      }
      return dispatcher?.corsConfigurationFor(request) ??
          router.corsConfigurationFor(request);
    };
  }

  // Spring Security's CorsConfigurer: the bean named corsConfigurationSource
  // (CORS_CONFIGURATION_SOURCE_BEAN_NAME), whatever other beans of the type
  // exist; a bean of that name of another type fails, as there. A null
  // bean counts as none.
  CorsConfigurationSource? _corsConfigurationSourceBean() {
    const name = 'corsConfigurationSource';
    final factory = beanFactory;
    if (factory == null || !factory.containsBean(name)) {
      return null;
    }
    return switch (factory.getBeanByName(name)) {
      final CorsConfigurationSource source => source,
      NullBean() => null,
      final other => throw BeanNotOfRequiredTypeException(
        name,
        CorsConfigurationSource,
        other.runtimeType,
      ),
    };
  }

  List<T> _beans<T extends Object>() {
    final factory = beanFactory;
    return factory == null
        ? const []
        : factory.getBeanProvider<T>().orderedList();
  }

  /// Makes this chain handle only requests whose path matches [pattern]
  /// or one of the other patterns, router path patterns such as
  /// `/api/**`.
  ///
  /// Use it when the application has several chains, for example one for
  /// the API and one for the pages; order the beans with `@Order` so the
  /// chain without a security matcher comes last. Without it, the chain
  /// handles every request.
  HttpSecurity securityMatcher(
    String pattern, [
    String? pattern2,
    String? pattern3,
    String? pattern4,
  ]) {
    final patterns = [pattern, ?pattern2, ?pattern3, ?pattern4];
    _securityMatcher = patterns.length == 1
        ? PathPatternRequestMatcher(pattern)
        : OrRequestMatcher([
            for (final p in patterns) PathPatternRequestMatcher(p),
          ]);
    return this;
  }

  /// Makes this chain handle only requests [matcher] matches, for a test
  /// that is not a path pattern.
  HttpSecurity securityMatcherOf(RequestMatcher matcher) {
    _securityMatcher = matcher;
    return this;
  }

  /// Sets the access rules: which requests need which rights.
  ///
  /// The rules are tried in order and the first that matches decides, so
  /// put specific paths before general ones and end with `anyRequest()`.
  /// A request no rule matches is denied. [build] throws a [StateError]
  /// when [customizer] adds no rule.
  ///
  /// ```dart
  /// http.authorizeHttpRequests((auth) => auth
  ///     .requestMatchers('/', '/login', '/assets/**').permitAll()
  ///     .requestMatchers('/admin/**').hasRole('ADMIN')
  ///     .anyRequest().authenticated());
  /// ```
  HttpSecurity authorizeHttpRequests(
    Customizer<AuthorizeHttpRequestsConfigurer> customizer,
  ) {
    customizer(_authorize ??= AuthorizeHttpRequestsConfigurer._(this));
    return this;
  }

  /// Accepts HTTP Basic logins: the client sends its username and password
  /// in an `Authorization: Basic` header with every request.
  ///
  /// Programs that are not logged in get a 401 with a
  /// `WWW-Authenticate: Basic` challenge; scripts (`X-Requested-With:
  /// XMLHttpRequest`) get a plain 401, so no browser dialog appears. The
  /// passwords are checked against the application's users; [build] throws
  /// a [StateError] when there are none. Use it over HTTPS only.
  HttpSecurity httpBasic([Customizer<HttpBasicConfigurer>? customizer]) {
    final configurer =
        _mechanisms.whereType<HttpBasicConfigurer>().firstOrNull ??
        (HttpBasicConfigurer._()..let(_mechanisms.add));
    customizer?.call(configurer);
    return this;
  }

  /// Accepts logins through an HTML form: a login page, a `POST /login`
  /// that checks the password, and a session that keeps the user logged
  /// in.
  ///
  /// The page is generated unless [FormLoginConfigurer.loginPage] names
  /// yours. Browsers asking for a protected page are redirected to it, and
  /// come back to the page after the login. [build] throws a [StateError]
  /// when the application has no users.
  HttpSecurity formLogin([Customizer<FormLoginConfigurer>? customizer]) {
    final configurer =
        _mechanisms.whereType<FormLoginConfigurer>().firstOrNull ??
        (FormLoginConfigurer._()..let(_mechanisms.add));
    customizer?.call(configurer);
    return this;
  }

  /// Accepts `Authorization: Bearer` tokens, JWTs issued by an identity
  /// provider (Keycloak, Auth0, ...): the API is an OAuth 2.0 resource
  /// server.
  ///
  /// [customizer] must call `jwt()`; [build] throws a [StateError]
  /// otherwise, and when there is no `JwtDecoder`. Scopes become
  /// `SCOPE_x` authorities. Usually with a `stateless` session policy.
  ///
  /// DPoP-bound tokens (RFC 9449, `Authorization: DPoP <token>` with a
  /// `DPoP` proof header) are accepted only when [customizer] calls
  /// `dPoP()` too, as in Spring Security 7.1 and later: the same checks
  /// plus the proof's ([DPoPAuthenticationProvider]). Without it a
  /// `DPoP` request is answered as one without a token. A DPoP-bound
  /// token sent as `Bearer` is refused either way (RFC 9449 §7.2).
  ///
  /// Requests that carry a token in the header (`Authorization: Bearer`,
  /// or, with `dPoP()`, `DPoP` with a `DPoP` proof) need no CSRF token: a
  /// browser never adds these headers by itself, and the token logs the
  /// request in or it is refused (Spring's `registerDefaultCsrfOverride`;
  /// Spring exempts `Bearer` tokens only, so its CSRF check refuses a
  /// `POST` with a DPoP token). A token in the `access_token` query
  /// parameter never exempts a request, and the chain's logout and login
  /// URLs keep their CSRF check even with a token header (Spring exempts
  /// them): their filters act on the browser's session before any token
  /// is looked at.
  ///
  /// ```dart
  /// http.oauth2ResourceServer((s) => s.jwt());
  /// // DPoP-bound tokens too, with the default proof checks:
  /// http.oauth2ResourceServer((s) => s.jwt().dPoP());
  /// ```
  HttpSecurity oauth2ResourceServer(
    Customizer<OAuth2ResourceServerConfigurer> customizer,
  ) {
    final configurer =
        _mechanisms.whereType<OAuth2ResourceServerConfigurer>().firstOrNull ??
        (OAuth2ResourceServerConfigurer._()..let(_mechanisms.add));
    customizer(configurer);
    return this;
  }

  /// Logs browsers in with an OAuth 2.0 or OpenID Connect provider
  /// (Keycloak, Google, GitHub, Auth0, ...): single sign-on, the server
  /// being the client of the authorization code flow.
  ///
  /// A browser that must log in goes to the login page, which lists the
  /// registrations of `spring.security.oauth2.client.registration.*`
  /// (with exactly one, and no form login, it goes straight to the
  /// provider). `/oauth2/authorization/{registrationId}` sends it to the
  /// provider with a fresh `state`, PKCE and `nonce`, kept in the
  /// session; the provider sends it back to
  /// `/login/oauth2/code/{registrationId}`, where the code is exchanged,
  /// the ID token checked (its signature with the provider's keys), the
  /// user loaded, the session given a new id, and the browser sent to the
  /// page it wanted (or the default success URL). The tokens stay on the
  /// server: the browser only has the session cookie, which is what a
  /// Flutter web app needs (the server as its backend-for-frontend).
  ///
  /// A registration with `response-mode=form_post` (Sign in with Apple's)
  /// gets the response as a form the provider's page posts to the
  /// callback: that `POST`, and only it, is exempt from CSRF protection
  /// (the session-bound `state` protects it), and it reaches the session
  /// only with a `SameSite=None; Secure` session cookie.
  ///
  /// [build] throws a [StateError] when there is no
  /// `ClientRegistrationRepository` (no registration).
  ///
  /// ```dart
  /// http
  ///     .authorizeHttpRequests((auth) => auth.anyRequest().authenticated())
  ///     .oauth2Login((login) => login.defaultSuccessUrl('/home'));
  /// ```
  HttpSecurity oauth2Login([Customizer<OAuth2LoginConfigurer>? customizer]) {
    final configurer =
        _mechanisms.whereType<OAuth2LoginConfigurer>().firstOrNull ??
        (OAuth2LoginConfigurer._()..let(_mechanisms.add));
    customizer?.call(configurer);
    return this;
  }

  /// Configures CSRF protection, which is on by default.
  ///
  /// Turn it off only for chains whose clients authenticate with headers
  /// (Basic, bearer tokens), never with cookies:
  /// `csrf((c) => c.disable())`.
  HttpSecurity csrf(Customizer<CsrfConfigurer> customizer) {
    customizer(_csrf);
    return this;
  }

  /// Configures CORS, which is on by default with the router's rules:
  /// those of the `CorsConfigurationSource` bean named
  /// `corsConfigurationSource` where it has some (alone, as Spring
  /// Security applies that bean; beans of the type with other names are
  /// ignored), else the `WebMvcConfigurer` mappings and `@CrossOrigin` of
  /// the handler the request goes to. A request another handler mapping
  /// takes, such as a WebSocket handshake, gets only the bean's rules.
  HttpSecurity cors([Customizer<CorsConfigurer>? customizer]) {
    customizer?.call(_cors);
    return this;
  }

  /// Configures the security headers, which are on by default:
  /// `X-Content-Type-Options`, `X-XSS-Protection: 0`, no caching,
  /// `Strict-Transport-Security` on HTTPS, and `X-Frame-Options: DENY`.
  HttpSecurity headers(Customizer<HeadersConfigurer> customizer) {
    customizer(_headers);
    return this;
  }

  /// Configures how logins use the session: the creation policy, the
  /// session fixation protection and the most sessions per user.
  HttpSecurity sessionManagement(
    Customizer<SessionManagementConfigurer> customizer,
  ) {
    customizer(_session);
    return this;
  }

  /// Configures what clients get when they must log in first (the entry
  /// point) and when they are denied (the access denied handler), for
  /// every request of the chain.
  HttpSecurity exceptionHandling(
    Customizer<ExceptionHandlingConfigurer> customizer,
  ) {
    customizer(_exceptions);
    return this;
  }

  /// Configures anonymous users, which are on by default: a request
  /// without a login gets the `anonymousUser`.
  HttpSecurity anonymous(Customizer<AnonymousConfigurer> customizer) {
    customizer(_anonymous);
    return this;
  }

  /// Configures the logout, which is on by default at `POST /logout`.
  HttpSecurity logout(Customizer<LogoutConfigurer> customizer) {
    customizer(_logout);
    return this;
  }

  /// Configures where the page wanted before a login is saved: in the
  /// session by default, nowhere with a `stateless` policy.
  HttpSecurity requestCache(Customizer<RequestCacheConfigurer> customizer) {
    customizer(_requestCache);
    return this;
  }

  /// Configures where the logged-in user is kept between requests: the
  /// request and the session by default, the request only with a
  /// `stateless` policy.
  HttpSecurity securityContext(
    Customizer<SecurityContextConfigurer> customizer,
  ) {
    customizer(_context);
    return this;
  }

  /// Makes the chain's Basic and form logins check credentials with
  /// [manager], instead of the one built from the application's beans.
  HttpSecurity authenticationManager(AuthenticationManager manager) {
    _authenticationManager = manager;
    return this;
  }

  /// Makes the chain's Basic and form logins check passwords against
  /// [service], instead of the application's user beans; the
  /// `PasswordEncoder` bean (or the delegating encoder) checks them, and
  /// old hashes are not upgraded.
  HttpSecurity userDetailsService(UserDetailsService service) {
    _userDetailsService = service;
    return this;
  }

  /// Adds [filter] to the chain right before the built-in filter class
  /// [before], such as `BasicAuthenticationFilter`.
  ///
  /// Throws an [ArgumentError] when [before] is not a built-in filter
  /// class.
  ///
  /// ```dart
  /// // An API-key login, tried before Basic.
  /// http.addFilterBefore(ApiKeyFilter(manager), BasicAuthenticationFilter);
  /// ```
  HttpSecurity addFilterBefore(WebFilter filter, Type before) =>
      _addAt(filter, _orderOf(before) - 0.5);

  /// Adds [filter] to the chain right after the built-in filter class
  /// [after].
  ///
  /// Throws an [ArgumentError] when [after] is not a built-in filter
  /// class.
  HttpSecurity addFilterAfter(WebFilter filter, Type after) =>
      _addAt(filter, _orderOf(after) + 0.5);

  /// Adds [filter] at the position of the built-in filter class [at],
  /// right after it; the built-in filter stays.
  ///
  /// Throws an [ArgumentError] when [at] is not a built-in filter class.
  HttpSecurity addFilterAt(WebFilter filter, Type at) =>
      _addAt(filter, _orderOf(at) + 0.1);

  int _orderOf(Type type) =>
      SecurityFilterOrder.of(type) ??
      (throw ArgumentError('$type is not a built-in security filter'));

  HttpSecurity _addAt(WebFilter filter, num order) {
    _added.add((filter, order));
    return this;
  }

  /// Builds the chain from everything configured so far.
  ///
  /// Call it once, at the end of the bean method; a second call throws a
  /// [StateError]. It also throws a [StateError] when a login method has
  /// no way to check credentials, when the resource server has no
  /// `jwt()` or no decoder, and when `authorizeHttpRequests` added no
  /// rule.
  SecurityFilterChain build() {
    if (_built) {
      throw StateError('This HttpSecurity has already been built');
    }
    _built = true;
    final stateless = _session._policy == SessionCreationPolicy.stateless;
    final repository =
        _context._repository ??
        (stateless
            ? const RequestAttributeSecurityContextRepository()
            : DelegatingSecurityContextRepository(const [
                RequestAttributeSecurityContextRepository(),
                HttpSessionSecurityContextRepository(),
              ]));
    // Nothing of the chain makes a session before a login: the page to
    // come back to and the CSRF token are cookies.
    final requestCache =
        _requestCache._cache ??
        (stateless
            ? const NullRequestCache()
            : CookieRequestCache(
                signer: _cookieSigner,
                cookiePath: _cookiePath,
              ));
    final eventPublisher = _bean<ApplicationEventPublisher>();
    final csrfRepository =
        _csrf._repository ??
        CookieCsrfTokenRepository(cookiePath: _cookiePath, sameSite: 'Lax');
    // The most sessions per user, counted in the registry over the
    // session repository (none without the web starter's repository).
    final repositoryBean = _bean<HttpSessionRepository>();
    final registry = stateless || _session._maximumSessions < 0
        ? null
        : _session._registry ??
              _bean<SessionRegistry>() ??
              (repositoryBean == null
                  ? null
                  : SessionRegistryImpl.of(repositoryBean));
    final sessionStrategy = CompositeSessionAuthenticationStrategy([
      if (registry != null)
        ConcurrentSessionControlAuthenticationStrategy(
          registry,
          maximumSessions: _session._maximumSessions,
          exceptionIfMaximumExceeded: _session._preventsLogin,
        ),
      if (!stateless && _session._fixation)
        const ChangeSessionIdAuthenticationStrategy(),
      if (registry != null) RegisterSessionAuthenticationStrategy(registry),
      if (_csrf._enabled) CsrfAuthenticationStrategy(csrfRepository),
    ]);

    final filters = <(WebFilter, num)>[
      (
        SecurityContextHolderFilter(repository),
        SecurityFilterOrder.securityContextHolder,
      ),
    ];
    if (_headers._enabled) {
      filters.add((
        HeaderWriterFilter(_headers._writers()),
        SecurityFilterOrder.headerWriter,
      ));
    }
    if (_cors._enabled) {
      filters.add((
        CorsFilter(_corsConfigurationFor()),
        SecurityFilterOrder.cors,
      ));
    }
    final accessDenied = <(RequestMatcher, AccessDeniedHandler)>[];
    if (_csrf._enabled) {
      // The provider's form post (response_mode=form_post) comes from its
      // site without a CSRF token: the callback's state, bound to the
      // browser by its signed cookie, protects it (RFC 6749 §10.12). Only
      // POSTs to the callback path, and the callback refuses a POST for a
      // login that did not ask for one.
      final oauth2Callback = _mechanisms
          .whereType<OAuth2LoginConfigurer>()
          .firstOrNull
          ?._redirection
          ._baseUri;
      // Requests with a token in a header: a browser never sends one by
      // itself, and a page of another origin can set Authorization or
      // DPoP only where CORS lets its origin send them with credentials
      // (and then read the CSRF token anyway); the token filters log such
      // a request in or refuse it. Spring's
      // OAuth2ResourceServerConfigurer.registerDefaultCsrfOverride, for
      // DPoP too (when the chain accepts it), with two limits. Only the
      // header counts, never the access_token query parameter: any page
      // can post a form to a URL that carries one. And the chain's logout
      // and login URLs keep their check: their filters act on the session
      // before the token filters run, so there the token would decide
      // nothing.
      final resourceServer = _mechanisms
          .whereType<OAuth2ResourceServerConfigurer>()
          .firstOrNull;
      final form = _mechanisms.whereType<FormLoginConfigurer>().firstOrNull;
      final sessionEndpoints = <RequestMatcher>[
        if (_logout._enabled)
          PathPatternRequestMatcher(_logout._url, method: HttpMethod.post),
        if (form != null)
          PathPatternRequestMatcher(
            form._processingUrl ?? form._loginPage ?? '/login',
            method: HttpMethod.post,
          ),
      ];
      final ignoring = [
        ..._csrf._ignoring,
        if (oauth2Callback != null)
          PathPatternRequestMatcher(oauth2Callback, method: HttpMethod.post),
        if (resourceServer != null)
          AndRequestMatcher([
            OrRequestMatcher([
              _BearerTokenRequestMatcher(
                DefaultBearerTokenResolver(
                  bearerTokenHeaderName:
                      resourceServer._resolver.bearerTokenHeaderName,
                ),
              ),
              if (resourceServer._dPoP != null) const _DPoPRequestMatcher(),
            ]),
            if (sessionEndpoints.isNotEmpty)
              NegatedRequestMatcher(OrRequestMatcher(sessionEndpoints)),
          ]),
      ];
      filters.add((
        CsrfFilter(
          csrfRepository,
          requestHandler:
              _csrf._handler ?? const XorCsrfTokenRequestAttributeHandler(),
          requireCsrfProtectionMatcher: ignoring.isEmpty
              ? const DefaultRequiresCsrfMatcher()
              : AndRequestMatcher([
                  const DefaultRequiresCsrfMatcher(),
                  NegatedRequestMatcher(OrRequestMatcher(ignoring)),
                ]),
          accessDeniedHandler:
              _exceptions._accessDeniedHandler ??
              const AccessDeniedHandlerImpl(),
        ),
        SecurityFilterOrder.csrf,
      ));
    }

    final formLogin = _mechanisms.whereType<FormLoginConfigurer>().firstOrNull;
    final oauth2Login = _mechanisms
        .whereType<OAuth2LoginConfigurer>()
        .firstOrNull;

    // The login page of the redirects after logout: the form's, else the
    // OAuth 2.0 login's.
    final loginPage =
        formLogin?._loginPage ?? oauth2Login?._loginPage ?? '/login';
    if (_logout._enabled) {
      final logoutUrl = _logout._url;
      filters.add((
        LogoutFilter(
          [
            ..._logout._handlers,
            if (_logout._deleteCookies.isNotEmpty)
              CookieClearingLogoutHandler(
                _logout._deleteCookies,
                path: contextPath.isEmpty ? '/' : contextPath,
              ),
            if (_csrf._enabled) CsrfLogoutHandler(csrfRepository),
            SecurityContextLogoutHandler(
              invalidateHttpSession: _logout._invalidateHttpSession,
              securityContextRepository: repository,
            ),
          ],
          logoutUrl: logoutUrl,
          successHandler:
              _logout._successHandler ??
              SimpleUrlLogoutSuccessHandler(
                _logout._successUrl ?? '$loginPage?logout',
                contextPath: contextPath,
              ),
          methods: _csrf._enabled
              ? const {HttpMethod.post}
              : const {
                  HttpMethod.get,
                  HttpMethod.post,
                  HttpMethod.put,
                  HttpMethod.delete,
                },
          eventPublisher: eventPublisher,
        ),
        SecurityFilterOrder.logout,
      ));
    }

    // Login methods, and the entry points they register (in call order).
    final entryPoints = <(RequestMatcher, AuthenticationEntryPoint)>[];
    _OAuth2LoginLinks? oauth2Links;
    AuthenticationManager? manager;
    AuthenticationManager requireManager() => manager ??=
        _resolveManager() ??
        (throw StateError(
          'No AuthenticationManager for httpBasic/formLogin: declare a '
          'UserDetailsService, AuthenticationProvider or '
          'AuthenticationManager bean, or call '
          'http.userDetailsService(...) / http.authenticationManager(...)',
        ));
    for (final mechanism in _mechanisms) {
      switch (mechanism) {
        case final FormLoginConfigurer form:
          final loginPage = form._loginPage ?? '/login';
          final processing = form._processingUrl ?? loginPage;
          final entryPoint = LoginUrlAuthenticationEntryPoint(
            loginPage,
            contextPath: contextPath,
          );
          entryPoints.add((_browserMatcher, entryPoint));
          filters.add((
            UsernamePasswordAuthenticationFilter(
              requireManager(),
              loginProcessingUrl: processing,
              usernameParameter: form._usernameParameter,
              passwordParameter: form._passwordParameter,
              successHandler:
                  form._successHandler ??
                  SavedRequestAwareAuthenticationSuccessHandler(
                    requestCache: requestCache,
                    defaultTargetUrl: form._defaultSuccessUrl ?? '/',
                    alwaysUseDefaultTargetUrl: form._alwaysUseDefaultSuccessUrl,
                    contextPath: contextPath,
                  ),
              failureHandler:
                  form._failureHandler ??
                  SimpleUrlAuthenticationFailureHandler(
                    form._failureUrl ?? '$loginPage?error',
                    contextPath: contextPath,
                  ),
              sessionStrategy: sessionStrategy,
              securityContextRepository: repository,
              eventPublisher: eventPublisher,
            ),
            SecurityFilterOrder.formLogin,
          ));
        case final OAuth2LoginConfigurer login:
          final built = login._build(
            this,
            requestCache: requestCache,
            sessionStrategy: sessionStrategy,
            securityContextRepository: repository,
            eventPublisher: eventPublisher,
            formLoginEnabled: formLogin != null,
          );
          entryPoints.add((_browserMatcher, built.entryPoint));
          filters
            ..add((
              built.redirectFilter,
              SecurityFilterOrder.oauth2AuthorizationRequestRedirect,
            ))
            ..add((built.loginFilter, SecurityFilterOrder.oauth2Login));
          oauth2Links = built.links;
        case final HttpBasicConfigurer httpBasic:
          final challenge =
              httpBasic._entryPoint ??
              BasicAuthenticationEntryPoint(httpBasic._realmName);
          // Like Spring: scripts (XMLHttpRequest) get a plain 401, without
          // the challenge that makes a browser show its password dialog.
          final entryPoint = httpBasic._entryPoint == null
              ? DelegatingAuthenticationEntryPoint(const [
                  (_xhrMatcher, HttpStatusEntryPoint()),
                ], defaultEntryPoint: challenge)
              : challenge;
          entryPoints.add((_apiMatcher, entryPoint));
          filters.add((
            BasicAuthenticationFilter(
              requireManager(),
              authenticationEntryPoint: entryPoint,
            ),
            SecurityFilterOrder.basic,
          ));
        case final OAuth2ResourceServerConfigurer server:
          final entryPoint =
              server._entryPoint ?? const BearerTokenAuthenticationEntryPoint();
          entryPoints.add((_apiMatcher, entryPoint));
          accessDenied.add((
            _BearerTokenRequestMatcher(server._resolver),
            server._accessDeniedHandler ??
                const BearerTokenAccessDeniedHandler(),
          ));
          // The token checks alone, publishing nothing: each request gets
          // one event, from the manager of its filter, after every check
          // (the binding of a DPoP-bound token, a DPoP proof).
          final tokenManager = server._authenticationManager(this);
          final events = _bean<AuthenticationEventPublisher>();
          // DPoP-bound tokens (RFC 9449) next to Bearer ones, when the chain
          // asks for them, as Spring Security 7.1's
          // OAuth2ResourceServerConfigurer.dPoP: the same token checks, plus
          // the proof.
          if (server._dPoP case final dPoP?) {
            final dPoPFactory =
                dPoP._factory ?? _bean<DPoPProofJwtDecoderFactory>();
            filters.add((
              DPoPAuthenticationFilter(
                ProviderManager([
                  DPoPAuthenticationProvider(
                    tokenManager,
                    dPoPProofVerifierFactory: dPoPFactory,
                  ),
                ], eventPublisher: events),
                authenticationEntryPoint: DPoPAuthenticationEntryPoint(
                  algorithms:
                      dPoPFactory?.jwsAlgorithms ?? defaultDPoPAlgorithms,
                ),
              ),
              SecurityFilterOrder.dPoP,
            ));
          }
          filters.add((
            BearerTokenAuthenticationFilter(
              ProviderManager([
                UnboundBearerTokenAuthenticationProvider(tokenManager),
              ], eventPublisher: events),
              bearerTokenResolver: server._resolver,
              authenticationEntryPoint: entryPoint,
            ),
            SecurityFilterOrder.bearerToken,
          ));
      }
    }

    // One generated login page for the form and the OAuth 2.0 links, as
    // Spring's DefaultLoginPageGeneratingFilter.
    final formPage = formLogin != null && formLogin._loginPage == null;
    final oauth2Page = oauth2Login != null && oauth2Login._loginPage == null;
    if (formPage || oauth2Page) {
      final processing = formLogin?._processingUrl ?? '/login';
      filters.add((
        DefaultLoginPageGeneratingFilter(
          loginProcessingUrl: processing,
          usernameParameter: formLogin?._usernameParameter ?? 'username',
          passwordParameter: formLogin?._passwordParameter ?? 'password',
          contextPath: contextPath,
          formLoginEnabled: formPage,
          oauth2AuthenticationUrlToClientName: oauth2Page
              ? oauth2Links?.resolve
              : null,
        ),
        SecurityFilterOrder.loginPage,
      ));
      if (_logout._enabled) {
        filters.add((
          DefaultLogoutPageGeneratingFilter(
            logoutUrl: _logout._url,
            contextPath: contextPath,
          ),
          SecurityFilterOrder.logoutPage,
        ));
      }
    }

    filters.add((
      const SecurityContextHolderAwareRequestFilter(),
      SecurityFilterOrder.servletApi,
    ));
    if (_anonymous._enabled) {
      filters.add((
        AnonymousAuthenticationFilter(),
        SecurityFilterOrder.anonymous,
      ));
    }
    final entryPoint =
        _exceptions._entryPoint ??
        switch (entryPoints) {
          [] => const Http403ForbiddenEntryPoint(),
          [(_, final only)] => only,
          [(_, final first), ...] => DelegatingAuthenticationEntryPoint(
            entryPoints,
            defaultEntryPoint: first,
          ),
        };
    filters.add((
      ExceptionTranslationFilter(
        entryPoint,
        accessDeniedHandler:
            _exceptions._accessDeniedHandler ??
            (accessDenied.isEmpty
                ? const AccessDeniedHandlerImpl()
                : DelegatingAccessDeniedHandler(accessDenied)),
        requestCache: requestCache,
      ),
      SecurityFilterOrder.exceptionTranslation,
    ));
    final authorize = _authorize;
    if (authorize != null) {
      filters.add((
        AuthorizationFilter(authorize._manager()),
        SecurityFilterOrder.authorization,
      ));
    } else {
      _log.warning(
        'A SecurityFilterChain without authorizeHttpRequests permits every '
        'request it matches ($_securityMatcher)',
      );
    }
    filters.addAll(_added);
    // A stable sort: filters of one order keep their insertion order.
    final indexed = filters.indexed.toList()
      ..sort((a, b) {
        final byOrder = a.$2.$2.compareTo(b.$2.$2);
        return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
      });
    return DefaultSecurityFilterChain(_securityMatcher, [
      for (final (_, (filter, _)) in indexed) filter,
    ]);
  }

  AuthenticationManager? _resolveManager() {
    final explicit = _authenticationManager;
    if (explicit != null) {
      return explicit;
    }
    final publisher = _bean<AuthenticationEventPublisher>();
    final users = _userDetailsService;
    if (users != null) {
      return ProviderManager([
        DaoAuthenticationProvider(
          users,
          passwordEncoder: _bean<PasswordEncoder>(),
          passwordCheckLimiter: _bean<PasswordCheckLimiter>(),
        ),
      ], eventPublisher: publisher);
    }
    final bean = _bean<AuthenticationManager>();
    if (bean != null) {
      return bean;
    }
    final providers = _beans<AuthenticationProvider>();
    if (providers.isNotEmpty) {
      return ProviderManager(providers, eventPublisher: publisher);
    }
    final service = _bean<UserDetailsService>();
    if (service != null) {
      return ProviderManager([
        DaoAuthenticationProvider(
          service,
          passwordEncoder: _bean<PasswordEncoder>(),
          passwordCheckLimiter: _bean<PasswordCheckLimiter>(),
          userDetailsPasswordService:
              _bean<UserDetailsPasswordService>() ??
              (service is UserDetailsPasswordService
                  ? service as UserDetailsPasswordService
                  : null),
        ),
      ], eventPublisher: publisher);
    }
    return null;
  }

  // As Spring's AuthorizeHttpRequestsConfigurer: the RoleHierarchy and
  // GrantedAuthorityDefaults beans when there are (getIfAvailable: two of
  // one type and no primary fail the chain).
  late final RoleHierarchy _roleHierarchy =
      beanFactory?.getBeanProvider<RoleHierarchy>().getIfAvailable() ??
      const NullRoleHierarchy();

  late final String _rolePrefix =
      beanFactory
          ?.getBeanProvider<GrantedAuthorityDefaults>()
          .getIfAvailable()
          ?.rolePrefix ??
      'ROLE_';
}

// Browsers asking for pages, like Spring's form login entry point matcher.
final _browserMatcher = AndRequestMatcher([
  const NegatedRequestMatcher(
    RequestHeaderRequestMatcher('X-Requested-With', 'XMLHttpRequest'),
  ),
  const MediaTypeRequestMatcher(
    ['application/xhtml+xml', 'image/*', 'text/html', 'text/plain'],
    ignoredMediaTypes: ['*/*'],
  ),
]);

// Programs (XMLHttpRequest, JSON and other non-HTML types, `*/*` exactly),
// like Spring's HTTP Basic and resource server entry point matchers.
final _apiMatcher = OrRequestMatcher([
  const RequestHeaderRequestMatcher('X-Requested-With', 'XMLHttpRequest'),
  AndRequestMatcher([
    const NegatedRequestMatcher(MediaTypeRequestMatcher(['text/html'])),
    const MediaTypeRequestMatcher(
      [
        'application/atom+xml',
        'application/x-www-form-urlencoded',
        'application/json',
        'application/octet-stream',
        'application/xml',
        'multipart/form-data',
        'text/xml',
      ],
      ignoredMediaTypes: ['*/*'],
    ),
  ]),
  const MediaTypeRequestMatcher(['*/*'], useEquals: true),
]);

const _xhrMatcher = RequestHeaderRequestMatcher(
  'X-Requested-With',
  'XMLHttpRequest',
);

// A request whose token [resolver] finds (Spring's
// BearerTokenRequestMatcher). A malformed or repeated token does not
// count. For the CSRF exemption, a resolver of the header alone.
final class _BearerTokenRequestMatcher extends SimpleRequestMatcher {
  const _BearerTokenRequestMatcher(this.resolver);

  final DefaultBearerTokenResolver resolver;

  @override
  bool matches(ServerHttpRequest request) {
    try {
      return resolver.resolve(request) != null;
    } on AuthenticationException {
      return false;
    }
  }
}

// A request the DPoP filter takes and either logs in or refuses: one
// `Authorization: DPoP ...` header and a `DPoP` proof header.
final class _DPoPRequestMatcher extends SimpleRequestMatcher {
  const _DPoPRequestMatcher();

  @override
  bool matches(ServerHttpRequest request) {
    final authorization = request.headers.getAll(
      HttpHeaders.authorizationHeader,
    );
    return authorization.length == 1 &&
        authorization.single.toLowerCase().startsWith('dpop ') &&
        request.headers.getAll(dPoPHeaderName).isNotEmpty;
  }
}

extension<T> on T {
  // Runs [action] with this (used to register a new configurer).
  void let(void Function(T) action) => action(this);
}

/// The list of access rules being built in
/// [HttpSecurity.authorizeHttpRequests].
///
/// Each rule starts with the requests it covers (`requestMatchers`,
/// `anyRequest`) and ends with what they need (`permitAll`, `hasRole`, ...
/// on [AuthorizedUrl]). Rules are tried in the order they are added.
///
/// Spring (Java): `AuthorizeHttpRequestsConfigurer`'s
/// `AuthorizationManagerRequestMatcherRegistry`.
final class AuthorizeHttpRequestsConfigurer {
  AuthorizeHttpRequestsConfigurer._(this._http);

  final HttpSecurity _http;
  final _rules =
      <(RequestMatcher, AuthorizationManager<RequestAuthorizationContext>)>[];
  bool _anyRequest = false;

  /// Starts a rule for requests whose path matches [pattern] or one of the
  /// other patterns (up to six), whatever the method.
  ///
  /// The patterns are the router's (`/api/**`, `/users/{id}`), matched on
  /// the path the router sees, so a rule covers exactly what the
  /// controllers under it serve. Paths are case-sensitive and a trailing
  /// slash counts: protect `/admin` and `/admin/**` when both exist.
  /// Throws a [StateError] after [anyRequest].
  AuthorizedUrl requestMatchers(
    String pattern, [
    String? pattern2,
    String? pattern3,
    String? pattern4,
    String? pattern5,
    String? pattern6,
  ]) => requestMatchersFor(null, [
    pattern,
    ?pattern2,
    ?pattern3,
    ?pattern4,
    ?pattern5,
    ?pattern6,
  ]);

  /// Starts a rule for requests with [method] (any method when `null`)
  /// whose path matches one of [patterns].
  ///
  /// Throws an [ArgumentError] when [patterns] is empty, and a
  /// [StateError] after [anyRequest].
  AuthorizedUrl requestMatchersFor(HttpMethod? method, List<String> patterns) {
    if (patterns.isEmpty) {
      throw ArgumentError('requestMatchers needs at least one pattern');
    }
    return requestMatchersOf([
      for (final pattern in patterns)
        PathPatternRequestMatcher(pattern, method: method),
    ]);
  }

  /// Starts a rule for the requests any of [matchers] match, for tests
  /// that are not path patterns.
  ///
  /// Throws a [StateError] after [anyRequest].
  AuthorizedUrl requestMatchersOf(List<RequestMatcher> matchers) {
    if (_anyRequest) {
      throw StateError("Can't configure requestMatchers after anyRequest");
    }
    return AuthorizedUrl._(
      this,
      matchers.length == 1 ? matchers.single : OrRequestMatcher(matchers),
    );
  }

  /// Starts the rule for every request no earlier rule matched; it must
  /// be the last rule.
  ///
  /// Throws a [StateError] when called twice.
  AuthorizedUrl anyRequest() {
    if (_anyRequest) {
      throw StateError("Can't configure anyRequest after itself");
    }
    _anyRequest = true;
    return AuthorizedUrl._(this, AnyRequestMatcher.instance);
  }

  AuthorizeHttpRequestsConfigurer _add(
    RequestMatcher matcher,
    AuthorizationManager<RequestAuthorizationContext> manager,
  ) {
    _rules.add((matcher, manager));
    return this;
  }

  RequestMatcherDelegatingAuthorizationManager _manager() {
    if (_rules.isEmpty) {
      throw StateError(
        'At least one mapping is required (for example, '
        'anyRequest().authenticated())',
      );
    }
    return RequestMatcherDelegatingAuthorizationManager(_rules);
  }
}

/// The second half of an access rule: what the requests matched by the
/// first half need. Each method ends the rule and returns the list, to
/// start the next one.
///
/// Role and authority checks use the `RoleHierarchy` bean, and the role
/// checks the prefix of the `GrantedAuthorityDefaults` bean (`ROLE_`
/// without one), as in Spring. Names are compared exactly
/// (case-sensitive).
///
/// Spring (Java): `AuthorizeHttpRequestsConfigurer.AuthorizedUrl`.
final class AuthorizedUrl {
  AuthorizedUrl._(this._registry, this._matcher);

  final AuthorizeHttpRequestsConfigurer _registry;
  final RequestMatcher _matcher;

  AuthorizeHttpRequestsConfigurer _with(
    AuthorizationManager<RequestAuthorizationContext> manager,
  ) => _registry._add(_matcher, manager);

  RoleHierarchy get _hierarchy => _registry._http._roleHierarchy;

  /// Lets everyone through, logged in or not: public pages, the login
  /// page, static assets.
  AuthorizeHttpRequestsConfigurer permitAll() =>
      _with(const SingleResultAuthorizationManager.permitAll());

  /// Denies everyone, even logged-in users.
  AuthorizeHttpRequestsConfigurer denyAll() =>
      _with(const SingleResultAuthorizationManager.denyAll());

  /// Lets through users who logged in; anonymous ones are asked to log
  /// in.
  AuthorizeHttpRequestsConfigurer authenticated() =>
      _with(const AuthenticatedAuthorizationManager.authenticated());

  /// Lets through users who logged in during this session, not through
  /// "remember me"; here the same as [authenticated].
  AuthorizeHttpRequestsConfigurer fullyAuthenticated() =>
      _with(const AuthenticatedAuthorizationManager.fullyAuthenticated());

  /// Lets through only users who have not logged in, for pages such as a
  /// sign-up form; logged-in users get 403.
  AuthorizeHttpRequestsConfigurer anonymous() =>
      _with(const AuthenticatedAuthorizationManager.anonymous());

  /// Lets through users with the role [role]: `hasRole('ADMIN')` needs
  /// the authority `ROLE_ADMIN`.
  ///
  /// Throws an [ArgumentError] when [role] already starts with the
  /// prefix.
  AuthorizeHttpRequestsConfigurer hasRole(String role) => _with(
    AuthorityAuthorizationManager.hasRole(
      role,
      rolePrefix: _registry._http._rolePrefix,
      roleHierarchy: _hierarchy,
    ),
  );

  /// Lets through users with one of [roles], each written without the
  /// prefix.
  ///
  /// Throws an [ArgumentError] when [roles] is empty, names a role twice,
  /// or has a role that already starts with the prefix.
  AuthorizeHttpRequestsConfigurer hasAnyRole(List<String> roles) => _with(
    AuthorityAuthorizationManager.hasAnyRole(
      roles,
      rolePrefix: _registry._http._rolePrefix,
      roleHierarchy: _hierarchy,
    ),
  );

  /// Lets through users with every one of [roles], each written without
  /// the prefix: `hasAllRoles(['ADMIN', 'AUDITOR'])` needs `ROLE_ADMIN`
  /// and `ROLE_AUDITOR`.
  ///
  /// Throws an [ArgumentError] when [roles] is empty or has a role that
  /// already starts with the prefix.
  AuthorizeHttpRequestsConfigurer hasAllRoles(List<String> roles) => _with(
    AllAuthoritiesAuthorizationManager.hasAllRoles(
      roles,
      rolePrefix: _registry._http._rolePrefix,
      roleHierarchy: _hierarchy,
    ),
  );

  /// Lets through users with [authority], written in full (`SCOPE_read`,
  /// `ROLE_ADMIN`).
  AuthorizeHttpRequestsConfigurer hasAuthority(String authority) => _with(
    AuthorityAuthorizationManager.hasAuthority(
      authority,
      roleHierarchy: _hierarchy,
    ),
  );

  /// Lets through users with one of [authorities], written in full.
  ///
  /// Throws an [ArgumentError] when [authorities] is empty or names one
  /// twice.
  AuthorizeHttpRequestsConfigurer hasAnyAuthority(List<String> authorities) =>
      _with(
        AuthorityAuthorizationManager.hasAnyAuthority(
          authorities,
          roleHierarchy: _hierarchy,
        ),
      );

  /// Lets through users with every one of [authorities], written in full:
  /// `hasAllAuthorities(['SCOPE_read', 'SCOPE_write'])`.
  ///
  /// Throws an [ArgumentError] when [authorities] is empty.
  AuthorizeHttpRequestsConfigurer hasAllAuthorities(
    List<String> authorities,
  ) => _with(
    AllAuthoritiesAuthorizationManager.hasAllAuthorities(
      authorities,
      roleHierarchy: _hierarchy,
    ),
  );

  /// Lets [manager] decide, for rules roles cannot express.
  ///
  /// It receives the request and the path variables of the rule's
  /// pattern: for `/users/{id}`, `context.variables['id']`. An abstention
  /// (`null`) denies.
  AuthorizeHttpRequestsConfigurer access(
    AuthorizationManager<RequestAuthorizationContext> manager,
  ) => _with(manager);
}

/// The settings of HTTP Basic logins, in [HttpSecurity.httpBasic].
///
/// Spring (Java): `HttpBasicConfigurer`.
final class HttpBasicConfigurer {
  HttpBasicConfigurer._();

  String _realmName = 'Realm';
  AuthenticationEntryPoint? _entryPoint;

  /// Sets the realm named in the `WWW-Authenticate` challenge, `Realm` by
  /// default; browsers may show it in their password dialog.
  HttpBasicConfigurer realmName(String realm) {
    _realmName = realm;
    return this;
  }

  /// Sets what clients get when their Basic credentials are wrong or
  /// missing, instead of the 401 challenge (scripts then get it too).
  HttpBasicConfigurer authenticationEntryPoint(
    AuthenticationEntryPoint entryPoint,
  ) {
    _entryPoint = entryPoint;
    return this;
  }
}

/// The settings of form logins, in [HttpSecurity.formLogin].
///
/// ```dart
/// http.formLogin((f) => f
///     .loginPage('/sign-in')
///     .defaultSuccessUrl('/dashboard'));
/// ```
///
/// Spring (Java): `FormLoginConfigurer`.
final class FormLoginConfigurer {
  FormLoginConfigurer._();

  String? _loginPage;
  String? _processingUrl;
  String _usernameParameter = 'username';
  String _passwordParameter = 'password';
  String? _defaultSuccessUrl;
  bool _alwaysUseDefaultSuccessUrl = false;
  String? _failureUrl;
  AuthenticationSuccessHandler? _successHandler;
  AuthenticationFailureHandler? _failureHandler;

  /// Uses your own login page at [url] instead of the generated one.
  ///
  /// Serve it from a controller and let everyone reach it
  /// (`requestMatchers('/sign-in').permitAll()`). The form posts to the
  /// same path unless [loginProcessingUrl] says otherwise, with the
  /// fields `username`, `password` and the CSRF token.
  FormLoginConfigurer loginPage(String url) {
    _loginPage = url;
    return this;
  }

  /// Sets the path the form posts to; the login page's path by default.
  FormLoginConfigurer loginProcessingUrl(String url) {
    _processingUrl = url;
    return this;
  }

  /// Sets the name of the username field, `username` by default.
  FormLoginConfigurer usernameParameter(String name) {
    _usernameParameter = name;
    return this;
  }

  /// Sets the name of the password field, `password` by default.
  FormLoginConfigurer passwordParameter(String name) {
    _passwordParameter = name;
    return this;
  }

  /// Sets where the browser goes after a login when no page was saved
  /// before it, `/` by default; with [alwaysUse], in every case.
  FormLoginConfigurer defaultSuccessUrl(String url, {bool alwaysUse = false}) {
    _defaultSuccessUrl = url;
    _alwaysUseDefaultSuccessUrl = alwaysUse;
    return this;
  }

  /// Sets where the browser goes after a failed login; the login page
  /// with `?error` by default.
  FormLoginConfigurer failureUrl(String url) {
    _failureUrl = url;
    return this;
  }

  /// Answers successful logins with [handler] instead of a redirect, for
  /// example with JSON for a script.
  FormLoginConfigurer successHandler(AuthenticationSuccessHandler handler) {
    _successHandler = handler;
    return this;
  }

  /// Answers failed logins with [handler] instead of a redirect.
  FormLoginConfigurer failureHandler(AuthenticationFailureHandler handler) {
    _failureHandler = handler;
    return this;
  }
}

/// The settings of bearer-token logins, in
/// [HttpSecurity.oauth2ResourceServer].
///
/// Spring (Java): `OAuth2ResourceServerConfigurer`.
final class OAuth2ResourceServerConfigurer {
  OAuth2ResourceServerConfigurer._();

  JwtConfigurer? _jwt;
  DPoPConfigurer? _dPoP;
  AuthenticationEntryPoint? _entryPoint;
  AccessDeniedHandler? _accessDeniedHandler;
  DefaultBearerTokenResolver _resolver = const DefaultBearerTokenResolver();

  /// Accepts JWT bearer tokens; required. They are checked by the
  /// `JwtDecoder` bean unless [customizer] sets a decoder.
  OAuth2ResourceServerConfigurer jwt([Customizer<JwtConfigurer>? customizer]) {
    customizer?.call(_jwt ??= JwtConfigurer._());
    _jwt ??= JwtConfigurer._();
    return this;
  }

  /// Accepts DPoP-bound access tokens (RFC 9449) too: requests with
  /// `Authorization: DPoP <token>` and a `DPoP` proof header, checked as
  /// bearer tokens are, plus the proof (a [DPoPAuthenticationFilter] just
  /// before the bearer one). Off unless called, as in Spring Security 7.1
  /// and later; there is no property for it.
  ///
  /// The proofs are checked by the factory [customizer] sets, else by the
  /// [DPoPProofJwtDecoderFactory] bean, else by a default one.
  ///
  /// ```dart
  /// // Programmatic: the proofs' ids shared by the instances.
  /// http.oauth2ResourceServer(
  ///   (s) => s.jwt().dPoP(
  ///     (d) => d.dPoPProofVerifierFactory(
  ///       DPoPProofJwtDecoderFactory(jtiCache: sharedCache),
  ///     ),
  ///   ),
  /// );
  /// ```
  ///
  /// ```dart
  /// // Declarative: the factory as a bean, and `dPoP()` in the chain.
  /// @Bean()
  /// DPoPProofJwtDecoderFactory dPoPProofs(RedisJtiCache cache) =>
  ///     DPoPProofJwtDecoderFactory(jtiCache: cache);
  ///
  /// @Bean()
  /// SecurityFilterChain api(HttpSecurity http) =>
  ///     http.oauth2ResourceServer((s) => s.jwt().dPoP()).build();
  /// ```
  ///
  /// Spring (Java): `oauth2ResourceServer(o -> o.dPoP(Customizer))`
  /// (Spring Security 7.1).
  OAuth2ResourceServerConfigurer dPoP([
    Customizer<DPoPConfigurer>? customizer,
  ]) {
    customizer?.call(_dPoP ??= DPoPConfigurer._());
    _dPoP ??= DPoPConfigurer._();
    return this;
  }

  /// Sets what clients without a valid token get, instead of the 401 with
  /// `WWW-Authenticate: Bearer`.
  OAuth2ResourceServerConfigurer authenticationEntryPoint(
    AuthenticationEntryPoint entryPoint,
  ) {
    _entryPoint = entryPoint;
    return this;
  }

  /// Sets what token holders get when they are denied, instead of the 403
  /// with `error="insufficient_scope"`.
  OAuth2ResourceServerConfigurer accessDeniedHandler(
    AccessDeniedHandler handler,
  ) {
    _accessDeniedHandler = handler;
    return this;
  }

  /// Sets how the token is found in the request, for example to also read
  /// the `access_token` query parameter of `GET` requests (server-sent
  /// events from a browser, which cannot set headers).
  OAuth2ResourceServerConfigurer bearerTokenResolver(
    DefaultBearerTokenResolver resolver,
  ) {
    _resolver = resolver;
    return this;
  }

  AuthenticationManager _authenticationManager(HttpSecurity http) {
    final jwt = _jwt;
    if (jwt == null) {
      throw StateError('oauth2ResourceServer needs jwt()');
    }
    final manager = jwt._manager;
    if (manager != null) {
      return manager;
    }
    final decoder =
        jwt._decoder ??
        http._bean<JwtDecoder>() ??
        (throw StateError(
          'oauth2ResourceServer.jwt() needs a JwtDecoder: declare a bean, set '
          'spring.security.oauth2.resourceserver.jwt.issuer-uri or '
          'jwk-set-uri, or call jwt((jwt) => jwt.decoder(...))',
        ));
    // No events here: the filters' managers publish them.
    return ProviderManager([
      JwtAuthenticationProvider(
        decoder,
        converter:
            jwt._converter ??
            http._bean<JwtAuthenticationConverter>() ??
            const JwtAuthenticationConverter(),
      ),
    ]);
  }
}

/// The DPoP settings of bearer-token logins, in
/// `oauth2ResourceServer((s) => s.jwt().dPoP((d) => ...))`.
///
/// Spring's `DPoPConfigurer` also sets the request matcher, the
/// authentication converter and the success and failure handlers; here
/// the [DPoPAuthenticationFilter] decides which requests are DPoP
/// requests and answers a refused one with its `DPoP` challenge.
///
/// Spring (Java): `OAuth2ResourceServerConfigurer.DPoPConfigurer` (Spring
/// Security 7.1).
final class DPoPConfigurer {
  DPoPConfigurer._();

  DPoPProofJwtDecoderFactory? _factory;

  /// Checks the proofs with [factory] instead of the
  /// [DPoPProofJwtDecoderFactory] bean (or a default one): its clock
  /// skew, algorithms and store of used proof ids.
  ///
  /// Spring (Java): `DPoPConfigurer.dPoPProofVerifierFactory` (Spring
  /// Security 7.2).
  DPoPConfigurer dPoPProofVerifierFactory(DPoPProofJwtDecoderFactory factory) {
    _factory = factory;
    return this;
  }
}

/// The JWT settings of bearer-token logins, in
/// `oauth2ResourceServer((s) => s.jwt((j) => ...))`.
///
/// Spring (Java): `OAuth2ResourceServerConfigurer.JwtConfigurer`.
final class JwtConfigurer {
  JwtConfigurer._();

  JwtDecoder? _decoder;
  JwtAuthenticationConverter? _converter;
  AuthenticationManager? _manager;

  /// Checks tokens with [decoder] instead of the `JwtDecoder` bean.
  JwtConfigurer decoder(JwtDecoder decoder) {
    _decoder = decoder;
    return this;
  }

  /// Turns verified tokens into users with [converter] (which claims give
  /// the name and the authorities), instead of the
  /// `JwtAuthenticationConverter` bean.
  JwtConfigurer jwtAuthenticationConverter(
    JwtAuthenticationConverter converter,
  ) {
    _converter = converter;
    return this;
  }

  /// Checks bearer tokens with [manager] alone; the decoder and converter
  /// are then not used. The chain publishes the authentication events
  /// (one per request, after the DPoP checks with `dPoP()`): give a
  /// manager that publishes none itself.
  JwtConfigurer authenticationManager(AuthenticationManager manager) {
    _manager = manager;
    return this;
  }
}

/// The settings of CSRF protection, in [HttpSecurity.csrf].
///
/// Spring (Java): `CsrfConfigurer`.
final class CsrfConfigurer {
  CsrfConfigurer._();

  bool _enabled = true;
  CsrfTokenRepository? _repository;
  CsrfTokenRequestHandler? _handler;
  final _ignoring = <RequestMatcher>[];

  /// Turns CSRF protection off.
  ///
  /// Only for chains whose clients send their credentials in headers
  /// (Basic, bearer tokens), never in cookies: a browser session without
  /// CSRF protection can be used by any web page the user visits. It
  /// also lets `GET /logout` log out.
  void disable() => _enabled = false;

  /// Keeps the tokens in [repository] instead of the default
  /// `XSRF-TOKEN` cookie ([CookieCsrfTokenRepository], `HttpOnly`).
  ///
  /// For single-page apps, use
  /// `CookieCsrfTokenRepository.withHttpOnlyFalse()` together with
  /// `csrfTokenRequestHandler(const CsrfTokenRequestAttributeHandler())`,
  /// so the script can send back the raw cookie value.
  CsrfConfigurer csrfTokenRepository(CsrfTokenRepository repository) {
    _repository = repository;
    return this;
  }

  /// Sets how tokens are handed to pages and read from requests; masked
  /// ([XorCsrfTokenRequestAttributeHandler]) by default.
  CsrfConfigurer csrfTokenRequestHandler(CsrfTokenRequestHandler handler) {
    _handler = handler;
    return this;
  }

  /// Exempts requests whose path matches [pattern] (or the others, up to
  /// three) from the CSRF check, for example a webhook that a third party
  /// posts to. Can be called several times.
  CsrfConfigurer ignoringRequestMatchers(
    String pattern, [
    String? pattern2,
    String? pattern3,
  ]) {
    _ignoring.addAll([
      for (final p in [pattern, ?pattern2, ?pattern3])
        PathPatternRequestMatcher(p),
    ]);
    return this;
  }

  /// Exempts the requests [matchers] match from the CSRF check, for
  /// requests that carry their credentials in a header rather than a
  /// cookie (a library's token, as the bearer tokens are exempted). Can be
  /// called several times.
  ///
  /// Spring (Java): `ignoringRequestMatchers(RequestMatcher...)`.
  CsrfConfigurer ignoringRequestMatchersOf(List<RequestMatcher> matchers) {
    _ignoring.addAll(matchers);
    return this;
  }
}

/// The settings of CORS handling, in [HttpSecurity.cors].
///
/// Spring (Java): `CorsConfigurer`; there CORS is off until `.cors()`.
final class CorsConfigurer {
  CorsConfigurer._();

  bool _enabled = true;
  CorsConfigurationSource? _source;

  /// Turns CORS handling in the chain off: pre-flight requests then reach
  /// the access rules, which usually refuse them.
  void disable() => _enabled = false;

  /// Takes the CORS rules from [source] instead of the router's rules
  /// (the `CorsConfigurationSource` bean, the `WebMvcConfigurer` mappings
  /// and `@CrossOrigin`). The router still checks a request [source] has
  /// no rules for with its own, and leaves one the filter allowed as it
  /// is, as in Spring.
  CorsConfigurer configurationSource(CorsConfigurationSource source) {
    _source = source;
    return this;
  }
}

/// The settings of the security headers, in [HttpSecurity.headers].
///
/// ```dart
/// // The app frames its own pages, and has a strict content policy.
/// http.headers((h) => h
///     .frameOptions(XFrameOptionsMode.sameOrigin)
///     .contentSecurityPolicy("default-src 'self'"));
/// ```
///
/// Spring (Java): `HeadersConfigurer`.
final class HeadersConfigurer {
  HeadersConfigurer._();

  bool _enabled = true;
  bool _defaults = true;
  XFrameOptionsMode? _frame = XFrameOptionsMode.deny;
  HstsHeaderWriter? _hsts = const HstsHeaderWriter();
  bool _contentTypeOptions = true;
  bool _xss = true;
  bool _cacheControl = true;
  String? _csp;
  String? _referrerPolicy;
  final _extra = <HeaderWriter>[];

  /// Sends no security headers at all.
  void disable() => _enabled = false;

  /// Drops the default headers: no `X-Content-Type-Options`,
  /// `X-XSS-Protection`, cache headers, HSTS or `X-Frame-Options`.
  ///
  /// Only [contentSecurityPolicy], [referrerPolicy] and [addHeaderWriter]
  /// still add headers: once the defaults are off, [frameOptions],
  /// [httpStrictTransportSecurity], [contentTypeOptions], [xssProtection]
  /// and [cacheControl] have no effect (unlike Spring).
  HeadersConfigurer defaultsDisabled() {
    _defaults = false;
    return this;
  }

  /// Sets `X-Frame-Options` to [mode], `DENY` by default; `null` does not
  /// send it.
  HeadersConfigurer frameOptions(XFrameOptionsMode? mode) {
    _frame = mode;
    return this;
  }

  /// Sets the `Strict-Transport-Security` header with [writer] (one year,
  /// subdomains included, by default); `null` does not send it.
  HeadersConfigurer httpStrictTransportSecurity(HstsHeaderWriter? writer) {
    _hsts = writer;
    return this;
  }

  /// Whether `X-Content-Type-Options: nosniff` is sent (by default), which
  /// stops browsers from guessing a response's type.
  HeadersConfigurer contentTypeOptions({required bool enabled}) {
    _contentTypeOptions = enabled;
    return this;
  }

  /// Whether `X-XSS-Protection: 0` is sent (by default), which turns off
  /// the old browser filters that could be abused.
  HeadersConfigurer xssProtection({required bool enabled}) {
    _xss = enabled;
    return this;
  }

  /// Whether the headers that forbid caching are sent (by default); turn
  /// them off for a chain serving only public, cacheable content.
  HeadersConfigurer cacheControl({required bool enabled}) {
    _cacheControl = enabled;
    return this;
  }

  /// Sends `Content-Security-Policy: <policy>`, which limits where a page
  /// may load scripts and other content from; not sent by default.
  HeadersConfigurer contentSecurityPolicy(String policy) {
    _csp = policy;
    return this;
  }

  /// Sends `Referrer-Policy: <policy>`; not sent by default.
  HeadersConfigurer referrerPolicy(String policy) {
    _referrerPolicy = policy;
    return this;
  }

  /// Adds [writer], for a header of your own.
  HeadersConfigurer addHeaderWriter(HeaderWriter writer) {
    _extra.add(writer);
    return this;
  }

  List<HeaderWriter> _writers() => [
    if (_defaults) ...[
      if (_contentTypeOptions)
        const StaticHeadersWriter('X-Content-Type-Options', 'nosniff'),
      if (_xss) const StaticHeadersWriter('X-XSS-Protection', '0'),
      if (_cacheControl) const CacheControlHeadersWriter(),
      ?_hsts,
      if (_frame case final mode?)
        StaticHeadersWriter('X-Frame-Options', mode.value),
    ],
    if (_csp case final policy?)
      StaticHeadersWriter('Content-Security-Policy', policy),
    if (_referrerPolicy case final policy?)
      StaticHeadersWriter('Referrer-Policy', policy),
    ..._extra,
  ];
}

/// The settings of how logins use the session, in
/// [HttpSecurity.sessionManagement].
///
/// ```dart
/// // An API: no session, every request carries its token.
/// http.sessionManagement(
///   (s) => s.sessionCreationPolicy(SessionCreationPolicy.stateless),
/// );
/// // One session per user: a new login refused while the other lives.
/// http.sessionManagement(
///   (s) => s.maximumSessions(1).maxSessionsPreventsLogin(true),
/// );
/// ```
///
/// Spring (Java): `SessionManagementConfigurer`, with its
/// `ConcurrencyControlConfigurer` (`maximumSessions`) folded in.
final class SessionManagementConfigurer {
  SessionManagementConfigurer._();

  SessionCreationPolicy _policy = SessionCreationPolicy.ifRequired;
  bool _fixation = true;
  int _maximumSessions = defaultMaximumSessions;
  bool _preventsLogin = false;
  SessionRegistry? _registry;

  /// The most sessions per user when [maximumSessions] is not called.
  static const defaultMaximumSessions = 10;

  /// Allows each user at most [maximum] sessions (`-1`: no limit), 10 by
  /// default (`spring.security.session.maximum-sessions`): a new login
  /// ends the user's least recently used session, or is refused with
  /// [maxSessionsPreventsLogin]. So one account cannot fill the session
  /// store (`server.session.max-sessions`) by logging in again
  /// and again. Only chains that keep logins in sessions (form login,
  /// `oauth2Login()`) use it.
  ///
  /// Spring has no limit by default; `maximumSessions(n)` there sets one.
  SessionManagementConfigurer maximumSessions(int maximum) {
    if (maximum == 0 || maximum < -1) {
      throw ArgumentError.value(maximum, 'maximum', 'Must be -1 or positive');
    }
    _maximumSessions = maximum;
    return this;
  }

  /// Whether a login above [maximumSessions] is refused (it fails as a
  /// bad login, with a [SessionAuthenticationException]) instead of
  /// ending the user's least recently used session; `false` by default
  /// (`spring.security.session.max-sessions-prevents-login`).
  SessionManagementConfigurer maxSessionsPreventsLogin(bool preventsLogin) {
    _preventsLogin = preventsLogin;
    return this;
  }

  /// Where the sessions of each user are counted; by default the
  /// application's `SessionRegistry` bean, else a [SessionRegistryImpl]
  /// over the web starter's session repository.
  SessionManagementConfigurer sessionRegistry(SessionRegistry registry) {
    _registry = registry;
    return this;
  }

  /// Sets whether logins are kept in the session;
  /// [SessionCreationPolicy.ifRequired] by default.
  SessionManagementConfigurer sessionCreationPolicy(
    SessionCreationPolicy policy,
  ) {
    _policy = policy;
    return this;
  }

  /// Whether a login gives the session a new id; on by default.
  ///
  /// Switching it off allows session fixation: an attacker who planted a
  /// session id before the login could use it afterwards.
  SessionManagementConfigurer sessionFixation({required bool changeSessionId}) {
    _fixation = changeSessionId;
    return this;
  }
}

/// The settings of what clients get on security errors, in
/// [HttpSecurity.exceptionHandling].
///
/// Spring (Java): `ExceptionHandlingConfigurer`.
final class ExceptionHandlingConfigurer {
  ExceptionHandlingConfigurer._();

  AuthenticationEntryPoint? _entryPoint;
  AccessDeniedHandler? _accessDeniedHandler;

  /// Answers every request that must log in first with [entryPoint],
  /// instead of the login methods' own (redirect, Basic or Bearer
  /// challenge).
  ExceptionHandlingConfigurer authenticationEntryPoint(
    AuthenticationEntryPoint entryPoint,
  ) {
    _entryPoint = entryPoint;
    return this;
  }

  /// Answers logged-in users who are denied, and refused CSRF checks,
  /// with [handler] instead of a plain 403.
  ExceptionHandlingConfigurer accessDeniedHandler(AccessDeniedHandler handler) {
    _accessDeniedHandler = handler;
    return this;
  }
}

/// The settings of anonymous users, in [HttpSecurity.anonymous].
///
/// Spring (Java): `AnonymousConfigurer`.
final class AnonymousConfigurer {
  AnonymousConfigurer._();

  bool _enabled = true;

  /// Turns anonymous users off: requests without credentials then have no
  /// authentication at all, so `isAnonymous()` and `anonymous()` never
  /// match and secured methods fail with
  /// `AuthenticationCredentialsNotFoundException`.
  void disable() => _enabled = false;
}

/// The settings of the logout, in [HttpSecurity.logout].
///
/// ```dart
/// // A single-page app: a 204 instead of a redirect, and the cookie gone.
/// http.logout((l) => l
///     .logoutSuccessHandler(
///         const HttpStatusReturningLogoutSuccessHandler(HttpStatus.noContent))
///     .deleteCookies('JSESSIONID'));
/// ```
///
/// Spring (Java): `LogoutConfigurer`.
final class LogoutConfigurer {
  LogoutConfigurer._();

  bool _enabled = true;
  String _url = '/logout';
  String? _successUrl;
  LogoutSuccessHandler? _successHandler;
  bool _invalidateHttpSession = true;
  final _deleteCookies = <String>[];
  final _handlers = <LogoutHandler>[];

  /// Removes the logout endpoint.
  void disable() => _enabled = false;

  /// Sets the logout path, `/logout` by default.
  LogoutConfigurer logoutUrl(String url) {
    _url = url;
    return this;
  }

  /// Sets where the browser goes after the logout; the login page with
  /// `?logout` by default.
  LogoutConfigurer logoutSuccessUrl(String url) {
    _successUrl = url;
    return this;
  }

  /// Answers logouts with [handler] instead of a redirect.
  LogoutConfigurer logoutSuccessHandler(LogoutSuccessHandler handler) {
    _successHandler = handler;
    return this;
  }

  /// Whether the logout ends the session, with everything stored in it;
  /// `true` by default.
  LogoutConfigurer invalidateHttpSession({required bool invalidate}) {
    _invalidateHttpSession = invalidate;
    return this;
  }

  /// Expires the cookies [name] (and up to two more) at logout, such as
  /// the session cookie `JSESSIONID`.
  LogoutConfigurer deleteCookies(String name, [String? name2, String? name3]) {
    _deleteCookies.addAll([name, ?name2, ?name3]);
    return this;
  }

  /// Adds [handler], run at logout before the built-in ones.
  LogoutConfigurer addLogoutHandler(LogoutHandler handler) {
    _handlers.add(handler);
    return this;
  }
}

/// The settings of where the page wanted before a login is saved, in
/// [HttpSecurity.requestCache].
///
/// Spring (Java): `RequestCacheConfigurer`.
final class RequestCacheConfigurer {
  RequestCacheConfigurer._();

  RequestCache? _cache;

  /// Saves the wanted page in [cache]; `const NullRequestCache()` saves
  /// nothing, so a login always goes to the default page.
  RequestCacheConfigurer requestCache(RequestCache cache) {
    _cache = cache;
    return this;
  }
}

/// The settings of where the logged-in user is kept between requests, in
/// [HttpSecurity.securityContext].
///
/// Spring (Java): `SecurityContextConfigurer`.
final class SecurityContextConfigurer {
  SecurityContextConfigurer._();

  SecurityContextRepository? _repository;

  /// Keeps the user in [repository]. Include a
  /// [RequestAttributeSecurityContextRepository] (in a
  /// [DelegatingSecurityContextRepository]) to keep the test helpers
  /// working.
  SecurityContextConfigurer securityContextRepository(
    SecurityContextRepository repository,
  ) {
    _repository = repository;
    return this;
  }
}

/// The settings of OAuth 2.0 and OpenID Connect logins, in
/// [HttpSecurity.oauth2Login].
///
/// Everything has a default, from the application's beans when it has
/// them: the `ClientRegistrationRepository` (the
/// `spring.security.oauth2.client.*` properties), the user services, the
/// `GrantedAuthoritiesMapper`, the `OAuth2AuthorizedClientRepository` or
/// `OAuth2AuthorizedClientService`, the `OidcIdTokenDecoder`.
///
/// ```dart
/// http.oauth2Login((login) => login
///     // The Flutter web app, served from another port of the same site.
///     .defaultSuccessUrl('http://localhost:5050/', alwaysUse: true)
///     .userInfoEndpoint((userInfo) => userInfo
///         .userAuthoritiesMapper(KeycloakRealmRolesMapper())));
/// ```
///
/// Spring (Java): `OAuth2LoginConfigurer`.
final class OAuth2LoginConfigurer {
  OAuth2LoginConfigurer._();

  String? _loginPage;
  String? _defaultSuccessUrl;
  bool _alwaysUseDefaultSuccessUrl = false;
  String? _failureUrl;
  AuthenticationSuccessHandler? _successHandler;
  AuthenticationFailureHandler? _failureHandler;
  ClientRegistrationRepository? _clientRegistrationRepository;
  OAuth2AuthorizedClientRepository? _authorizedClientRepository;
  OidcIdTokenDecoder? _idTokenDecoder;
  final _authorization = AuthorizationEndpointConfig._();
  final _redirection = RedirectionEndpointConfig._();
  final _token = TokenEndpointConfig._();
  final _userInfo = UserInfoEndpointConfig._();

  /// Uses your own login page at [url] instead of the generated one; the
  /// browsers that must log in are sent there.
  ///
  /// Serve it from a controller, let everyone reach it
  /// (`requestMatchers('/sign-in').permitAll()`), and link to
  /// `/oauth2/authorization/{registrationId}` for each provider.
  OAuth2LoginConfigurer loginPage(String url) {
    _loginPage = url;
    return this;
  }

  /// Sets where the browser goes after a login when no page was saved
  /// before it, `/` by default; with [alwaysUse], in every case.
  ///
  /// [url] is a path of this application or an absolute `http(s)` URL,
  /// such as the address of a Flutter web app served from another port
  /// (`http://localhost:5050/`). Only this configuration decides it: no
  /// request parameter can send the browser elsewhere (no open redirect).
  ///
  /// Throws an [ArgumentError] when [url] is neither.
  OAuth2LoginConfigurer defaultSuccessUrl(
    String url, {
    bool alwaysUse = false,
  }) {
    _defaultSuccessUrl = _checkedRedirect(url);
    _alwaysUseDefaultSuccessUrl = alwaysUse;
    return this;
  }

  /// Sets where the browser goes after a failed login; the login page
  /// with `?error` by default.
  ///
  /// Throws an [ArgumentError] when [url] is not a path or an absolute
  /// `http(s)` URL.
  OAuth2LoginConfigurer failureUrl(String url) {
    _failureUrl = _checkedRedirect(url);
    return this;
  }

  /// Answers successful logins with [handler] instead of the redirect.
  OAuth2LoginConfigurer successHandler(AuthenticationSuccessHandler handler) {
    _successHandler = handler;
    return this;
  }

  /// Answers failed logins with [handler] instead of the redirect.
  OAuth2LoginConfigurer failureHandler(AuthenticationFailureHandler handler) {
    _failureHandler = handler;
    return this;
  }

  /// Sets the path of the provider's callbacks, `/login/oauth2/code/*`
  /// by default; the same as `redirectionEndpoint((r) => r.baseUri(url))`.
  OAuth2LoginConfigurer loginProcessingUrl(String url) {
    _redirection._baseUri = url;
    return this;
  }

  /// Uses [repository] instead of the `ClientRegistrationRepository`
  /// bean.
  OAuth2LoginConfigurer clientRegistrationRepository(
    ClientRegistrationRepository repository,
  ) {
    _clientRegistrationRepository = repository;
    return this;
  }

  /// Keeps the tokens of the logins in [repository] instead of the
  /// `OAuth2AuthorizedClientRepository` bean.
  OAuth2LoginConfigurer authorizedClientRepository(
    OAuth2AuthorizedClientRepository repository,
  ) {
    _authorizedClientRepository = repository;
    return this;
  }

  /// Keeps the tokens of the logins in [service] (by user name), instead
  /// of the beans.
  OAuth2LoginConfigurer authorizedClientService(
    OAuth2AuthorizedClientService service,
  ) {
    _authorizedClientRepository =
        AuthenticatedPrincipalOAuth2AuthorizedClientRepository(service);
    return this;
  }

  /// Checks the ID tokens of OpenID Connect logins with [decoder] instead
  /// of the `OidcIdTokenDecoder` bean (an [OidcIdTokenDecoderFactory],
  /// which verifies the signature with the provider's keys).
  ///
  /// Spring has no such method: there, the decoder is a
  /// `JwtDecoderFactory<ClientRegistration>` bean.
  OAuth2LoginConfigurer idTokenDecoder(OidcIdTokenDecoder decoder) {
    _idTokenDecoder = decoder;
    return this;
  }

  /// Configures the start of the logins
  /// (`/oauth2/authorization/{registrationId}`).
  OAuth2LoginConfigurer authorizationEndpoint(
    Customizer<AuthorizationEndpointConfig> customizer,
  ) {
    customizer(_authorization);
    return this;
  }

  /// Configures the callback the provider redirects to.
  OAuth2LoginConfigurer redirectionEndpoint(
    Customizer<RedirectionEndpointConfig> customizer,
  ) {
    customizer(_redirection);
    return this;
  }

  /// Configures the exchange of the code at the provider's token
  /// endpoint.
  OAuth2LoginConfigurer tokenEndpoint(
    Customizer<TokenEndpointConfig> customizer,
  ) {
    customizer(_token);
    return this;
  }

  /// Configures how the user is loaded and which authorities they get.
  OAuth2LoginConfigurer userInfoEndpoint(
    Customizer<UserInfoEndpointConfig> customizer,
  ) {
    customizer(_userInfo);
    return this;
  }

  static String _checkedRedirect(String url) {
    final path = url.startsWith('/') && !url.startsWith('//');
    final absolute = RegExp(
      r'^https?://[^/\\]',
      caseSensitive: false,
    ).hasMatch(url);
    if (!path && !absolute) {
      throw ArgumentError.value(
        url,
        'url',
        "must start with '/' or with 'http(s)://'",
      );
    }
    return url;
  }

  _OAuth2Login _build(
    HttpSecurity http, {
    required RequestCache requestCache,
    required SessionAuthenticationStrategy sessionStrategy,
    required SecurityContextRepository securityContextRepository,
    required ApplicationEventPublisher? eventPublisher,
    required bool formLoginEnabled,
  }) {
    final registrations =
        _clientRegistrationRepository ??
        http._bean<ClientRegistrationRepository>() ??
        (throw StateError(
          'oauth2Login() needs a ClientRegistrationRepository: set '
          'spring.security.oauth2.client.registration.* properties, declare '
          'a bean, or call oauth2Login((login) => '
          'login.clientRegistrationRepository(...))',
        ));
    // The application's transport (the RestClient starter's, with its
    // allowed addresses); a platform one only for an HttpSecurity built
    // without the beans.
    final beanTransport = http._bean<HttpTransport>();
    HttpTransport? transport;
    HttpTransport transportOrDefault() =>
        transport ??= beanTransport ?? platformHttpTransport();
    final tokenClient =
        _token._client ??
        http
            ._bean<
              OAuth2AccessTokenResponseClient<
                OAuth2AuthorizationCodeGrantRequest
              >
            >() ??
        RestClientAuthorizationCodeTokenResponseClient(transportOrDefault());
    final userService =
        _userInfo._userService ??
        http._bean<OAuth2UserService<OAuth2UserRequest, OAuth2User>>() ??
        DefaultOAuth2UserService(transportOrDefault());
    final oidcUserService =
        _userInfo._oidcUserService ??
        http._bean<OAuth2UserService<OidcUserRequest, OidcUser>>() ??
        OidcUserService(transportOrDefault());
    final mapper =
        _userInfo._authoritiesMapper ??
        http._bean<GrantedAuthoritiesMapper>() ??
        const NullAuthoritiesMapper();
    // The signature is always checked: the bean (the security starter's
    // factory, or the OAuth2 client's JWK Set decoder) or a factory.
    final decoder =
        _idTokenDecoder ??
        http._bean<OidcIdTokenDecoder>() ??
        OidcIdTokenDecoderFactory(
          // Without the beans, the default fetcher: the JWK Set's host only.
          fetcher: beanTransport == null
              ? null
              : transportJwkFetcher(beanTransport),
        );
    final authorizedClients =
        _authorizedClientRepository ??
        http._bean<OAuth2AuthorizedClientRepository>() ??
        AuthenticatedPrincipalOAuth2AuthorizedClientRepository(
          http._bean<OAuth2AuthorizedClientService>() ??
              InMemoryOAuth2AuthorizedClientService(registrations),
        );
    final requestRepository =
        _authorization._repository ??
        CookieOAuth2AuthorizationRequestRepository(
          signer: http._cookieSigner,
          cookiePath: http._cookiePath,
        );
    final baseUri = _authorization._baseUri;
    final resolver =
        _authorization._resolver ??
        DefaultOAuth2AuthorizationRequestResolver(
          registrations,
          authorizationRequestBaseUri: baseUri,
          contextPath: http.contextPath,
        );
    final loginPage = _loginPage ?? '/login';
    final links = _OAuth2LoginLinks(registrations, baseUri);
    final loginUrlEntryPoint = LoginUrlAuthenticationEntryPoint(
      loginPage,
      contextPath: http.contextPath,
    );
    return (
      redirectFilter: OAuth2AuthorizationRequestRedirectFilter(
        resolver,
        authorizationRequestRepository: requestRepository,
      ),
      loginFilter: OAuth2LoginAuthenticationFilter(
        registrations,
        authorizedClients,
        ProviderManager([
          OAuth2LoginAuthenticationProvider(
            tokenClient,
            userService,
            authoritiesMapper: mapper,
          ),
          OidcAuthorizationCodeAuthenticationProvider(
            tokenClient,
            oidcUserService,
            idTokenDecoder: decoder,
            authoritiesMapper: mapper,
          ),
        ], eventPublisher: http._bean<AuthenticationEventPublisher>()),
        filterProcessesUrl: _redirection._baseUri,
        authorizationRequestRepository: requestRepository,
        successHandler:
            _successHandler ??
            SavedRequestAwareAuthenticationSuccessHandler(
              requestCache: requestCache,
              defaultTargetUrl: _defaultSuccessUrl ?? '/',
              alwaysUseDefaultTargetUrl: _alwaysUseDefaultSuccessUrl,
              contextPath: http.contextPath,
            ),
        failureHandler:
            _failureHandler ??
            SimpleUrlAuthenticationFailureHandler(
              _failureUrl ?? '$loginPage?error',
              contextPath: http.contextPath,
            ),
        sessionStrategy: sessionStrategy,
        securityContextRepository: securityContextRepository,
        eventPublisher: eventPublisher,
      ),
      entryPoint: _loginPage == null
          ? _OAuth2LoginEntryPoint(
              links,
              loginUrlEntryPoint,
              loginPage: loginPage,
              contextPath: http.contextPath,
              formLoginEnabled: formLoginEnabled,
            )
          : loginUrlEntryPoint,
      links: links,
    );
  }
}

typedef _OAuth2Login = ({
  OAuth2AuthorizationRequestRedirectFilter redirectFilter,
  OAuth2LoginAuthenticationFilter loginFilter,
  AuthenticationEntryPoint entryPoint,
  _OAuth2LoginLinks links,
});

/// The settings of the start of OAuth 2.0 logins, in
/// `oauth2Login((l) => l.authorizationEndpoint(...))`.
///
/// Spring (Java): `OAuth2LoginConfigurer.AuthorizationEndpointConfig`.
final class AuthorizationEndpointConfig {
  AuthorizationEndpointConfig._();

  String _baseUri = DefaultOAuth2AuthorizationRequestResolver
      .defaultAuthorizationRequestBaseUri;
  OAuth2AuthorizationRequestRepository? _repository;
  OAuth2AuthorizationRequestResolver? _resolver;

  /// Sets the path a login starts at, followed by the registration id;
  /// `/oauth2/authorization` by default.
  AuthorizationEndpointConfig baseUri(String uri) {
    _baseUri = uri;
    return this;
  }

  /// Keeps the authorization requests in [repository] instead of the
  /// session.
  AuthorizationEndpointConfig authorizationRequestRepository(
    OAuth2AuthorizationRequestRepository repository,
  ) {
    _repository = repository;
    return this;
  }

  /// Builds the authorization requests with [resolver], for example to
  /// add parameters for the provider's page.
  AuthorizationEndpointConfig authorizationRequestResolver(
    OAuth2AuthorizationRequestResolver resolver,
  ) {
    _resolver = resolver;
    return this;
  }
}

/// The settings of the provider's callback, in
/// `oauth2Login((l) => l.redirectionEndpoint(...))`.
///
/// Spring (Java): `OAuth2LoginConfigurer.RedirectionEndpointConfig`.
final class RedirectionEndpointConfig {
  RedirectionEndpointConfig._();

  String _baseUri = OAuth2LoginAuthenticationFilter.defaultFilterProcessesUri;

  /// Sets the path pattern of the callbacks, `/login/oauth2/code/*` by
  /// default. The registrations' `redirect-uri` must point there.
  RedirectionEndpointConfig baseUri(String uri) {
    _baseUri = uri;
    return this;
  }
}

/// The settings of the code exchange, in
/// `oauth2Login((l) => l.tokenEndpoint(...))`.
///
/// Spring (Java): `OAuth2LoginConfigurer.TokenEndpointConfig`.
final class TokenEndpointConfig {
  TokenEndpointConfig._();

  OAuth2AccessTokenResponseClient<OAuth2AuthorizationCodeGrantRequest>? _client;

  /// Exchanges the codes with [client] instead of the bean (or a
  /// [RestClientAuthorizationCodeTokenResponseClient] on the `HttpTransport`).
  TokenEndpointConfig accessTokenResponseClient(
    OAuth2AccessTokenResponseClient<OAuth2AuthorizationCodeGrantRequest> client,
  ) {
    _client = client;
    return this;
  }
}

/// The settings of the user of a login, in
/// `oauth2Login((l) => l.userInfoEndpoint(...))`.
///
/// Spring (Java): `OAuth2LoginConfigurer.UserInfoEndpointConfig`.
final class UserInfoEndpointConfig {
  UserInfoEndpointConfig._();

  OAuth2UserService<OAuth2UserRequest, OAuth2User>? _userService;
  OAuth2UserService<OidcUserRequest, OidcUser>? _oidcUserService;
  GrantedAuthoritiesMapper? _authoritiesMapper;

  /// Loads the users of OAuth 2.0 logins (without `openid`) with
  /// [service].
  UserInfoEndpointConfig userService(
    OAuth2UserService<OAuth2UserRequest, OAuth2User> service,
  ) {
    _userService = service;
    return this;
  }

  /// Loads the users of OpenID Connect logins with [service].
  UserInfoEndpointConfig oidcUserService(
    OAuth2UserService<OidcUserRequest, OidcUser> service,
  ) {
    _oidcUserService = service;
    return this;
  }

  /// Maps the authorities of the users with [mapper], such as the
  /// provider's roles to `ROLE_*`.
  UserInfoEndpointConfig userAuthoritiesMapper(
    GrantedAuthoritiesMapper mapper,
  ) {
    _authoritiesMapper = mapper;
    return this;
  }
}

// The logins the login page lists: the path that starts each and the
// client name, for the authorization_code registrations of an in-memory
// repository (Spring lists those of an Iterable repository). Resolved at
// first use (a registration may be discovered then), kept once every
// registration resolved.
final class _OAuth2LoginLinks {
  _OAuth2LoginLinks(this._repository, String baseUri)
    : _baseUri = baseUri.endsWith('/')
          ? baseUri.substring(0, baseUri.length - 1)
          : baseUri;

  final ClientRegistrationRepository _repository;
  final String _baseUri;
  Map<String, String>? _resolved;

  Future<Map<String, String>> resolve() async {
    final cached = _resolved;
    if (cached != null) {
      return cached;
    }
    final repository = _repository;
    if (repository is! InMemoryClientRegistrationRepository) {
      return _resolved = const {};
    }
    final links = <String, String>{};
    var complete = true;
    for (final id in repository.registrationIds) {
      final url = '$_baseUri/${Uri.encodeComponent(id)}';
      try {
        final registration = await repository.findByRegistrationId(id);
        if (registration != null &&
            registration.authorizationGrantType ==
                AuthorizationGrantType.authorizationCode) {
          links[url] = registration.clientName;
        }
      } on Object {
        // The provider cannot be discovered now: listed by its id, and
        // tried again next time.
        complete = false;
        links[url] = id;
      }
    }
    final result = Map<String, String>.unmodifiable(links);
    if (complete) {
      _resolved = result;
    }
    return result;
  }
}

// The entry point of oauth2Login() without a login page of its own: with
// exactly one registration, and no form login, a browser goes straight
// to the provider (not a script, and not the login page itself);
// otherwise to the login page. Spring's OAuth2LoginConfigurer
// getLoginEntryPoint.
final class _OAuth2LoginEntryPoint implements AuthenticationEntryPoint {
  _OAuth2LoginEntryPoint(
    this._links,
    this._loginPage, {
    required String loginPage,
    required this.contextPath,
    required this.formLoginEnabled,
  }) : _defaultLoginPage = AndRequestMatcher([
         OrRequestMatcher([
           PathPatternRequestMatcher(loginPage),
           PathPatternRequestMatcher('/favicon.ico'),
         ]),
         _browserMatcher,
       ]);

  final _OAuth2LoginLinks _links;
  final AuthenticationEntryPoint _loginPage;
  final String contextPath;
  final bool formLoginEnabled;
  final RequestMatcher _defaultLoginPage;

  @override
  Future<void> commence(
    ServerHttpRequest request,
    ServerHttpResponse response,
    AuthenticationException authException,
  ) async {
    if (!formLoginEnabled &&
        !_xhrMatcher.matches(request) &&
        !_defaultLoginPage.matches(request)) {
      final links = await _links.resolve();
      if (links.length == 1) {
        return await sendRedirect(
          response,
          '$contextPath${links.keys.single}',
        );
      }
    }
    await _loginPage.commence(request, response, authException);
  }
}
