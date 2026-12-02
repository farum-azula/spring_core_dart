# Spring Data

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `spring-data-cassandra` | out (integration), proposed: An integration with Cassandra, which the port has no client for. |  |  |  |  |  |
| `spring-data-commons` | in | 54 / 196 | 142 | 0 | 208 / 346 | 0 / 0 |
| `spring-data-couchbase` | out (integration), proposed: An integration with Couchbase, which the port has no client for. |  |  |  |  |  |
| `spring-data-elasticsearch` | out (integration), proposed: An integration with Elasticsearch, which the port has no client for. |  |  |  |  |  |
| `spring-data-envers` | out (differs), decided (roadmap/spring_boot_starter_data.md): Hibernate Envers, of JPA; the port follows Spring Data JDBC's model, not JPA. |  |  |  |  |  |
| `spring-data-jdbc` | in | 22 / 25 | 3 | 0 | 135 / 186 | 0 / 0 |
| `spring-data-jpa` | out (differs), decided (roadmap/spring_boot_starter_data.md): JPA, a Java API; the port follows Spring Data JDBC's model, not JPA. |  |  |  |  |  |
| `spring-data-keyvalue` | in | 0 / 23 | 23 | 0 | 0 / 0 | 0 / 0 |
| `spring-data-ldap` | out (integration), proposed: LDAP; no LDAP client in Dart. |  |  |  |  |  |
| `spring-data-mongodb` | in | 0 / 875 | 875 | 0 | 0 / 0 | 0 / 0 |
| `spring-data-neo4j` | out (integration), proposed: An integration with Neo4j, which the port has no client for. |  |  |  |  |  |
| `spring-data-r2dbc` | out (differs), proposed: Reactive database access. |  |  |  |  |  |
| `spring-data-redis` | in | 0 / 475 | 475 | 0 | 0 / 0 | 0 / 0 |
| `spring-data-relational` | in | 18 / 50 | 32 | 0 | 98 / 120 | 0 / 0 |
| `spring-data-rest-core` | in | 0 / 88 | 88 | 0 | 0 / 0 | 0 / 0 |
| `spring-data-rest-hal-explorer` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-data-rest-webmvc` | in | 0 / 111 | 111 | 0 | 0 / 0 | 0 / 0 |

## spring-data-commons

### Gap `org.springframework.data.annotation.ReadOnlyProperty`, planned in unplanned: A property read from the database but never written. (1)

- `org.springframework.data.annotation`: `ReadOnlyProperty`

### Gap `org.springframework.data.annotation.TypeAlias`, planned in roadmap/spring_boot_starter_data.md: The type alias stored with a Redis hash (and documents); with Redis, postponed indefinitely. Relational rows carry no type. (1)

- `org.springframework.data.annotation`: `TypeAlias`

### Gap `org.springframework.data.convert`, planned in roadmap/spring_boot_starter_data.md: Custom conversions (@ReadingConverter, @WritingConverter, property value converters) so an application maps its own types, planned "later". (27)

- `org.springframework.data.convert`: `ConverterBuilder`, `ConverterBuilder.ConverterAware`, `ConverterBuilder.ReadingConverterAware`, `ConverterBuilder.ReadingConverterBuilder`, `ConverterBuilder.WritingConverterAware`, `ConverterBuilder.WritingConverterBuilder`, `CustomConversions`, `CustomConversions.ConverterConfiguration`, `CustomConversions.ConverterRegistrationIntent`, `CustomConversions.ConverterRegistrationIntent.ConverterOrigin`, `CustomConversions.StoreConversions`, `PropertyValueConversionService`, `PropertyValueConversions`, `PropertyValueConverter`, `PropertyValueConverter.FunctionPropertyValueConverter`, `PropertyValueConverter.ObjectToObjectPropertyValueConverter`, `PropertyValueConverterFactory`, `PropertyValueConverterRegistrar`, `PropertyValueConverterRegistrar.ReadingConverterRegistrationBuilder`, `PropertyValueConverterRegistrar.WritingConverterRegistrationBuilder`, `ReadingConverter`, `SimplePropertyValueConversions`, `SimplePropertyValueConverterRegistry`, `ValueConversionContext`, `ValueConverter`, `ValueConverterRegistry`, `WritingConverter`

### Gap `org.springframework.data.domain.AbstractAggregateRoot`, planned in unplanned: Domain events of aggregates (@DomainEvents, @AfterDomainEventPublication, AbstractAggregateRoot), published when a repository saves the aggregate. (1)

- `org.springframework.data.domain`: `AbstractAggregateRoot`

### Gap `org.springframework.data.domain.AfterDomainEventPublication`, planned in unplanned: Domain events of aggregates, published when a repository saves the aggregate. (1)

- `org.springframework.data.domain`: `AfterDomainEventPublication`

### Gap `org.springframework.data.domain.DomainEvents`, planned in unplanned: Domain events of aggregates, published when a repository saves the aggregate. (1)

- `org.springframework.data.domain`: `DomainEvents`

### Gap `org.springframework.data.domain.Example`, planned in unplanned: Query by Example (Example, ExampleMatcher, QueryByExampleExecutor, FluentQuery), which SimpleJdbcRepository implements. (1)

- `org.springframework.data.domain`: `Example`

### Gap `org.springframework.data.domain.ExampleMatcher*`, planned in unplanned: Query by Example (Example, ExampleMatcher, QueryByExampleExecutor, FluentQuery), which SimpleJdbcRepository implements. (11)

- `org.springframework.data.domain`: `ExampleMatcher`, `ExampleMatcher.GenericPropertyMatcher`, `ExampleMatcher.GenericPropertyMatchers`, `ExampleMatcher.MatchMode`, `ExampleMatcher.MatcherConfigurer`, `ExampleMatcher.NoOpPropertyValueTransformer`, `ExampleMatcher.NullHandler`, `ExampleMatcher.PropertySpecifier`, `ExampleMatcher.PropertySpecifiers`, `ExampleMatcher.PropertyValueTransformer`, `ExampleMatcher.StringMatcher`

### Gap `org.springframework.data.domain.*ScrollPosition*`, planned in unplanned: Scrolling (ScrollPosition, offset and keyset positions, Window, WindowIterator) as a repository method parameter and result. (4)

- `org.springframework.data.domain`: `KeysetScrollPosition`, `OffsetScrollPosition`, `ScrollPosition`, `ScrollPosition.Direction`

### Gap `org.springframework.data.domain.Limit*`, planned in unplanned: Limit, a repository method parameter limiting the results (findByTitle(String, Limit)); the port limits with First/Top in the name or a Pageable. (3)

- `org.springframework.data.domain`: `Limit`, `Limit.Limited`, `Limit.Unlimited`

### Gap `org.springframework.data.domain.Persistable`, planned in unplanned: An entity deciding itself whether it is new (Persistable.isNew); the port's rule is IsNewStrategy's, by version and id. (1)

- `org.springframework.data.domain`: `Persistable`

### Gap `org.springframework.data.domain.Range*`, planned in roadmap/spring_boot_starter_data.md: Ranges of values with bounds, used by the Redis API (sorted sets); with Redis, postponed indefinitely. (3)

- `org.springframework.data.domain`: `Range`, `Range.Bound`, `Range.RangeBuilder`

### Gap `org.springframework.data.domain.Window`, planned in unplanned: Scrolling (ScrollPosition, offset and keyset positions, Window, WindowIterator) as a repository method parameter and result. (1)

- `org.springframework.data.domain`: `Window`

### Gap `org.springframework.data.geo`, planned in roadmap/spring_boot_starter_data.md: Geo shapes and distances, used by the Redis API (GEO commands; MongoDB's too); with Redis, postponed indefinitely. (15)

- `org.springframework.data.geo`: `Box`, `Circle`, `CustomMetric`, `Distance`, `GeoJacksonModule`, `GeoPage`, `GeoResult`, `GeoResults`, `Metric`, `Metrics`, `Point`, `Polygon`, `Shape`
- `org.springframework.data.geo.format`: `DistanceFormatter`, `PointFormatter`

### Gap `org.springframework.data.mapping.callback`, planned in unplanned: Entity callbacks (BeforeConvertCallback, BeforeSaveCallback, AfterConvertCallback...), beans called around each save, delete and load. (2)

- `org.springframework.data.mapping.callback`: `EntityCallback`, `EntityCallbacks`

### Gap `org.springframework.data.projection`, planned in unplanned: Projections of derived queries (interface and DTO projections, dynamic projections with a Class parameter); the port maps DTOs of @Query methods only, and a derived find must return the entity. (10)

- `org.springframework.data.projection`: `EntityProjection`, `EntityProjection.ContainerPropertyProjection`, `EntityProjection.ProjectionType`, `EntityProjection.PropertyProjection`, `EntityProjectionIntrospector`, `EntityProjectionIntrospector.ProjectionPredicate`, `ProjectionFactory`, `ProjectionInformation`, `SpelAwareProxyProjectionFactory`, `SpelAwareProxyProjectionFactory.SpelAwareProjectionInformation`

### Gap `org.springframework.data.repository.config.*Implementation*`, planned in unplanned: Custom repository implementations (a fragment interface and its Impl class mixed into the repository) and a repository base class of the application. (3)

- `org.springframework.data.repository.config`: `CustomRepositoryImplementationDetector`, `ImplementationDetectionConfiguration`, `ImplementationLookupConfiguration`

### Gap `org.springframework.data.repository.config.DefaultRepositoryBaseClass`, planned in unplanned: Custom repository implementations (a fragment interface and its Impl class mixed into the repository) and a repository base class of the application. (1)

- `org.springframework.data.repository.config`: `DefaultRepositoryBaseClass`

### Gap `org.springframework.data.repository.config.*Fragment*`, planned in unplanned: Custom repository implementations (a fragment interface and its Impl class mixed into the repository) and a repository base class of the application. (3)

- `org.springframework.data.repository.config`: `FragmentMetadata`, `RepositoryFragmentConfiguration`, `RepositoryFragmentConfigurationProvider`

### Gap `org.springframework.data.repository.config.*NamedQueries*`, planned in unplanned: Named queries (a properties file of queries, @Query(name)); a @Query holds its text. (2)

- `org.springframework.data.repository.config`: `NamedQueriesBeanDefinitionBuilder`, `PropertiesBasedNamedQueriesFactoryBean`

### Gap `org.springframework.data.repository.core.NamedQueries`, planned in unplanned: Named queries (a properties file of queries, @Query(name)); a @Query holds its text. (1)

- `org.springframework.data.repository.core`: `NamedQueries`

### Gap `org.springframework.data.repository.core.RepositoryMethodContext*`, planned in unplanned: The repository method being called, for custom repository implementations (fragments). (2)

- `org.springframework.data.repository.core`: `RepositoryMethodContext`, `RepositoryMethodContextHolder`

### Gap `org.springframework.data.repository.core.support.DefaultRepositoryMethodContext`, planned in unplanned: The repository method being called, for custom repository implementations (fragments). (1)

- `org.springframework.data.repository.core.support`: `DefaultRepositoryMethodContext`

### Gap `org.springframework.data.repository.core.support.EventPublishingRepositoryProxyPostProcessor`, planned in unplanned: Domain events of aggregates, published when a repository saves the aggregate. (1)

- `org.springframework.data.repository.core.support`: `EventPublishingRepositoryProxyPostProcessor`

### Gap `org.springframework.data.repository.core.support.*Fragment*`, planned in unplanned: Custom repository implementations (a fragment interface and its Impl class mixed into the repository). (10)

- `org.springframework.data.repository.core.support`: `FragmentNotImplementedException`, `RepositoryComposition.RepositoryFragments`, `RepositoryFactoryBeanSupport.FragmentCreationContext`, `RepositoryFactoryBeanSupport.RepositoryFragmentsFunction`, `RepositoryFragment`, `RepositoryFragment.ImplementedRepositoryFragment`, `RepositoryFragment.StructuralRepositoryFragment`, `RepositoryFragmentsContributor`, `RepositoryFragmentsFactoryBean`, `UnsupportedFragmentException`

### Gap `org.springframework.data.repository.core.support.IncompleteRepositoryCompositionException`, planned in unplanned: Custom repository implementations (a fragment interface and its Impl class mixed into the repository). (1)

- `org.springframework.data.repository.core.support`: `IncompleteRepositoryCompositionException`

### Gap `org.springframework.data.repository.core.support.PropertiesBasedNamedQueries`, planned in unplanned: Named queries (a properties file of queries, @Query(name)); a @Query holds its text. (1)

- `org.springframework.data.repository.core.support`: `PropertiesBasedNamedQueries`

### Gap `org.springframework.data.repository.core.support.RepositoryComposition*`, planned in unplanned: Custom repository implementations (a fragment interface and its Impl class mixed into the repository). (1)

- `org.springframework.data.repository.core.support`: `RepositoryComposition`

### Gap `org.springframework.data.repository.init`, planned in unplanned: Repository populators (initial data read from JSON resources through the repositories); spring.sql.init and migrations load SQL only. (8)

- `org.springframework.data.repository.init`: `AbstractRepositoryPopulatorFactoryBean`, `JacksonRepositoryPopulatorFactoryBean`, `JacksonResourceReader`, `RepositoriesPopulatedEvent`, `RepositoryPopulator`, `ResourceReader`, `ResourceReader.Type`, `ResourceReaderRepositoryPopulator`

### Gap `org.springframework.data.repository.query.FluentQuery*`, planned in unplanned: Query by Example (Example, ExampleMatcher, QueryByExampleExecutor, FluentQuery), which SimpleJdbcRepository implements. (2)

- `org.springframework.data.repository.query`: `FluentQuery`, `FluentQuery.FetchableFluentQuery`

### Gap `org.springframework.data.repository.query.*QueryByExampleExecutor`, planned in unplanned: Query by Example (Example, ExampleMatcher, QueryByExampleExecutor, FluentQuery), which SimpleJdbcRepository implements. (2)

- `org.springframework.data.repository.query`: `ListQueryByExampleExecutor`, `QueryByExampleExecutor`

### Gap `org.springframework.data.repository.support.DomainClassConverter`, planned in unplanned: Converts a request's id (a path variable or parameter) into the entity, through its repository. (1)

- `org.springframework.data.repository.support`: `DomainClassConverter`

### Gap `org.springframework.data.spel`, planned in unplanned: EvaluationContextExtension, functions and variables added to the SpEL of every @Query (Spring Security's principal in queries); the port's expressions see the arguments, beans and the environment only. (5)

- `org.springframework.data.spel`: `EvaluationContextExtensionInformation.ExtensionTypeInformation`, `ExtensionAwareEvaluationContextProvider`
- `org.springframework.data.spel.spi`: `EvaluationContextExtension`, `ExtensionIdAware`, `Function`

### Gap `org.springframework.data.support.ExampleMatcherAccessor`, planned in unplanned: Query by Example (Example, ExampleMatcher, QueryByExampleExecutor, FluentQuery), which SimpleJdbcRepository implements. (1)

- `org.springframework.data.support`: `ExampleMatcherAccessor`

### Gap `org.springframework.data.support.PersistableIsNewStrategy`, planned in unplanned: An entity deciding itself whether it is new (Persistable.isNew); the port's rule is IsNewStrategy's, by version and id. (1)

- `org.springframework.data.support`: `PersistableIsNewStrategy`

### Gap `org.springframework.data.support.WindowIterator*`, planned in unplanned: Scrolling (ScrollPosition, offset and keyset positions, Window, WindowIterator) as a repository method parameter and result. (2)

- `org.springframework.data.support`: `WindowIterator`, `WindowIterator.WindowIteratorBuilder`

### Gap `org.springframework.data.web.JsonPath`, planned in unplanned: Projected request payloads (@ProjectedPayload interfaces read from JSON or XML by JsonPath or XPath). (1)

- `org.springframework.data.web`: `JsonPath`

### Gap `org.springframework.data.web.*Projecting*`, planned in unplanned: Projected request payloads (@ProjectedPayload interfaces read from JSON or XML by JsonPath or XPath). (3)

- `org.springframework.data.web`: `JsonProjectingMethodInterceptorFactory`, `ProjectingJacksonHttpMessageConverter`
- `org.springframework.data.web.config`: `ProjectingArgumentResolverRegistrar`

### Gap `org.springframework.data.web.*OffsetScrollPosition*`, planned in unplanned: Scrolling (ScrollPosition, offset and keyset positions, Window, WindowIterator) as a repository method parameter and result, and its web parameters. (4)

- `org.springframework.data.web`: `OffsetScrollPositionArgumentResolver`, `OffsetScrollPositionHandlerMethodArgumentResolver`, `OffsetScrollPositionHandlerMethodArgumentResolverSupport`
- `org.springframework.data.web.config`: `OffsetScrollPositionHandlerMethodArgumentResolverCustomizer`

### Gap `org.springframework.data.web.ProjectedPayload`, planned in unplanned: Projected request payloads (@ProjectedPayload interfaces read from JSON or XML by JsonPath or XPath). (1)

- `org.springframework.data.web`: `ProjectedPayload`

### Gap `org.springframework.data.web.ProxyingHandlerMethodArgumentResolver`, planned in unplanned: Projected request payloads (@ProjectedPayload interfaces read from JSON or XML by JsonPath or XPath). (1)

- `org.springframework.data.web`: `ProxyingHandlerMethodArgumentResolver`

### Found types with members missing (34)

- `org.springframework.data.annotation.Reference`, 2 of 2: `to`, `value`
- `org.springframework.data.auditing.AuditingHandler`, 2 of 5: `afterPropertiesSet`, `from`
- `org.springframework.data.auditing.CurrentDateTimeProvider` (Dart `DateTimeProvider`), 1 of 2: `INSTANCE`
- `org.springframework.data.auditing.IsNewAwareAuditingHandler` (Dart `AuditingHandler`), 2 of 2: `from`, `markAudited`
- `org.springframework.data.convert.EntityConverter`, 2 of 2: `getConversionService`, `getMappingContext`
- `org.springframework.data.core.PropertyReferenceException`, 3 of 5: `getBaseProperty`, `getType`, `hasDeeperResolutionDepthThan`
- `org.springframework.data.domain.PageRequest`, 3 of 8: `ofSize`, `previous`, `withSort`
- `org.springframework.data.domain.Pageable`, 5 of 17: `getSortOr`, `ofSize`, `toLimit`, `toOptional`, `toScrollPosition`
- `org.springframework.data.domain.Slice`, 3 of 16: `getPageable`, `nextOrLastPageable`, `previousOrFirstPageable`
- `org.springframework.data.domain.Sort`, 6 of 13: `DEFAULT_DIRECTION`, `doReverse`, `getOrderFor`, `isEmpty`, `iterator`, `reverse`
- `org.springframework.data.domain.Sort$Direction` (Dart `Direction`), 3 of 6: `fromOptionalString`, `isAscending`, `isDescending`
- `org.springframework.data.domain.Sort$Order` (Dart `SortOrder`), 7 of 17: `by`, `nullsFirst`, `nullsLast`, `nullsNative`, `reverse`, `withProperties`, `withProperty`
- `org.springframework.data.mapping.PersistentEntity`, 24 of 31: `doWithAll`, `doWithAssociations`, `doWithProperties`, `findAnnotation`, `getIdentifierAccessor`, `getInstanceCreatorMetadata`, `getName`, `getPersistentProperties`, `getPersistentProperty`, `getPropertyAccessor`, `getPropertyPathAccessor`, `getRequiredAnnotation`, `getRequiredIdProperty`, `getRequiredPersistentProperty`, `getRequiredVersionProperty`, `getTransientProperty`, `getTypeAlias`, `getTypeInformation`, `isAnnotationPresent`, `isCreatorArgument`, `isImmutable`, `isNew`, `isTransient`, `requiresPropertyPopulation`
- `org.springframework.data.mapping.PersistentProperty`, 36 of 40: `findAnnotation`, `findPropertyOrOwnerAnnotation`, `getAccessorForOwner`, `getActualType`, `getAssociation`, `getAssociationTargetType`, `getAssociationTargetTypeInformation`, `getComponentType`, `getField`, `getGetter`, `getMapValueType`, `getPersistentEntityTypeInformation`, `getRawType`, `getRequiredAnnotation`, `getRequiredAssociation`, `getRequiredField`, `getRequiredGetter`, `getRequiredSetter`, `getRequiredWither`, `getSetter`, `getSpelExpression`, `getTypeInformation`, `getWither`, `hasActualTypeAnnotation`, `isAnnotationPresent`, `isArray`, `isAssociation`, `isCollectionLike`, `isEntity`, `isIdProperty`, `isImmutable`, `isMap`, `isReadable`, `isTransient`, `isVersionProperty`, `usePropertyAccess`
- `org.springframework.data.mapping.PersistentPropertyAccessor` (Dart `EntityConverter`), 3 of 3: `getBean`, `getProperty`, `setProperty`
- `org.springframework.data.mapping.context.MappingContext` (Dart `RelationalMappingContext`), 5 of 7: `findPersistentPropertyPaths`, `getManagedTypes`, `getPersistentEntities`, `getPersistentPropertyPath`, `hasPersistentEntityFor`
- `org.springframework.data.repository.ListPagingAndSortingRepository`, 1 of 1: `findAll`
- `org.springframework.data.repository.PagingAndSortingRepository`, 1 of 1: `findAll`
- `org.springframework.data.repository.core.support.RepositoryFactoryBeanSupport` (Dart `InvocationHandlerFactory`), 25 of 25: `addRepositoryFactoryCustomizer`, `afterPropertiesSet`, `createDefaultEvaluationContextProvider`, `createRepositoryFactory`, `getEntityInformation`, `getObject`, `getObjectType`, `getPersistentEntity`, `getQueryMethods`, `getRepositoryFragmentsContributor`, `getRepositoryInformation`, `setApplicationEventPublisher`, `setBeanClassLoader`, `setBeanFactory`, `setCustomImplementation`, `setEnvironment`, `setEvaluationContextProvider`, `setExposeMetadata`, `setLazyInit`, `setMappingContext`, `setNamedQueries`, `setQueryLookupStrategyKey`, `setRepositoryBaseClass`, `setRepositoryFragments`, `setRepositoryFragmentsFunction`
- `org.springframework.data.repository.core.support.RepositoryFactorySupport` (Dart `RepositoryFactory`), 22 of 25: `addInvocationListener`, `addQueryCreationListener`, `addRepositoryProxyPostProcessor`, `getEntityInformation`, `getProjectionFactory`, `getQueryLookupStrategy`, `getQueryMethods`, `getRepository`, `getRepositoryBaseClass`, `getRepositoryFragments`, `getRepositoryInformation`, `getRepositoryMetadata`, `getTargetRepository`, `getTargetRepositoryViaReflection`, `instantiateClass`, `setBeanClassLoader`, `setEvaluationContextProvider`, `setExposeMetadata`, `setNamedQueries`, `setQueryLookupStrategyKey`, `setRepositoryBaseClass`, `validate`
- `org.springframework.data.repository.query.QueryMethod`, 13 of 15: `getDomainClass`, `getEntityInformation`, `getNamedQueryName`, `getResultProcessor`, `getReturnedObjectType`, `isCollectionQuery`, `isModifyingQuery`, `isPageQuery`, `isQueryForEntity`, `isScrollQuery`, `isSearchQuery`, `isSliceQuery`, `isStreamQuery`
- `org.springframework.data.repository.query.ResultProcessor` (Dart `QueryResultMapper`), 3 of 3: `getReturnedType`, `processResult`, `withDynamicProjection`
- `org.springframework.data.repository.query.parser.Part`, 2 of 4: `getNumberOfArguments`, `shouldIgnoreCase`
- `org.springframework.data.repository.query.parser.Part$Type` (Dart `PartType`), 12 of 32: `AFTER`, `ALL_KEYWORDS`, `BEFORE`, `EXISTS`, `IS_EMPTY`, `IS_NOT_EMPTY`, `NEAR`, `REGEX`, `WITHIN`, `extractProperty`, `fromProperty`, `getNumberOfArguments`
- `org.springframework.data.repository.query.parser.PartTree`, 8 of 11: `getMaxResults`, `getResultLimit`, `isCountProjection`, `isDelete`, `isDistinct`, `isExistsProjection`, `isLimiting`, `iterator`
- `org.springframework.data.repository.query.parser.PartTree$OrPart` (Dart `OrPart`), 1 of 1: `iterator`
- `org.springframework.data.spel.EvaluationContextProvider` (Dart `QueryExpressionContext`), 2 of 2: `DEFAULT`, `getEvaluationContext`
- `org.springframework.data.web.PageableArgumentResolver` (Dart `WebPaging`), 1 of 1: `resolveArgument`
- `org.springframework.data.web.PageableDefault`, 1 of 5: `value`
- `org.springframework.data.web.PageableHandlerMethodArgumentResolver` (Dart `WebPaging`), 2 of 2: `resolveArgument`, `supportsParameter`
- `org.springframework.data.web.SortArgumentResolver` (Dart `WebPaging`), 1 of 1: `resolveArgument`
- `org.springframework.data.web.SortDefault`, 3 of 5: `caseSensitive`, `nullHandling`, `value`
- `org.springframework.data.web.SortDefault$SortDefaults` (Dart `SortDefault`), 1 of 1: `value`
- `org.springframework.data.web.SortHandlerMethodArgumentResolver` (Dart `WebPaging`), 2 of 2: `resolveArgument`, `supportsParameter`

### Left out

- **generator** (169)
  - `org.springframework.data.annotation.AccessType*` (2, proposed): Field or property access of a persistent property; the generated EntityIntrospection reads and writes each property itself.
  - `org.springframework.data.annotation.Immutable` (1, proposed): Marks an immutable entity; the generator sees final fields and copies the entity (EntityConverter.withValues).
  - `org.springframework.data.annotation.Persistent` (1, proposed): A meta-annotation of persistent types; the generator knows the entities from @Table and the repositories.
  - `org.springframework.data.annotation.QueryAnnotation` (1, proposed): A meta-annotation of query annotations; the generator reads @Query and @Procedure.
  - `org.springframework.data.aot` (9, proposed): Ahead-of-time processing for native images; the generator is the port's AOT.
  - `org.springframework.data.auditing.config` (3, proposed): How the attributes of @EnableJdbcAuditing are read at startup; the generator reads @EnableDataAuditing.
  - `org.springframework.data.convert.DtoInstantiatingConverter` (1, proposed): Instantiates DTO projections by reflection; the generator writes how each DTO of a @Query is created.
  - `org.springframework.data.core.PropertyPath*` (2, proposed): Property paths of derived queries, parsed and checked against the entity at build time (a wrong name is a build error).
  - `org.springframework.data.domain.ManagedTypes` (1, proposed): The entity types found at startup; the generator lists them at build time.
  - `org.springframework.data.expression` (5, proposed): Value expressions (SpEL and placeholders) of query methods; the build compiles the SpEL of a @Query to Dart (QueryText, QueryExpression) or leaves it to the interpreter.
  - `org.springframework.data.javapoet` (8, proposed): Java source generation of the AOT repositories; the generator writes Dart.
  - `org.springframework.data.mapping` (21, proposed): Entity metadata and property access, written by the generator at build time (EntityIntrospection, PersistentEntity, PersistentProperty).
  - `org.springframework.data.mapping.context` (4, proposed): The mapping context's machinery; the generator describes every entity at build time, RelationalMappingContext holds them.
  - `org.springframework.data.mapping.model` (27, proposed): Instantiation and property access of entities by reflection or generated bytecode; the generator writes each entity's create, get and write functions.
  - `org.springframework.data.repository.aot` (24, proposed): Ahead-of-time repositories written as Java source; the generator writes each repository at build time.
  - `org.springframework.data.repository.config` (17, proposed): Repository scanning and bean registration; the generator finds the repository interfaces and registers their generated classes at build time.
  - `org.springframework.data.repository.core` (6, proposed): Repository metadata (domain and id types, CRUD methods), written by the generator at build time.
  - `org.springframework.data.repository.core.support.*EntityInformation` (3, proposed): Entity information of a repository, written by the generator at build time.
  - `org.springframework.data.repository.core.support.*Metadata*` (4, proposed): Repository metadata, written by the generator at build time.
  - `org.springframework.data.repository.core.support.DefaultCrudMethods` (1, proposed): Repository metadata, written by the generator at build time.
  - `org.springframework.data.repository.core.support.MethodLookup*` (4, proposed): Routing a call to the method that implements it; the generated class implements every method of the interface.
  - `org.springframework.data.repository.core.support.RepositoryFactoryInformation` (1, proposed): Repository metadata, written by the generator at build time.
  - `org.springframework.data.repository.core.support.RepositoryProxyPostProcessor` (1, proposed): Post-processing of the repository proxy; the repository class is written at build time.
  - `org.springframework.data.repository.query` (19, proposed): Query methods' metadata, parameters and lookup, decided at build time (PartTree and QueryMethod constants in the generated class); a query that cannot be created is a build error.
  - `org.springframework.data.repository.query.parser.Part$IgnoreCaseType` (1, proposed): Whether a part ignores case; the port's Part.ignoreCase is a bool, checked against the property's type at build time.
  - `org.springframework.data.spel.ExpressionDependencies*` (2, proposed): Which beans and properties an expression uses, found at run time; the build compiles the expressions.
- **differs** (50)
  - `org.springframework.data.annotation.PersistenceCreator` (1, proposed): Chooses the constructor or factory method an entity is created with; an entity is created through its public unnamed constructor, which the build checks (conversions go in a named constructor or a factory of the application).
  - `org.springframework.data.auditing.Reactive*` (2, proposed): Reactive auditing (Reactor); the port's AuditorAware.getCurrentAuditor may return a Future.
  - `org.springframework.data.*BeanDefinitionParser` (5, proposed): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.data.config` (5, proposed): Helpers of the XML namespace; repositories are found by the generator and configured in Dart and properties.
  - `org.springframework.data.*Reactive*` (18, proposed): Reactive APIs (Reactor); the port's data API is asynchronous with Future and Stream, in one style (scope.yaml leaves the reactive stacks, spring-data-r2dbc and spring-webflux, out).
  - `org.springframework.data.domain.Auditable` (1, proposed): An entity interface with audit properties; the port marks audit properties with @CreatedDate, @CreatedBy, @LastModifiedDate and @LastModifiedBy.
  - `org.springframework.data.domain.ReactiveAuditorAware` (1, proposed): Reactive auditing (Reactor); the port's AuditorAware.getCurrentAuditor may return a Future.
  - `org.springframework.data.repository.NoRepositoryBean` (1, decided (roadmap/spring_boot_starter_data.md)): A generic repository interface is a base for others, never a bean, with no annotation.
  - `org.springframework.data.repository.RepositoryDefinition` (1, proposed): A repository without a repository supertype; a repository of the port extends DataRepository (or CrudRepository...), whose type arguments are the domain and id types.
  - `org.springframework.data.repository.config.RepositoryNameSpaceHandler` (1, proposed): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.data.repository.config.XmlRepositoryConfigurationSource` (1, proposed): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.data.repository.kotlin.*` (2, proposed): Kotlin coroutine repositories; every repository method of the port is asynchronous already (Future, Stream).
  - `org.springframework.data.repository.query.Param` (1, proposed): Names a query method parameter for a @Query; the build reads the Dart parameter names (each :name of the text is a parameter).
  - `org.springframework.data.repository.reactive.*` (2, proposed): Reactive repositories (Reactor, RxJava 3); the port's repositories return Future and Stream.
  - `org.springframework.data.util.Streamable` (1, proposed): An Iterable with stream methods as a repository result; the port's methods return List, Set, Iterable or Stream, and Dart's Iterable has map, where and the rest.
  - `org.springframework.data.web.PagedModel*` (2, proposed): A Page written in a stable JSON shape; the port writes a returned Page in this shape ({"content", "page"}) itself, with no PagedModel type.
  - `org.springframework.data.web.config.EnableSpringDataWebSupport` (1, proposed): Turns on Spring Data's web support; with the web and data starters, the generator adds the pagingArgumentResolvers bean and a Page is written in PagedModel's shape.
  - `org.springframework.data.web.config.EnableSpringDataWebSupport$PageSerializationMode` (1, proposed): How a Page is written (DIRECT or VIA_DTO); the port always writes PagedModel's shape (VIA_DTO).
  - `org.springframework.data.web.config.*HandlerMethodArgumentResolverCustomizer` (2, proposed): Customizers of the Pageable and Sort resolvers; the spring.data.web.* properties configure them, and a pagingArgumentResolvers bean of the application replaces them.
  - `org.springframework.data.web.config.SpringDataWebSettings` (1, proposed): The page serialization mode of @EnableSpringDataWebSupport; the port always writes PagedModel's shape.
- **internal** (40)
  - `org.springframework.data.auditing.AuditableBeanWrapper*` (2, proposed): Setting audit properties through bean wrappers; AuditingHandler sets them through the entity's generated introspection.
  - `org.springframework.data.auditing.AuditingHandlerSupport` (1, proposed): The base of AuditingHandler, which the port has as one class.
  - `org.springframework.data.auditing.MappingAuditableBeanWrapperFactory` (1, proposed): Setting audit properties through bean wrappers; AuditingHandler sets them through the entity's generated introspection.
  - `org.springframework.data.convert.*TypeInformationMapper` (4, proposed): Type hints that store converters write with documents and hashes; relational rows carry no type.
  - `org.springframework.data.convert.*TypeMapper` (2, proposed): Type hints that store converters write with documents and hashes; relational rows carry no type.
  - `org.springframework.data.convert.TypeAliasAccessor` (1, proposed): Type hints that store converters write with documents and hashes; relational rows carry no type.
  - `org.springframework.data.domain.AbstractPageRequest` (1, proposed): The base of PageRequest, which the port has as one class.
  - `org.springframework.data.repository.core.RepositoryCreationException` (1, proposed): Spring's exception for a repository that cannot be created; the port's build errors and startup checks report them.
  - `org.springframework.data.repository.core.support` (5, proposed): The repository factory's proxy plumbing; the generated class extends SimpleRepository and calls RepositoryOperations.
  - `org.springframework.data.repository.query.parser.AbstractQueryCreator` (1, proposed): The base of a store's query creation from a PartTree; each store turns the Criteria of a derived query into its own query (SQL for JdbcDataStore).
  - `org.springframework.data.repository.support.Repositories` (1, proposed): The repositories by domain type, looked up at startup; the bean factory serves the generated repository beans.
  - `org.springframework.data.repository.util.TxUtils` (1, proposed): The transaction manager's bean name of a repository; @Transactional(transactionManager) and @UseDataSource choose it.
  - `org.springframework.data.support.PageableExecutionUtils` (1, proposed): Builds a Page and counts only when needed, for custom implementations; the port's repositories build their pages, PageImpl takes the content and the total.
  - `org.springframework.data.support.PlaceholderResolver` (1, proposed): Placeholder resolution of query texts; the repository resolves the ${property} placeholders of a @Query through the Environment.
  - `org.springframework.data.util.BeanLookup` (1, proposed): Spring Data's lazy bean lookups; the bean factory serves.
  - `org.springframework.data.util.Lazy` (1, proposed): Spring Data's lazy value holder; Dart has late final fields.
  - `org.springframework.data.util.Pair` (1, proposed): Spring Data's pair of values; Dart has records.
  - `org.springframework.data.util.ParsingUtils` (1, proposed): Spring Data's string helpers (camel case splitting).
  - `org.springframework.data.util.Predicates` (1, proposed): Spring Data's predicate helpers.
  - `org.springframework.data.util.Version` (1, proposed): Spring Data's version numbers of libraries and the JVM.
  - `org.springframework.data.web.*HandlerMethodArgumentResolverSupport` (2, proposed): The base of the Pageable and Sort argument resolvers, which the port has as one class (WebPaging).
  - `org.springframework.data.web.config.EnableSpringDataWebSupport$*` (2, proposed): The registrars of @EnableSpringDataWebSupport; the generator adds the web support's beans.
  - `org.springframework.data.web.config.SpringDataJackson*` (6, proposed): Jackson modules writing a Page and geo types; the port writes a Page in PagedModel's shape itself.
  - `org.springframework.data.web.config.SpringDataWebConfiguration` (1, proposed): The configuration of the web support; the generator adds its beans.
- **integration** (60)
  - `org.springframework.data.convert.JMoleculesConverters` (1, proposed): Converters of jMolecules identifiers, a Java library.
  - `org.springframework.data.domain.Score` (1, proposed): Vector search in repositories (Vector, Score, Similarity, SearchResults), implemented by modules scope.yaml leaves out (JPA, MongoDB, Cassandra); neither JDBC nor Redis uses it. The port searches vectors through the AI starter's VectorStore.
  - `org.springframework.data.domain.ScoringFunction` (1, proposed): Vector search in repositories (Vector, Score, Similarity, SearchResults), implemented by modules scope.yaml leaves out (JPA, MongoDB, Cassandra); neither JDBC nor Redis uses it. The port searches vectors through the AI starter's VectorStore.
  - `org.springframework.data.domain.SearchResult*` (2, proposed): Vector search in repositories (Vector, Score, Similarity, SearchResults), implemented by modules scope.yaml leaves out (JPA, MongoDB, Cassandra); neither JDBC nor Redis uses it. The port searches vectors through the AI starter's VectorStore.
  - `org.springframework.data.domain.Similarity` (1, proposed): Vector search in repositories (Vector, Score, Similarity, SearchResults), implemented by modules scope.yaml leaves out (JPA, MongoDB, Cassandra); neither JDBC nor Redis uses it. The port searches vectors through the AI starter's VectorStore.
  - `org.springframework.data.domain.*Vector*` (2, proposed): Vector search in repositories (Vector, Score, Similarity, SearchResults), implemented by modules scope.yaml leaves out (JPA, MongoDB, Cassandra); neither JDBC nor Redis uses it. The port searches vectors through the AI starter's VectorStore.
  - `org.springframework.data.mapping.model.*FieldNamingStrategy` (5, proposed): Field naming of the document stores (MongoDB, Couchbase, Elasticsearch); relational stores take a NamingStrategy, which the port has.
  - `org.springframework.data.querydsl` (7, proposed): Querydsl, a Java query library.
  - `org.springframework.data.*Querydsl*` (20, proposed): Querydsl, a Java query library.
  - `org.springframework.data.repository.core.support.RepositoryInvocationMulticaster*` (2, proposed): Listeners of repository method calls, which feed Micrometer's repository metrics, a Java library.
  - `org.springframework.data.repository.core.support.RepositoryMethodInvocationListener*` (4, proposed): Listeners of repository method calls, which feed Micrometer's repository metrics, a Java library.
  - `org.springframework.data.repository.support` (5, proposed): Calling repository methods by reflection, the plumbing of Spring Data REST (scope.yaml leaves it out).
  - `org.springframework.data.util.QTypeContributor` (1, proposed): Querydsl's Q types, of a Java query library.
  - `org.springframework.data.web.*Hateoas*` (3, proposed): Spring HATEOAS (hypermedia representations), which the port does not follow.
  - `org.springframework.data.web.*ResourcesAssembler*` (4, proposed): Spring HATEOAS (hypermedia representations), which the port does not follow.
  - `org.springframework.data.web.XmlBeamHttpMessageConverter` (1, proposed): XMLBeam, a Java XML projection library.
- **jvm** (127)
  - `org.springframework.data.convert.Jsr310Converters*` (22, proposed): Converters between java.util.Date and java.time types; Dart has DateTime and Duration.
  - `org.springframework.data.core` (16, proposed): Property references from Java method references and Kotlin properties (read by lambda introspection), TypeInformation (Java generics by reflection) and the wrapper types of Java libraries.
  - `org.springframework.data.*.K*PropertyReference*` (4, proposed): Kotlin property references.
  - `org.springframework.data.*Kt` (6, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.data.*.K*PropertyPath*` (5, proposed): Kotlin property paths.
  - `org.springframework.data.crossstore` (6, proposed): Cross-store persistence of JPA entities, woven by AspectJ.
  - `org.springframework.data.domain.jaxb` (8, proposed): JAXB adapters of Page and Sort, Java's XML binding.
  - `org.springframework.data.history` (6, proposed): Revisions of entities, implemented by Spring Data Envers only, a Hibernate module scope.yaml leaves out.
  - `org.springframework.data.*.Kotlin*` (3, proposed): Kotlin reflection.
  - `org.springframework.data.projection.Accessor` (1, proposed): Run-time proxies of projection interfaces.
  - `org.springframework.data.projection.*MethodInterceptor*` (2, proposed): Run-time proxies of projection interfaces.
  - `org.springframework.data.projection.TargetAware` (1, proposed): Run-time proxies of projection interfaces.
  - `org.springframework.data.repository.cdi` (5, proposed): CDI (Jakarta Contexts and Dependency Injection), a Java EE container.
  - `org.springframework.data.repository.core.support.MethodInvocationValidator` (1, proposed): Checks of Java nullness annotations on repository methods; Dart's types are null safe.
  - `org.springframework.data.repository.history` (2, proposed): Revisions of entities, implemented by Spring Data Envers only, a Hibernate module scope.yaml leaves out.
  - `org.springframework.data.repository.init.Unmarshall*` (2, proposed): Populators of XML resources through Spring OXM (scope.yaml leaves spring-oxm out).
  - `org.springframework.data.repository.util` (5, proposed): Return types of Java libraries (Optional, Vavr, Guava, CompletableFuture, Reactor) a repository method may declare; the port's methods return Future and Stream.
  - `org.springframework.data.util` (32, proposed): Spring Data's reflection, class scanning, proxy, Java stream and lock utilities.

## spring-data-jdbc

### Gap `org.springframework.data.jdbc.core.convert.JdbcCustomConversions*`, planned in roadmap/spring_boot_starter_data.md: Custom conversions (@ReadingConverter, @WritingConverter) so an application maps its own types, planned "later". (2)

- `org.springframework.data.jdbc.core.convert`: `JdbcCustomConversions`, `JdbcCustomConversions.JdbcConverterConfigurer`

### Gap `org.springframework.data.jdbc.repository.support.ScrollDelegate`, planned in unplanned: Scrolling (ScrollPosition, offset and keyset positions, Window, WindowIterator) as a repository method parameter and result. (1)

- `org.springframework.data.jdbc.repository.support`: `ScrollDelegate`

### Found types with members missing (20)

- `org.springframework.data.jdbc.core.JdbcAggregateOperations` (Dart `DataStore`), 17 of 24: `delete`, `deleteAll`, `deleteAllById`, `deleteAllByQuery`, `existsById`, `findAll`, `findOne`, `getConverter`, `getDataAccessStrategy`, `getRowMapper`, `insertAll`, `save`, `saveAll`, `streamAll`, `streamAllByIds`, `updateAll`, `upsert`
- `org.springframework.data.jdbc.core.JdbcAggregateTemplate` (Dart `JdbcDataStore`), 19 of 27: `delete`, `deleteAll`, `deleteAllById`, `deleteAllByQuery`, `existsById`, `findAll`, `findOne`, `getDataAccessStrategy`, `getRowMapper`, `insertAll`, `save`, `saveAll`, `setApplicationContext`, `setEntityCallbacks`, `setEntityLifecycleEventsEnabled`, `streamAll`, `streamAllByIds`, `updateAll`, `upsert`
- `org.springframework.data.jdbc.core.convert.DataAccessStrategy` (Dart `DataStore`), 17 of 23: `acquireLockAll`, `acquireLockById`, `acquireLockByQuery`, `delete`, `deleteAll`, `deleteByQuery`, `deleteWithVersion`, `existsById`, `findAll`, `findAllByPath`, `findOne`, `getDialect`, `getJdbcOperations`, `streamAll`, `streamAllByIds`, `updateWithVersion`, `upsert`
- `org.springframework.data.jdbc.core.convert.DefaultDataAccessStrategy` (Dart `JdbcDataStore`), 16 of 23: `acquireLockAll`, `acquireLockById`, `acquireLockByQuery`, `delete`, `deleteAll`, `deleteByQuery`, `deleteWithVersion`, `existsById`, `findAll`, `findAllByPath`, `findOne`, `getJdbcOperations`, `streamAll`, `streamAllByIds`, `updateWithVersion`, `upsert`
- `org.springframework.data.jdbc.core.convert.EntityRowMapper`, 1 of 1: `mapRow`
- `org.springframework.data.jdbc.core.convert.JdbcConverter` (Dart `EntityConverter`), 5 of 5: `getColumnType`, `getMappingContext`, `getTargetSqlType`, `readAndResolve`, `writeJdbcValue`
- `org.springframework.data.jdbc.core.convert.MappingJdbcConverter` (Dart `EntityConverter`), 10 of 10: `getColumnType`, `getPotentiallyConvertedSimpleWrite`, `getTargetSqlType`, `newValueProvider`, `readAndResolve`, `readAssociation`, `readValue`, `setExceptionTranslator`, `unwrap`, `writeJdbcValue`
- `org.springframework.data.jdbc.core.convert.SqlGenerator`, 6 of 6: `countByQuery`, `createSelectBuilder`, `existsByQuery`, `extractEmbeddedPropertyName`, `extractFieldNameFromEmbeddedProperty`, `selectByQuery`
- `org.springframework.data.jdbc.core.dialect.JdbcDialect` (Dart `SqlDialect`), 2 of 3: `createSqlType`, `getArraySupport`
- `org.springframework.data.jdbc.core.dialect.JdbcPostgresDialect` (Dart `PostgresDialect`), 4 of 4: `INSTANCE`, `createSqlType`, `getArraySupport`, `simpleTypes`
- `org.springframework.data.jdbc.core.mapping.AggregateReference`, 1 of 2: `to`
- `org.springframework.data.jdbc.core.mapping.JdbcMappingContext` (Dart `RelationalMappingContext`), 4 of 4: `createPersistentProperty`, `forPlainIdentifiers`, `forQuotedIdentifiers`, `shouldCreatePersistentEntityFor`
- `org.springframework.data.jdbc.core.mapping.schema.LiquibaseChangeSetWriter` (Dart `SchemaCreator`), 9 of 9: `DEFAULT_AUTHOR`, `createChangeSet`, `setChangeLogParser`, `setChangeLogSerializer`, `setDropColumnFilter`, `setDropTableFilter`, `setSchemaFilter`, `setSqlTypeMapping`, `writeChangeSet`
- `org.springframework.data.jdbc.repository.query.AbstractJdbcQuery` (Dart `QueryResultMapper`), 2 of 2: `getQueryMethod`, `resolveTypeToRead`
- `org.springframework.data.jdbc.repository.query.PartTreeJdbcQuery` (Dart `RepositoryOperations`), 1 of 1: `execute`
- `org.springframework.data.jdbc.repository.query.Query`, 4 of 6: `resultSetExtractorClass`, `resultSetExtractorRef`, `rowMapperClass`, `rowMapperRef`
- `org.springframework.data.jdbc.repository.query.StringBasedJdbcQuery`, 1 of 1: `execute`
- `org.springframework.data.jdbc.repository.support.JdbcRepositoryFactory` (Dart `RepositoryFactory`), 5 of 6: `getEntityInformation`, `getQueryLookupStrategy`, `getRepositoryBaseClass`, `getTargetRepository`, `setQueryMappingConfiguration`
- `org.springframework.data.jdbc.repository.support.JdbcRepositoryFactoryBean` (Dart `RepositoryFactory`), 8 of 11: `afterPropertiesSet`, `doCreateRepositoryFactory`, `setApplicationEventPublisher`, `setDataAccessStrategy`, `setDialect`, `setJdbcAggregateOperations`, `setJdbcOperations`, `setQueryMappingConfiguration`
- `org.springframework.data.jdbc.repository.support.SimpleJdbcRepository` (Dart `SimpleRepository`), 3 of 14: `exists`, `findBy`, `findOne`

### Left out

- **jvm** (12)
  - `org.springframework.data.*Kt` (1, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.data.jdbc.core.convert.Jsr310TimestampBasedConverters*` (9, proposed): Converters between java.time and java.sql.Timestamp; the drivers bind and read DateTime.
  - `org.springframework.data.jdbc.core.mapping.JdbcValue` (1, proposed): A value with its java.sql.JDBCType; the drivers bind Dart values.
  - `org.springframework.data.jdbc.support.JdbcUtil` (1, proposed): java.sql.Types helpers of JDBC.
- **internal** (27)
  - `org.springframework.data.jdbc.core.UnableToSetId` (1, proposed): Spring's exception when an id cannot be set on an entity after an insert; the generated introspection sets the id, or copies an entity with a final id.
  - `org.springframework.data.jdbc.core.convert` (19, proposed): Spring Data JDBC's data access and conversion plumbing (DataAccessStrategy variants, identifiers, SQL parameters, relation resolution); JdbcDataStore, EntityConverter and SqlGenerator fill it.
  - `org.springframework.data.jdbc.core.mapping.schema.*SqlTypeMapping` (2, proposed): The SQL types of a Liquibase changeset's columns; SchemaCreator takes them from the dialect (SqlDialect).
  - `org.springframework.data.jdbc.repository.query.*RowMapper*` (2, proposed): Row mapper plumbing of query methods; QueryResultMapper maps the rows.
  - `org.springframework.data.jdbc.repository.query.EscapingParameterSource` (1, proposed): Escapes the LIKE values of derived queries; the stores escape them (LikePattern).
  - `org.springframework.data.jdbc.repository.support.*RowMapperFactory` (2, proposed): Row mapper plumbing of query methods; QueryResultMapper maps the rows.
- **differs** (18)
  - `org.springframework.data.jdbc.core.convert.*JdbcTypeFactory` (2, proposed): Creates the java.sql.Array of array columns; the port stores a collection as child rows (@MappedCollection) or as JSON (@Json).
  - `org.springframework.data.jdbc.core.*JdbcArrayColumns*` (6, proposed): Collections stored in database array columns; the port stores a collection as child rows (@MappedCollection) or as JSON (@Json), and a collection property with neither is a problem reported before any statement runs (CollectionColumns).
  - `org.springframework.data.jdbc.core.convert.QueryMappingConfiguration` (1, proposed): Row mappers registered by result type for @Query methods; a @Query names its rowMapper or resultSetExtractor function.
  - `org.springframework.data.jdbc.core.dialect.DialectResolver*` (4, proposed): Resolves the dialect from the JDBC connection's metadata; the dialect follows the driver, chosen by the scheme of the data source's URL.
  - `org.springframework.data.jdbc.repository.config.*JdbcConfiguration` (3, proposed): The Java configuration of Spring Data JDBC's beans; the data starter's auto-configuration makes them, from the spring.datasource.* and spring.data.* properties, and an application bean replaces one.
  - `org.springframework.data.jdbc.repository.config.DefaultQueryMappingConfiguration` (1, proposed): Row mappers registered by result type for @Query methods; a @Query names its rowMapper or resultSetExtractor function.
  - `org.springframework.data.jdbc.repository.config.EnableJdbcRepositories` (1, proposed): Turns on the JDBC repositories; no annotation is needed, the generator finds every interface extending DataRepository, and @UseDataSource and @UseStore choose its database and store.
- **integration** (10)
  - `org.springframework.data.jdbc.core.dialect` (7, proposed): Dialects of databases the port has no driver for (DB2, H2, HSQLDB, MariaDB, MySQL, Oracle, SQL Server); the port has SQLite and PostgreSQL.
  - `org.springframework.data.jdbc.mybatis` (3, proposed): MyBatis, a Java SQL mapper.
- **generator** (25)
  - `org.springframework.data.jdbc.core.mapping.BasicJdbcPersistentProperty` (1, proposed): A persistent property read by reflection; the generator describes each property at build time (PersistentProperty).
  - `org.springframework.data.jdbc.core.mapping.JdbcSimpleTypes` (1, proposed): The types stored in one column; the generator knows them at build time.
  - `org.springframework.data.jdbc.repository.aot` (3, proposed): Ahead-of-time repositories written as Java source; the generator writes each repository at build time.
  - `org.springframework.data.jdbc.repository.config.JdbcRepositoryConfigExtension*` (2, proposed): Repository scanning and bean registration; the generator finds the repository interfaces at build time.
  - `org.springframework.data.jdbc.repository.query` (18, proposed): Query creation, parameter binding and row mapping of query methods, prepared at build time (PartTree and QueryMethod constants, the compiled SpEL); JdbcDataStore runs them.

## spring-data-keyvalue

### Gap `org.springframework.data.keyvalue`, planned in roadmap/spring_boot_starter_data.md: The key-value layer under Redis repositories (KeyValueTemplate, @KeySpace, KeyValueAdapter, KeyValueRepository, key-value events), planned with Redis's @RedisHash repositories, postponed indefinitely. (23)

- `org.springframework.data.keyvalue.annotation`: `KeySpace`
- `org.springframework.data.keyvalue.core`: `AbstractKeyValueAdapter`, `IdentifierGenerator`, `KeyValueAdapter`, `KeyValueCallback`, `KeyValueOperations`, `KeyValuePersistenceExceptionTranslator`, `KeyValueTemplate`, `UncategorizedKeyValueException`
- `org.springframework.data.keyvalue.core.event`: `KeyValueEvent`, `KeyValueEvent.AfterDeleteEvent`, `KeyValueEvent.AfterDropKeySpaceEvent`, `KeyValueEvent.AfterGetEvent`, `KeyValueEvent.AfterInsertEvent`, `KeyValueEvent.AfterUpdateEvent`, `KeyValueEvent.BeforeDeleteEvent`, `KeyValueEvent.BeforeDropKeySpaceEvent`, `KeyValueEvent.BeforeGetEvent`, `KeyValueEvent.BeforeInsertEvent`, `KeyValueEvent.BeforeUpdateEvent`
- `org.springframework.data.keyvalue.core.query`: `KeyValueQuery`
- `org.springframework.data.keyvalue.repository`: `KeyValueRepository`
- `org.springframework.data.keyvalue.repository.support`: `SimpleKeyValueRepository`

### Left out

- **internal** (12)
  - `org.springframework.data.keyvalue.core.*Accessor` (5, proposed): Accessors and comparators of the key-value query engines.
  - `org.springframework.data.keyvalue.core.*QueryEngine*` (4, proposed): Query engines of the key-value layer (SpEL, predicates); the generator parses derived queries at build time.
  - `org.springframework.data.keyvalue.core.*Comparator` (2, proposed): Accessors and comparators of the key-value query engines.
  - `org.springframework.data.keyvalue.core.SpelCriteria` (1, proposed): A SpEL criterion of the key-value query engine; the generator parses derived queries at build time.
- **jvm** (2)
  - `org.springframework.data.keyvalue.core.ForwardingCloseableIterator` (1, proposed): Java's closeable iterators; Dart streams are cancelled.
  - `org.springframework.data.keyvalue.core.IterableConverter` (1, proposed): Converts Java iterables to lists.
- **generator** (17)
  - `org.springframework.data.keyvalue.core.mapping` (8, proposed): Key-value entity metadata; the generator describes entities at build time.
  - `org.springframework.data.keyvalue.repository.config` (2, proposed): Key-value repository scanning; the generator finds repository interfaces at build time.
  - `org.springframework.data.keyvalue.repository.query` (5, proposed): Derived queries of key-value repositories, parsed at build time by the generator.
  - `org.springframework.data.keyvalue.repository.support.KeyValueRepositoryFactory*` (2, proposed): The key-value repository factory; the generator writes each repository class at build time.
- **integration** (2)
  - `org.springframework.data.*Querydsl*` (2, proposed): Querydsl, a Java query library.
- **differs** (5)
  - `org.springframework.data.map` (5, decided (roadmap/spring_boot_starter_data.md)): Map repositories (@EnableMapRepositories); the in-memory store (InMemoryDataStore, @UseStore('memory')) runs the same repositories as the SQL stores, with transactions and locks.

## spring-data-mongodb

### Gap `org.springframework.data.mongodb`, planned in roadmap/spring_boot_starter_data.md: MongoDB (@Document, MongoTemplate, repositories), planned for later by the owner. (875)

- `org.springframework.data.mongodb`: `BindableMongoExpression`, `BulkOperationException`, `ClientSessionException`, `CodecRegistryProvider`, `InvalidMongoDbApiUsageException`, `LazyLoadingException`, `MongoClusterCapable`, `MongoCollectionUtils`, `MongoDatabaseFactory`, `MongoDatabaseUtils`, `MongoExpression`, `MongoManagedTypes`, `MongoSessionProvider`, `MongoTransactionException`, `MongoTransactionManager`, `MongoTransactionManager.MongoTransactionObject`, `MongoTransactionOptions`, `MongoTransactionOptionsResolver`, `SessionAwareMethodInterceptor`, `SessionAwareMethodInterceptor.ClientSessionOperator`, `SessionSynchronization`, `SpringDataMongoDB`, `TransactionMetadata`, `TransientClientSessionException`, `TransientMongoDbException`, `UncategorizedMongoDbException`
- `org.springframework.data.mongodb.aot`: `LazyLoadingProxyAotProcessor`, `MongoAotPredicates`, `MongoAotReflectionHelper`
- `org.springframework.data.mongodb.config`: `AbstractMongoClientConfiguration`, `BeanNames`, `ConnectionStringPropertyEditor`, `EnableMongoAuditing`, `GeoJsonConfiguration`, `MappingMongoConverterParser`, `MongoClientParser`, `MongoConfigurationSupport`, `MongoCredentialPropertyEditor`, `MongoDbFactoryParser`, `MongoNamespaceHandler`, `PersistentEntitiesFactoryBean`, `ReadConcernPropertyEditor`, `ReadPreferencePropertyEditor`, `ServerAddressPropertyEditor`, `StringToWriteConcernConverter`, `UUidRepresentationPropertyEditor`, `WriteConcernPropertyEditor`
- `org.springframework.data.mongodb.core`: `BulkOperations`, `BulkOperations.BulkMode`, `ChangeStreamEvent`, `ChangeStreamOptions`, `ChangeStreamOptions.ChangeStreamOptionsBuilder`, `CollectionCallback`, `CollectionOptions`, `CollectionOptions.CollectionChangeStreamOptions`, `CollectionOptions.EncryptedFieldsOptions`, `CollectionOptions.TimeSeriesOptions`, `CollectionOptions.ValidationOptions`, `CollectionPreparer`, `CursorPreparer`, `DbCallback`, `DefaultIndexOperations`, `DocumentCallbackHandler`, `EncryptionAlgorithms`, `ExecutableAggregationOperation`, `ExecutableAggregationOperation.AggregationWithAggregation`, `ExecutableAggregationOperation.AggregationWithCollection`, `ExecutableAggregationOperation.ExecutableAggregation`, `ExecutableAggregationOperation.TerminatingAggregation`, `ExecutableFindOperation`, `ExecutableFindOperation.DistinctWithProjection`, `ExecutableFindOperation.DistinctWithQuery`, `ExecutableFindOperation.ExecutableFind`, `ExecutableFindOperation.FindDistinct`, `ExecutableFindOperation.FindWithCollection`, `ExecutableFindOperation.FindWithProjection`, `ExecutableFindOperation.FindWithQuery`, `ExecutableFindOperation.TerminatingDistinct`, `ExecutableFindOperation.TerminatingFind`, `ExecutableFindOperation.TerminatingFindNear`, `ExecutableFindOperation.TerminatingProjection`, `ExecutableFindOperation.TerminatingResults`, `ExecutableInsertOperation`, `ExecutableInsertOperation.ExecutableInsert`, `ExecutableInsertOperation.InsertWithBulkMode`, `ExecutableInsertOperation.InsertWithCollection`, `ExecutableInsertOperation.TerminatingBulkInsert`, `ExecutableInsertOperation.TerminatingInsert`, `ExecutableMapReduceOperation`, `ExecutableMapReduceOperation.ExecutableMapReduce`, `ExecutableMapReduceOperation.MapReduceWithCollection`, `ExecutableMapReduceOperation.MapReduceWithMapFunction`, `ExecutableMapReduceOperation.MapReduceWithProjection`, `ExecutableMapReduceOperation.MapReduceWithQuery`, `ExecutableMapReduceOperation.MapReduceWithReduceFunction`, `ExecutableMapReduceOperation.TerminatingMapReduce`, `ExecutableRemoveOperation`, `ExecutableRemoveOperation.ExecutableRemove`, `ExecutableRemoveOperation.RemoveWithCollection`, `ExecutableRemoveOperation.RemoveWithQuery`, `ExecutableRemoveOperation.TerminatingRemove`, `ExecutableRemoveOperation.TerminatingResults`, `ExecutableUpdateOperation`, `ExecutableUpdateOperation.ExecutableUpdate`, `ExecutableUpdateOperation.FindAndModifyWithOptions`, `ExecutableUpdateOperation.FindAndReplaceWithOptions`, `ExecutableUpdateOperation.FindAndReplaceWithProjection`, `ExecutableUpdateOperation.ReplaceWithOptions`, `ExecutableUpdateOperation.TerminatingFindAndModify`, `ExecutableUpdateOperation.TerminatingFindAndReplace`, `ExecutableUpdateOperation.TerminatingReplace`, `ExecutableUpdateOperation.TerminatingUpdate`, `ExecutableUpdateOperation.UpdateWithCollection`, `ExecutableUpdateOperation.UpdateWithQuery`, `ExecutableUpdateOperation.UpdateWithUpdate`, `FindAndModifyOptions`, `FindAndReplaceOptions`, `FindPublisherPreparer`, `FluentMongoOperations`, `MappedDocument`, `MongoAction`, `MongoActionOperation`, `MongoClientFactoryBean`, `MongoClientSettingsFactoryBean`, `MongoDataIntegrityViolationException`, `MongoDatabaseFactorySupport`, `MongoEncryptionSettingsFactoryBean`, `MongoExceptionTranslator`, `MongoJsonSchemaCreator`, `MongoJsonSchemaCreator.JsonSchemaPropertyContext`, `MongoJsonSchemaCreator.PropertySpecifier`, `MongoOperations`, `MongoServerApiFactoryBean`, `MongoTemplate`, `MongoTemplate.DocumentCallback`, `QueryResultConverter`, `QueryResultConverter.ConversionResultSupplier`, `ReadConcernAware`, `ReadPreferenceAware`, `ReplaceOptions`, `SessionCallback`, `SessionScoped`, `SimpleMongoClientDatabaseFactory`, `ViewOptions`, `WriteConcernAware`, `WriteConcernResolver`, `WriteResultChecking`
- `org.springframework.data.mongodb.core.aggregation`: `AbstractAggregationExpression.Expand`, `AccumulatorOperators`, `AccumulatorOperators.AccumulatorOperatorFactory`, `AccumulatorOperators.Avg`, `AccumulatorOperators.CovariancePop`, `AccumulatorOperators.CovarianceSamp`, `AccumulatorOperators.ExpMovingAvg`, `AccumulatorOperators.ExpMovingAvgBuilder`, `AccumulatorOperators.Max`, `AccumulatorOperators.Median`, `AccumulatorOperators.Min`, `AccumulatorOperators.Percentile`, `AccumulatorOperators.StdDevPop`, `AccumulatorOperators.StdDevSamp`, `AccumulatorOperators.Sum`, `AddFieldsOperation`, `AddFieldsOperation.AddFieldsOperationBuilder`, `AddFieldsOperation.AddFieldsOperationBuilder.ValueAppender`, `Aggregation`, `AggregationExpression`, `AggregationExpressionCriteria`, `AggregationExpressionTransformer.AggregationExpressionTransformationContext`, `AggregationOperation`, `AggregationOperationContext`, `AggregationOptions`, `AggregationOptions.Builder`, `AggregationOptions.DomainTypeMapping`, `AggregationPipeline`, `AggregationResults`, `AggregationSpELExpression`, `AggregationUpdate`, `AggregationUpdate.SetValueAppender`, `AggregationVariable`, `ArithmeticOperators`, `ArithmeticOperators.ACos`, `ArithmeticOperators.ACosh`, `ArithmeticOperators.ASin`, `ArithmeticOperators.ASinh`, `ArithmeticOperators.ATan`, `ArithmeticOperators.ATan2`, `ArithmeticOperators.ATanh`, `ArithmeticOperators.Abs`, `ArithmeticOperators.Add`, `ArithmeticOperators.AngularUnit`, `ArithmeticOperators.ArithmeticOperatorFactory`, `ArithmeticOperators.Ceil`, `ArithmeticOperators.Cos`, `ArithmeticOperators.Cosh`, `ArithmeticOperators.Derivative`, `ArithmeticOperators.Divide`, `ArithmeticOperators.Exp`, `ArithmeticOperators.Floor`, `ArithmeticOperators.Integral`, `ArithmeticOperators.Ln`, `ArithmeticOperators.Log`, `ArithmeticOperators.Log10`, `ArithmeticOperators.Mod`, `ArithmeticOperators.Multiply`, `ArithmeticOperators.Pow`, `ArithmeticOperators.Rand`, `ArithmeticOperators.Round`, `ArithmeticOperators.Sin`, `ArithmeticOperators.Sinh`, `ArithmeticOperators.Sqrt`, `ArithmeticOperators.Subtract`, `ArithmeticOperators.Tan`, `ArithmeticOperators.Tanh`, `ArithmeticOperators.Trunc`, `ArrayOperators`, `ArrayOperators.ArrayElemAt`, `ArrayOperators.ArrayOperatorFactory`, `ArrayOperators.ArrayOperatorFactory.ReduceInitialValueBuilder`, `ArrayOperators.ArrayToObject`, `ArrayOperators.ConcatArrays`, `ArrayOperators.Filter`, `ArrayOperators.Filter.AsBuilder`, `ArrayOperators.Filter.ConditionBuilder`, `ArrayOperators.Filter.InputBuilder`, `ArrayOperators.First`, `ArrayOperators.In`, `ArrayOperators.In.InBuilder`, `ArrayOperators.IndexOfArray`, `ArrayOperators.IndexOfArray.IndexOfArrayBuilder`, `ArrayOperators.IsArray`, `ArrayOperators.Last`, `ArrayOperators.RangeOperator`, `ArrayOperators.RangeOperator.RangeOperatorBuilder`, `ArrayOperators.Reduce`, `ArrayOperators.Reduce.InitialValueBuilder`, `ArrayOperators.Reduce.PropertyExpression`, `ArrayOperators.Reduce.PropertyExpression.AsBuilder`, `ArrayOperators.Reduce.ReduceBuilder`, `ArrayOperators.Reduce.Variable`, `ArrayOperators.ReverseArray`, `ArrayOperators.Size`, `ArrayOperators.Slice`, `ArrayOperators.Slice.SliceElementsBuilder`, `ArrayOperators.SortArray`, `ArrayOperators.Zip`, `ArrayOperators.Zip.ZipBuilder`, `BooleanOperators`, `BooleanOperators.And`, `BooleanOperators.BooleanOperatorFactory`, `BooleanOperators.Not`, `BooleanOperators.Or`, `BucketAutoOperation`, `BucketAutoOperation.BucketAutoOperationOutputBuilder`, `BucketAutoOperation.ExpressionBucketAutoOperationBuilder`, `BucketAutoOperation.Granularities`, `BucketAutoOperation.Granularity`, `BucketOperation`, `BucketOperation.BucketOperationOutputBuilder`, `BucketOperation.ExpressionBucketOperationBuilder`, `BucketOperationSupport`, `BucketOperationSupport.ExpressionBucketOperationBuilderSupport`, `BucketOperationSupport.OperationOutput`, `BucketOperationSupport.Output`, `BucketOperationSupport.OutputBuilder`, `BucketOperationSupport.Outputs`, `ComparisonOperators`, `ComparisonOperators.Cmp`, `ComparisonOperators.ComparisonOperatorFactory`, `ComparisonOperators.Eq`, `ComparisonOperators.Gt`, `ComparisonOperators.Gte`, `ComparisonOperators.Lt`, `ComparisonOperators.Lte`, `ComparisonOperators.Ne`, `ConditionalOperators`, `ConditionalOperators.Cond`, `ConditionalOperators.Cond.OtherwiseBuilder`, `ConditionalOperators.Cond.ThenBuilder`, `ConditionalOperators.Cond.WhenBuilder`, `ConditionalOperators.ConditionalOperatorFactory`, `ConditionalOperators.IfNull`, `ConditionalOperators.IfNull.IfNullBuilder`, `ConditionalOperators.IfNull.OrBuilder`, `ConditionalOperators.IfNull.ThenBuilder`, `ConditionalOperators.Switch`, `ConditionalOperators.Switch.CaseOperator`, `ConditionalOperators.Switch.CaseOperator.ThenBuilder`, `ConvertOperators`, `ConvertOperators.Convert`, `ConvertOperators.ConvertOperatorFactory`, `ConvertOperators.DegreesToRadians`, `ConvertOperators.ToBool`, `ConvertOperators.ToDate`, `ConvertOperators.ToDecimal`, `ConvertOperators.ToDouble`, `ConvertOperators.ToInt`, `ConvertOperators.ToLong`, `ConvertOperators.ToObjectId`, `ConvertOperators.ToString`, `CountOperation`, `CountOperation.CountOperationBuilder`, `DataTypeOperators`, `DataTypeOperators.Type`, `DateOperators`, `DateOperators.DateAdd`, `DateOperators.DateDiff`, `DateOperators.DateFromParts`, `DateOperators.DateFromParts.DateFromPartsWithYear`, `DateOperators.DateFromPartsOperatorFactory`, `DateOperators.DateFromString`, `DateOperators.DateOperatorFactory`, `DateOperators.DateParts`, `DateOperators.DateSubtract`, `DateOperators.DateToParts`, `DateOperators.DateToString`, `DateOperators.DateToString.FormatBuilder`, `DateOperators.DateTrunc`, `DateOperators.DayOfMonth`, `DateOperators.DayOfWeek`, `DateOperators.DayOfYear`, `DateOperators.Hour`, `DateOperators.IsoDateFromParts`, `DateOperators.IsoDateFromParts.IsoDateFromPartsWithYear`, `DateOperators.IsoDayOfWeek`, `DateOperators.IsoWeek`, `DateOperators.IsoWeekYear`, `DateOperators.Millisecond`, `DateOperators.Minute`, `DateOperators.Month`, `DateOperators.Second`, `DateOperators.TemporalUnit`, `DateOperators.Timezone`, `DateOperators.TimezonedDateAggregationExpression`, `DateOperators.TsIncrement`, `DateOperators.TsSecond`, `DateOperators.Week`, `DateOperators.Year`, `DensifyOperation`, `DensifyOperation.BoundedRange`, `DensifyOperation.DensifyOperationBuilder`, `DensifyOperation.DensifyRange`, `DensifyOperation.DensifyUnit`, `DensifyOperation.DensifyUnits`, `DensifyOperation.Range`, `DocumentOperators`, `DocumentOperators.DenseRank`, `DocumentOperators.DocumentNumber`, `DocumentOperators.DocumentOperatorsFactory`, `DocumentOperators.Rank`, `DocumentOperators.Shift`, `EvaluationOperators`, `EvaluationOperators.EvaluationOperatorFactory`, `EvaluationOperators.Expr`, `EvaluationOperators.LastObservationCarriedForward`, `ExposedFields`, `ExposedFields.FieldReference`, `FacetOperation`, `FacetOperation.FacetOperationBuilder`, `Field`, `FieldLookupPolicy`, `Fields`, `FieldsExposingAggregationOperation`, `FieldsExposingAggregationOperation.InheritsFieldsAggregationOperation`, `GeoNearOperation`, `GraphLookupOperation`, `GraphLookupOperation.ConnectFromBuilder`, `GraphLookupOperation.ConnectToBuilder`, `GraphLookupOperation.FromBuilder`, `GraphLookupOperation.GraphLookupOperationBuilder`, `GraphLookupOperation.StartWithBuilder`, `GroupOperation`, `GroupOperation.GroupOperationBuilder`, `LimitOperation`, `LiteralOperators`, `LiteralOperators.Literal`, `LiteralOperators.LiteralOperatorFactory`, `LookupOperation`, `LookupOperation.AsBuilder`, `LookupOperation.ForeignFieldBuilder`, `LookupOperation.FromBuilder`, `LookupOperation.LetBuilder`, `LookupOperation.LocalFieldBuilder`, `LookupOperation.LookupOperationBuilder`, `LookupOperation.PipelineBuilder`, `MatchOperation`, `MergeOperation`, `MergeOperation.MergeOperationBuilder`, `MergeOperation.MergeOperationTarget`, `MergeOperation.UniqueMergeId`, `MergeOperation.WhenDocumentsDontMatch`, `MergeOperation.WhenDocumentsMatch`, `ObjectOperators`, `ObjectOperators.GetField`, `ObjectOperators.MergeObjects`, `ObjectOperators.ObjectOperatorFactory`, `ObjectOperators.ObjectToArray`, `ObjectOperators.SetField`, `OutOperation`, `PrefixingDelegatingAggregationOperationContext`, `ProjectionOperation`, `ProjectionOperation.ArrayProjectionOperationBuilder`, `ProjectionOperation.ExpressionProjectionOperationBuilder`, `ProjectionOperation.ProjectionOperationBuilder`, `RedactOperation`, `RedactOperation.RedactOperationBuilder`, `ReplaceRootOperation`, `ReplaceRootOperation.ReplaceRootDocumentOperation`, `ReplaceRootOperation.ReplaceRootDocumentOperationBuilder`, `ReplaceRootOperation.ReplaceRootOperationBuilder`, `ReplaceRootOperation.Replacement`, `ReplaceWithOperation`, `SampleOperation`, `ScriptOperators`, `ScriptOperators.Accumulator`, `ScriptOperators.Accumulator.AccumulatorAccumulateArgsBuilder`, `ScriptOperators.Accumulator.AccumulatorAccumulateBuilder`, `ScriptOperators.Accumulator.AccumulatorFinalizeBuilder`, `ScriptOperators.Accumulator.AccumulatorInitArgsBuilder`, `ScriptOperators.Accumulator.AccumulatorInitBuilder`, `ScriptOperators.Accumulator.AccumulatorMergeBuilder`, `ScriptOperators.Function`, `SelectionOperators`, `SelectionOperators.Bottom`, `SelectionOperators.First`, `SelectionOperators.Last`, `SelectionOperators.Top`, `SetOperation`, `SetOperation.FieldAppender`, `SetOperation.FieldAppender.ValueAppender`, `SetOperators`, `SetOperators.AllElementsTrue`, `SetOperators.AnyElementTrue`, `SetOperators.SetDifference`, `SetOperators.SetEquals`, `SetOperators.SetIntersection`, `SetOperators.SetIsSubset`, `SetOperators.SetOperatorFactory`, `SetOperators.SetUnion`, `SetWindowFieldsOperation`, `SetWindowFieldsOperation.ComputedField`, `SetWindowFieldsOperation.DocumentWindow`, `SetWindowFieldsOperation.DocumentWindowBuilder`, `SetWindowFieldsOperation.RangeWindow`, `SetWindowFieldsOperation.RangeWindowBuilder`, `SetWindowFieldsOperation.SetWindowFieldsOperationBuilder`, `SetWindowFieldsOperation.SetWindowFieldsOperationBuilder.As`, `SetWindowFieldsOperation.SetWindowFieldsOperationBuilder.WindowChoice`, `SetWindowFieldsOperation.Window`, `SetWindowFieldsOperation.WindowOutput`, `SetWindowFieldsOperation.WindowOutput.ComputedFieldAppender`, `SetWindowFieldsOperation.WindowUnit`, `SetWindowFieldsOperation.WindowUnits`, `SetWindowFieldsOperation.Windows`, `SkipOperation`, `SortByCountOperation`, `SortOperation`, `StringOperators`, `StringOperators.Concat`, `StringOperators.IndexOfBytes`, `StringOperators.IndexOfBytes.SubstringBuilder`, `StringOperators.IndexOfCP`, `StringOperators.IndexOfCP.SubstringBuilder`, `StringOperators.LTrim`, `StringOperators.RTrim`, `StringOperators.RegexFind`, `StringOperators.RegexFindAll`, `StringOperators.RegexMatch`, `StringOperators.ReplaceAll`, `StringOperators.ReplaceOne`, `StringOperators.Split`, `StringOperators.StrCaseCmp`, `StringOperators.StrLenBytes`, `StringOperators.StrLenCP`, `StringOperators.StringOperatorFactory`, `StringOperators.Substr`, `StringOperators.SubstrCP`, `StringOperators.ToLower`, `StringOperators.ToUpper`, `StringOperators.Trim`, `SystemVariable`, `TypeBasedAggregationOperationContext`, `TypedAggregation`, `UnionWithOperation`, `UnsetOperation`, `UnwindOperation`, `UnwindOperation.EmptyArraysBuilder`, `UnwindOperation.IndexBuilder`, `UnwindOperation.PathBuilder`, `UnwindOperation.UnwindOperationBuilder`, `VariableOperators`, `VariableOperators.Let`, `VariableOperators.Let.ExpressionVariable`, `VariableOperators.Let.LetBuilder`, `VariableOperators.Map`, `VariableOperators.Map.AsBuilder`, `VariableOperators.Map.FunctionBuilder`, `VectorSearchOperation`, `VectorSearchOperation.LimitContributor`, `VectorSearchOperation.PathContributor`, `VectorSearchOperation.QueryPath`, `VectorSearchOperation.QueryPaths`, `VectorSearchOperation.SearchType`, `VectorSearchOperation.SimplePath`, `VectorSearchOperation.VectorContributor`
- `org.springframework.data.mongodb.core.annotation`: `Collation`
- `org.springframework.data.mongodb.core.bulk`: `Bulk`, `Bulk.BulkBuilder`, `Bulk.BulkSpec`, `BulkOperation`, `BulkOperation.Insert`, `BulkOperation.Remove`, `BulkOperation.RemoveFirst`, `BulkOperation.Replace`, `BulkOperation.Update`, `BulkOperation.UpdateFirst`, `BulkOperationContext`, `BulkOperationContext.TypedNamespace`, `BulkWriteOptions`, `BulkWriteOptions.Order`, `BulkWriteResult`
- `org.springframework.data.mongodb.core.convert`: `AbstractMongoConverter`, `DbRefProxyHandler`, `DbRefResolver`, `DbRefResolverCallback`, `DefaultDbRefResolver`, `DefaultMongoTypeMapper`, `DefaultMongoTypeMapper.DocumentTypeAliasAccessor`, `DefaultReferenceResolver`, `DocumentReferenceSource`, `JsonSchemaMapper`, `LazyLoadingProxy`, `LazyLoadingProxyFactory`, `LazyLoadingProxyFactory.LazyLoadingInterceptor`, `MappingMongoConverter`, `MappingMongoConverter.ConversionContext`, `MappingMongoConverter.DefaultConversionContext`, `MongoConversionContext`, `MongoConversionContext.OperatorContext`, `MongoConverter`, `MongoCustomConversions`, `MongoCustomConversions.BigDecimalRepresentation`, `MongoCustomConversions.MongoConverterConfigurationAdapter`, `MongoDatabaseFactoryReferenceLoader`, `MongoExampleMapper`, `MongoJsonSchemaMapper`, `MongoTypeMapper`, `MongoValueConverter`, `MongoWriter`, `NoOpDbRefResolver`, `ObjectPath`, `QueryMapper`, `QueryMapper.AssociationConverter`, `QueryMapper.Field`, `QueryMapper.MetadataBackedField`, `ReferenceLoader`, `ReferenceLoader.DocumentReferenceQuery`, `ReferenceLoader.NoResultsFilter`, `ReferenceLookupDelegate`, `ReferenceResolver`, `ReferenceResolver.MongoEntityReader`, `ReferenceResolver.ReferenceCollection`, `UpdateMapper`, `UpdateMapper.MetadataBackedUpdateField.UpdateAssociationConverter`
- `org.springframework.data.mongodb.core.convert.encryption`: `EncryptingConverter`, `MongoEncryptionConverter`
- `org.springframework.data.mongodb.core.encryption`: `Encryption`, `EncryptionContext`, `EncryptionKey`, `EncryptionKey.Type`, `EncryptionKeyResolver`, `EncryptionOptions`, `EncryptionOptions.QueryableEncryptionOptions`, `MongoClientEncryption`
- `org.springframework.data.mongodb.core.geo`: `GeoJson`, `GeoJsonGeometryCollection`, `GeoJsonLineString`, `GeoJsonModule`, `GeoJsonMultiLineString`, `GeoJsonMultiPoint`, `GeoJsonMultiPolygon`, `GeoJsonPoint`, `GeoJsonPolygon`, `Sphere`
- `org.springframework.data.mongodb.core.index`: `CompoundIndex`, `CompoundIndexDefinition`, `CompoundIndexes`, `DefaultSearchIndexOperations`, `GeoSpatialIndexType`, `GeoSpatialIndexed`, `GeospatialIndex`, `HashIndexed`, `HashedIndex`, `Index`, `IndexDefinition`, `IndexDirection`, `IndexField`, `IndexFilter`, `IndexInfo`, `IndexOperations`, `IndexOperationsAdapter`, `IndexOperationsProvider`, `IndexOptions`, `IndexOptions.Unique`, `IndexPredicate`, `IndexResolver`, `Indexed`, `MongoMappingEventPublisher`, `MongoPersistentEntityIndexCreator`, `MongoPersistentEntityIndexResolver`, `MongoPersistentEntityIndexResolver.CyclicPropertyReferenceException`, `MongoPersistentEntityIndexResolver.IndexDefinitionHolder`, `PartialIndexFilter`, `SearchIndexDefinition`, `SearchIndexInfo`, `SearchIndexOperations`, `SearchIndexOperationsProvider`, `SearchIndexStatus`, `TextIndexDefinition`, `TextIndexDefinition.TextIndexDefinitionBuilder`, `TextIndexDefinition.TextIndexedFieldSpec`, `TextIndexed`, `VectorIndex`, `VectorIndex.Quantization`, `VectorIndex.SimilarityFunction`, `VectorIndex.VectorFieldBuilder`, `WildcardIndex`, `WildcardIndexed`
- `org.springframework.data.mongodb.core.mapping`: `BasicMongoPersistentEntity`, `BasicMongoPersistentProperty`, `CachingMongoPersistentProperty`, `CollectionName`, `CollectionNames.DerivedCollectionName`, `CollectionNames.StaticCollectionName`, `DBRef`, `Document`, `DocumentPointer`, `DocumentReference`, `Encrypted`, `ExplicitEncrypted`, `Field`, `Field.Write`, `FieldName`, `FieldName.Type`, `FieldType`, `Language`, `MongoField`, `MongoField.MongoFieldBuilder`, `MongoId`, `MongoMappingContext`, `MongoPersistentEntity`, `MongoPersistentProperty`, `MongoPersistentProperty.PropertyToFieldNameConverter`, `MongoSimpleTypes`, `MongoVector`, `PersistentPropertyTranslator`, `Queryable`, `RangeEncrypted`, `ShardKey`, `Sharded`, `ShardingStrategy`, `TextScore`, `TimeSeries`, `Unwrapped`, `Unwrapped.Empty`, `Unwrapped.Nullable`, `Unwrapped.OnEmpty`, `Wrapped`
- `org.springframework.data.mongodb.core.mapping.event`: `AbstractDeleteEvent`, `AbstractMongoEventListener`, `AfterConvertCallback`, `AfterConvertEvent`, `AfterDeleteEvent`, `AfterLoadEvent`, `AfterSaveCallback`, `AfterSaveEvent`, `AuditingEntityCallback`, `BeforeConvertCallback`, `BeforeConvertEvent`, `BeforeDeleteEvent`, `BeforeSaveCallback`, `BeforeSaveEvent`, `LoggingEventListener`, `MongoMappingEvent`, `ValidatingEntityCallback`
- `org.springframework.data.mongodb.core.messaging`: `Cancelable`, `ChangeStreamRequest`, `ChangeStreamRequest.ChangeStreamRequestBuilder`, `ChangeStreamRequest.ChangeStreamRequestOptions`, `DefaultMessageListenerContainer`, `Message`, `Message.MessageProperties`, `Message.MessageProperties.MessagePropertiesBuilder`, `MessageListener`, `MessageListenerContainer`, `Subscription`, `SubscriptionRequest`, `SubscriptionRequest.RequestOptions`, `TailableCursorRequest`, `TailableCursorRequest.TailableCursorRequestBuilder`, `TailableCursorRequest.TailableCursorRequestOptions`, `TailableCursorRequest.TailableCursorRequestOptions.TailableCursorRequestOptionsBuilder`, `Task`, `Task.State`
- `org.springframework.data.mongodb.core.query`: `BasicQuery`, `BasicUpdate`, `Collation`, `Collation.Alternate`, `Collation.AlternateWithMaxVariable`, `Collation.CaseFirst`, `Collation.CollationLocale`, `Collation.ComparisonLevel`, `Collation.PrimaryICUComparisonLevel`, `Collation.SecondaryICUComparisonLevel`, `Collation.TertiaryICUComparisonLevel`, `Criteria`, `Criteria.BitwiseCriteriaOperators`, `CriteriaDefinition`, `DiskUse`, `Field`, `Field.FieldProjectionExpression`, `GeoCommand`, `Meta`, `Meta.CursorOption`, `MetricConversion`, `MongoRegexCreator`, `MongoRegexCreator.MatchMode`, `NearQuery`, `Query`, `SerializationUtils`, `Term`, `Term.Type`, `TextCriteria`, `TextQuery`, `UntypedExampleMatcher`, `Update`, `Update.AddToSetBuilder`, `Update.BitwiseOperatorBuilder`, `Update.Modifier`, `Update.Modifiers`, `Update.Position`, `Update.PushOperatorBuilder`, `UpdateDefinition`, `UpdateDefinition.ArrayFilter`
- `org.springframework.data.mongodb.core.schema`: `IdentifiableJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.ArrayJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.BooleanJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.DateJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.EncryptedJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.NullJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.NumericJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.ObjectJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.QueryableJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.RequiredJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.StringJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.TimestampJsonSchemaProperty`, `IdentifiableJsonSchemaProperty.UntypedJsonSchemaProperty`, `JsonSchemaObject`, `JsonSchemaObject.Type`, `JsonSchemaObject.Type.BsonType`, `JsonSchemaObject.Type.JsonType`, `JsonSchemaProperty`, `JsonSchemaProperty.JsonSchemaPropertyBuilder`, `MongoJsonSchema`, `MongoJsonSchema.ConflictResolutionFunction`, `MongoJsonSchema.ConflictResolutionFunction.Path`, `MongoJsonSchema.ConflictResolutionFunction.Resolution`, `MongoJsonSchema.MongoJsonSchemaBuilder`, `QueryCharacteristic`, `QueryCharacteristics`, `QueryCharacteristics.EqualityQuery`, `QueryCharacteristics.RangeQuery`, `TypedJsonSchemaObject`, `TypedJsonSchemaObject.ArrayJsonSchemaObject`, `TypedJsonSchemaObject.BooleanJsonSchemaObject`, `TypedJsonSchemaObject.NumericJsonSchemaObject`, `TypedJsonSchemaObject.ObjectJsonSchemaObject`, `TypedJsonSchemaObject.StringJsonSchemaObject`, `UntypedJsonSchemaObject`
- `org.springframework.data.mongodb.core.spel`: `ExpressionNode`, `ExpressionTransformationContextSupport`, `ExpressionTransformer`, `LiteralNode`, `MethodReferenceNode`, `MethodReferenceNode.AggregationMethodReference`, `MethodReferenceNode.AggregationMethodReference.ArgumentType`, `NotOperatorNode`, `OperatorNode`
- `org.springframework.data.mongodb.core.timeseries`: `Granularity`, `GranularityDefinition`, `Span`
- `org.springframework.data.mongodb.core.validation`: `Validator`
- `org.springframework.data.mongodb.gridfs`: `GridFsCriteria`, `GridFsObject`, `GridFsObject.Options`, `GridFsOperations`, `GridFsResource`, `GridFsTemplate`, `GridFsUpload`, `GridFsUpload.GridFsUploadBuilder`
- `org.springframework.data.mongodb.repository`: `Aggregation`, `CountQuery`, `DeleteQuery`, `ExistsQuery`, `Hint`, `Meta`, `MongoRepository`, `Near`, `Query`, `ReadPreference`, `Tailable`, `Update`, `VectorSearch`
- `org.springframework.data.mongodb.repository.aot`: `AotMongoRepositoryPostProcessor`, `MongoAotRepositoryFragmentSupport`, `MongoRepositoryContributor`, `Snippet.BuilderStyleBuilder`, `Snippet.BuilderStyleBuilder.BuilderStyleMethodArgumentBuilder`, `Snippet.BuilderStyleVariableBuilder`, `Snippet.BuilderStyleVariableBuilder.BuilderStyleVariableBuilderImpl`, `Snippet.ContextualSnippetBuilder`, `Snippet.VariableBuilder`
- `org.springframework.data.mongodb.repository.cdi`: `MongoRepositoryBean`, `MongoRepositoryExtension`
- `org.springframework.data.mongodb.repository.config`: `EnableMongoRepositories`, `MongoRepositoryConfigNamespaceHandler`, `MongoRepositoryConfigurationExtension`
- `org.springframework.data.mongodb.repository.query`: `AbstractMongoQuery`, `ConvertingParameterAccessor`, `ConvertingParameterAccessor.PotentiallyConvertingIterator`, `MongoEntityInformation`, `MongoEntityMetadata`, `MongoParameterAccessor`, `MongoParameters`, `MongoParameters.MongoParameter`, `MongoParametersParameterAccessor`, `MongoQueryCreator`, `MongoQueryExecution`, `MongoQueryExecution.DeleteExecution`, `MongoQueryExecution.DeleteExecution.Type`, `MongoQueryExecution.GeoNearExecution`, `MongoQueryExecution.PagedExecution`, `MongoQueryExecution.PagingGeoNearExecution`, `MongoQueryExecution.SlicedExecution`, `MongoQueryExecution.UpdateExecution`, `MongoQueryExecution.VectorSearchExecution`, `MongoQueryMethod`, `PartTreeMongoQuery`, `StringBasedAggregation`, `StringBasedMongoQuery`, `VectorSearchAggregation`
- `org.springframework.data.mongodb.repository.support`: `CrudMethodMetadata`, `MappingMongoEntityInformation`, `MongoAnnotationProcessor`, `MongoRepositoryFactory`, `MongoRepositoryFactoryBean`, `MongoRepositoryFragmentsContributor`, `SimpleMongoRepository`, `SpringDataMongodbQuery`
- `org.springframework.data.mongodb.repository.util`: `SliceUtils`
- `org.springframework.data.mongodb.util`: `BsonUtils`, `DotPath`, `DurationUtil`, `MongoClientVersion`, `MongoDbErrorCodes`, `RegexFlags`
- `org.springframework.data.mongodb.util.aggregation`: `TestAggregationContext`
- `org.springframework.data.mongodb.util.encryption`: `EncryptionUtils`
- `org.springframework.data.mongodb.util.json`: `ParameterBindingContext`, `ParameterBindingDocumentCodec`, `ParameterBindingJsonReader`, `ParameterBindingJsonReader.Context`, `ParameterBindingJsonReader.Mark`, `ValueProvider`
- `org.springframework.data.mongodb.util.spel`: `ExpressionUtils`

### Left out

- **differs** (118)
  - `org.springframework.data.*Reactive*` (117, proposed): Reactive APIs (Reactor); the port's data API is asynchronous with Future and Stream, in one style (scope.yaml leaves the reactive stacks, spring-data-r2dbc and spring-webflux, out).
  - `org.springframework.data.*BeanDefinitionParser` (1, proposed): The XML namespace; the port is configured in Dart code and properties.
- **jvm** (11)
  - `org.springframework.data.*Kt` (11, proposed): Kotlin extensions; Dart has extension methods of its own.
- **integration** (3)
  - `org.springframework.data.*Querydsl*` (3, proposed): Querydsl, a Java query library.

## spring-data-redis

### Gap `org.springframework.data.redis`, planned in roadmap/spring_boot_starter_data.md: Redis (RedisTemplate, connections, Pub/Sub, streams, scripts, @RedisHash repositories), postponed indefinitely; the plan is the project's own client (RESP over dart:io). (458)

- `org.springframework.data.redis`: `ClusterRedirectException`, `ClusterStateFailureException`, `ExceptionTranslationStrategy`, `FallbackExceptionTranslationStrategy`, `PassThroughExceptionTranslationStrategy`, `RedisConnectionFailureException`, `RedisSystemException`, `TooManyClusterRedirectionsException`
- `org.springframework.data.redis.annotation`: `EnableRedisListeners`, `RedisListener`, `RedisListenerAnnotationBeanPostProcessor`, `RedisListeners`
- `org.springframework.data.redis.config`: `AbstractRedisListenerEndpoint`, `MessageHandlerMethodFactoryAware`, `MethodRedisListenerEndpoint`, `RedisListenerBootstrapConfiguration`, `RedisListenerConfigUtils`, `RedisListenerConfigurer`, `RedisListenerEndpoint`, `RedisListenerEndpointRegistrar`, `RedisListenerEndpointRegistry`, `SimpleRedisListenerEndpoint`, `SubscriptionForwardingEndpointRegistry`
- `org.springframework.data.redis.connection`: `AbstractRedisConnection`, `BitFieldSubCommands`, `BitFieldSubCommands.AbstractBitFieldSubCommand`, `BitFieldSubCommands.BitFieldGet`, `BitFieldSubCommands.BitFieldGetBuilder`, `BitFieldSubCommands.BitFieldIncrBy`, `BitFieldSubCommands.BitFieldIncrBy.Overflow`, `BitFieldSubCommands.BitFieldIncrByBuilder`, `BitFieldSubCommands.BitFieldSet`, `BitFieldSubCommands.BitFieldSetBuilder`, `BitFieldSubCommands.BitFieldSubCommand`, `BitFieldSubCommands.BitFieldType`, `BitFieldSubCommands.Offset`, `ClusterCommandExecutionFailureException`, `ClusterCommandExecutor`, `ClusterCommandExecutor.ClusterCommandCallback`, `ClusterCommandExecutor.MultiKeyClusterCommandCallback`, `ClusterCommandExecutor.MultiNodeResult`, `ClusterCommandExecutor.NodeResult`, `ClusterInfo`, `ClusterInfo.Info`, `ClusterNodeResourceProvider`, `ClusterSlotHashUtil`, `ClusterTopology`, `ClusterTopologyProvider`, `CompareCondition`, `CompareCondition.ComparisonFunction`, `CompareCondition.ComparisonOperator`, `CompareCondition.Value`, `ConnectionUtils`, `DataType`, `DecoratedRedisConnection`, `DefaultMessage`, `DefaultSortParameters`, `DefaultStringRedisConnection`, `DefaultStringTuple`, `ExpirationOptions`, `ExpirationOptions.Condition`, `ExpirationOptions.ExpirationOptionsBuilder`, `FutureResult`, `Limit`, `Message`, `MessageListener`, `NamedNode`, `PoolException`, `RedisClusterCommands`, `RedisClusterCommands.AddSlots`, `RedisClusterCommandsProvider`, `RedisClusterConfiguration`, `RedisClusterConnection`, `RedisClusterNode`, `RedisClusterNode.Flag`, `RedisClusterNode.LinkState`, `RedisClusterNode.RedisClusterNodeBuilder`, `RedisClusterNode.SlotRange`, `RedisClusterServerCommands`, `RedisCommands`, `RedisCommandsProvider`, `RedisConfiguration`, `RedisConfiguration.ClusterConfiguration`, `RedisConfiguration.DomainSocketConfiguration`, `RedisConfiguration.SentinelConfiguration`, `RedisConfiguration.StaticMasterReplicaConfiguration`, `RedisConfiguration.WithAuthentication`, `RedisConfiguration.WithDatabaseIndex`, `RedisConfiguration.WithDomainSocket`, `RedisConfiguration.WithHostAndPort`, `RedisConfiguration.WithPassword`, `RedisConnection`, `RedisConnectionCommands`, `RedisConnectionFactory`, `RedisGeoCommands`, `RedisGeoCommands.DistanceUnit`, `RedisGeoCommands.GeoCommandArgs`, `RedisGeoCommands.GeoCommandArgs.GeoCommandFlag`, `RedisGeoCommands.GeoLocation`, `RedisGeoCommands.GeoRadiusCommandArgs`, `RedisGeoCommands.GeoRadiusCommandArgs.Flag`, `RedisGeoCommands.GeoSearchCommandArgs`, `RedisGeoCommands.GeoSearchStoreCommandArgs`, `RedisHashCommands`, `RedisHashCommands.HashFieldSetOption`, `RedisHyperLogLogCommands`, `RedisInvalidSubscriptionException`, `RedisJsonCommands`, `RedisKeyCommands`, `RedisListCommands`, `RedisListCommands.Direction`, `RedisListCommands.Position`, `RedisNode`, `RedisNode.NodeType`, `RedisNode.RedisNodeBuilder`, `RedisPassword`, `RedisPipelineException`, `RedisPubSubCommands`, `RedisScriptingCommands`, `RedisSentinelCommands`, `RedisSentinelConfiguration`, `RedisSentinelConnection`, `RedisServer`, `RedisServer.INFO`, `RedisServerCommands`, `RedisServerCommands.FlushOption`, `RedisServerCommands.MigrateOption`, `RedisServerCommands.ShutdownOption`, `RedisSetCommands`, `RedisSocketConfiguration`, `RedisStandaloneConfiguration`, `RedisStaticMasterReplicaConfiguration`, `RedisStreamCommands`, `RedisStreamCommands.MaxLenTrimStrategy`, `RedisStreamCommands.MinIdTrimStrategy`, `RedisStreamCommands.StreamDeletionPolicy`, `RedisStreamCommands.StreamEntryDeletionResult`, `RedisStreamCommands.TrimOperator`, `RedisStreamCommands.TrimOptions`, `RedisStreamCommands.TrimStrategy`, `RedisStreamCommands.XAddOptions`, `RedisStreamCommands.XClaimOptions`, `RedisStreamCommands.XClaimOptions.XClaimOptionsBuilder`, `RedisStreamCommands.XDelOptions`, `RedisStreamCommands.XPendingOptions`, `RedisStreamCommands.XTrimOptions`, `RedisStringCommands`, `RedisStringCommands.BitOperation`, `RedisSubscribedConnectionException`, `RedisTxCommands`, `RedisZSetCommands`, `RedisZSetCommands.Range.Boundary`, `RedisZSetCommands.ZAddArgs`, `RedisZSetCommands.ZAddArgs.Flag`, `ReturnType`, `SetCondition`, `SetCondition.KeyCondition`, `SortParameters`, `SortParameters.Order`, `SortParameters.Range`, `StringRedisConnection`, `StringRedisConnection.StringTuple`, `Subscription`, `SubscriptionListener`, `ValueEncoding`, `ValueEncoding.RedisValueEncoding`
- `org.springframework.data.redis.connection.convert`: `Converters`, `ListConverter`, `MapConverter`, `SetConverter`, `StringToRedisClientInfoConverter`, `TransactionResultConverter`
- `org.springframework.data.redis.connection.json`: `JsonPath`, `JsonSetCondition`, `JsonSetCondition.PathCondition`, `JsonType`, `JsonValue`
- `org.springframework.data.redis.connection.stream`: `ByteBufferRecord`, `ByteRecord`, `Consumer`, `MapRecord`, `ObjectRecord`, `PendingMessage`, `PendingMessages`, `PendingMessagesSummary`, `ReadOffset`, `Record`, `RecordId`, `StreamInfo`, `StreamInfo.XInfoConsumer`, `StreamInfo.XInfoConsumers`, `StreamInfo.XInfoGroup`, `StreamInfo.XInfoGroups`, `StreamInfo.XInfoObject`, `StreamInfo.XInfoStream`, `StreamOffset`, `StreamReadOptions`, `StreamRecords`, `StreamRecords.RecordBuilder`, `StringRecord`
- `org.springframework.data.redis.connection.util`: `AbstractSubscription`, `ByteArraySet`, `ByteArrayWrapper`
- `org.springframework.data.redis.connection.zset`: `Aggregate`, `DefaultTuple`, `Tuple`, `Weights`
- `org.springframework.data.redis.core`: `BoundGeoOperations`, `BoundHashFieldExpirationOperations`, `BoundHashOperations`, `BoundKeyExpirationOperations`, `BoundKeyOperations`, `BoundListOperations`, `BoundSetOperations`, `BoundStreamOperations`, `BoundValueOperations`, `BoundZSetOperations`, `BulkMapper`, `ClusterOperations`, `ConvertingCursor`, `Cursor`, `Cursor.CursorId`, `DefaultTypedTuple`, `DeleteSpec`, `DeleteSpec.ComparisonSpec`, `ExpireChanges`, `ExpireChanges.ExpiryChangeState`, `GeoOperations`, `HashMapperProvider`, `HashOperations`, `HyperLogLogOperations`, `JsonOperations`, `JsonOperations.JsonArrayAtIndex`, `JsonOperations.JsonArraySpec`, `JsonOperations.JsonAtKeySpec`, `JsonOperations.JsonAtKeysSpec`, `JsonOperations.JsonBooleanSpec`, `JsonOperations.JsonKeySupport`, `JsonOperations.JsonMultiGetSpec`, `JsonOperations.JsonPathResult`, `JsonOperations.JsonResult`, `JsonOperations.JsonResults`, `JsonOperations.JsonSet`, `JsonOperations.JsonSetSpec`, `JsonOperations.JsonStringSpec`, `JsonOperations.PathSpec`, `KeyBoundCursor`, `KeyScanOptions`, `ListOperations`, `ListOperations.MoveFrom`, `ListOperations.MoveTo`, `PartialUpdate`, `PartialUpdate.PropertyUpdate`, `PartialUpdate.UpdateCommand`, `RedisAccessor`, `RedisCallback`, `RedisClusterCallback`, `RedisCommand`, `RedisConnectionUtils`, `RedisConnectionUtils.RedisConnectionProxy`, `RedisHash`, `RedisJsonOperations`, `RedisJsonOperations.KeyDeleteSpec`, `RedisJsonOperations.KeySpec`, `RedisJsonOperations.KeysDeleteSpec`, `RedisJsonOperations.KeysSpec`, `RedisJsonTemplate`, `RedisKeyExpiredEvent`, `RedisKeyValueAdapter`, `RedisKeyValueAdapter.EnableKeyspaceEvents`, `RedisKeyValueAdapter.ShadowCopy`, `RedisKeyValueTemplate`, `RedisKeyValueTemplate.RedisKeyValueCallback`, `RedisKeyspaceEvent`, `RedisOperations`, `RedisTemplate`, `ScanCursor`, `ScanIteration`, `ScanOptions`, `ScanOptions.ScanOptionsBuilder`, `SessionCallback`, `SetOperations`, `SetSpec`, `SetSpec.ComparisonSpec`, `StreamOperations`, `StringRedisTemplate`, `TimeToLive`, `TimeToLiveAccessor`, `TimeoutUtils`, `ValueOperations`, `ZSetOperations`, `ZSetOperations.TypedTuple`
- `org.springframework.data.redis.core.convert`: `Bucket`, `Bucket.BucketPropertyPath`, `CompositeIndexResolver`, `DefaultRedisTypeMapper`, `GeoIndexedPropertyValue`, `IndexResolver`, `IndexedData`, `KeyspaceConfiguration`, `KeyspaceConfiguration.KeyspaceSettings`, `MappingConfiguration`, `MappingRedisConverter`, `MappingRedisConverter.BinaryKeyspaceIdentifier`, `MappingRedisConverter.KeyspaceIdentifier`, `PathIndexResolver`, `RedisConverter`, `RedisCustomConversions`, `RedisData`, `RedisTypeMapper`, `ReferenceResolver`, `ReferenceResolverImpl`, `RemoveIndexedData`, `SimpleIndexedPropertyValue`, `SpelIndexResolver`
- `org.springframework.data.redis.core.index`: `ConfigurableIndexDefinitionProvider`, `GeoIndexDefinition`, `GeoIndexed`, `IndexConfiguration`, `IndexDefinition`, `IndexDefinition.Condition`, `IndexDefinition.IndexingContext`, `IndexDefinitionProvider`, `IndexDefinitionRegistry`, `IndexValueTransformer`, `Indexed`, `PathBasedRedisIndexDefinition`, `RedisIndexDefinition`, `RedisIndexDefinition.CompositeValueTransformer`, `RedisIndexDefinition.LowercaseIndexValueTransformer`, `RedisIndexDefinition.NoOpValueTransformer`, `RedisIndexDefinition.OrCondition`, `RedisIndexDefinition.PathCondition`, `SimpleIndexDefinition`, `SpelIndexDefinition`
- `org.springframework.data.redis.core.mapping`: `BasicRedisPersistentEntity`, `RedisMappingContext`, `RedisPersistentEntity`, `RedisPersistentProperty`
- `org.springframework.data.redis.core.query`: `QueryUtils`, `SortCriterion`, `SortQuery`, `SortQueryBuilder`
- `org.springframework.data.redis.core.script`: `DefaultRedisScript`, `DefaultScriptExecutor`, `DigestUtils`, `RedisScript`, `ScriptExecutor`, `ScriptingException`
- `org.springframework.data.redis.core.types`: `Expiration`, `Expirations`, `Expirations.TimeToLive`, `Expirations.Timeouts`, `RedisClientInfo`, `RedisClientInfo.INFO`, `RedisClientInfo.RedisClientInfoBuilder`
- `org.springframework.data.redis.domain.geo`: `BoundingBox`, `BoxShape`, `GeoLocation`, `GeoReference`, `GeoReference.GeoCoordinateReference`, `GeoReference.GeoMemberReference`, `GeoShape`, `Metrics`, `RadiusShape`
- `org.springframework.data.redis.hash`: `DecoratingStringHashMapper`, `FlatEric.JsonNodeAdapter`, `FlatEric.JsonNodeAdapterFactory`, `FlatEric.JsonNodeType`, `HashMapper`, `JacksonHashMapper`, `JacksonHashMapper.JacksonHashMapperBuilder`, `ObjectHashMapper`
- `org.springframework.data.redis.listener`: `ChannelTopic`, `KeyExpirationEventMessageListener`, `KeyspaceEventMessageListener`, `PatternTopic`, `RedisMessageListenerContainer`, `Topic`
- `org.springframework.data.redis.listener.adapter`: `HandlerMethodMessageListenerAdapter`, `MessageListenerAdapter`, `RedisListenerExecutionFailedException`
- `org.springframework.data.redis.listener.support`: `CachingTopicResolver`, `PubSubHeaders`, `SimpleTopicResolver`, `TopicResolver`
- `org.springframework.data.redis.messaging`: `RedisMessageSendingOperations`, `RedisMessageSendingTemplate`, `TopicDestinationResolver`
- `org.springframework.data.redis.repository.configuration`: `EnableRedisRepositories`, `RedisRepositoriesRegistrar`, `RedisRepositoryConfigurationExtension`
- `org.springframework.data.redis.repository.core`: `MappingRedisEntityInformation`, `RedisEntityInformation`
- `org.springframework.data.redis.repository.query`: `ExampleQueryMapper`, `RedisOperationChain`, `RedisOperationChain.NearPath`, `RedisOperationChain.PathAndValue`, `RedisPartTreeQuery`, `RedisQueryCreator`
- `org.springframework.data.redis.repository.support`: `QueryByExampleRedisExecutor`, `RedisRepositoryFactory`, `RedisRepositoryFactoryBean`
- `org.springframework.data.redis.serializer`: `GenericJackson2JsonRedisSerializer.GenericJackson2JsonRedisSerializerBuilder`, `GenericJacksonJsonRedisSerializer`, `GenericJacksonJsonRedisSerializer.GenericJacksonJsonRedisSerializerBuilder`, `GenericToStringSerializer`, `JacksonJsonRedisSerializer`, `JacksonObjectReader`, `JacksonObjectWriter`, `RedisElementReader`, `RedisElementWriter`, `RedisJsonSerializer`, `RedisJsonSerializer.Splitter`, `RedisMessageConverters`, `RedisMessageConverters.Builder`, `RedisSerializationContext`, `RedisSerializationContext.RedisSerializationContextBuilder`, `RedisSerializationContext.SerializationPair`, `RedisSerializer`, `SerializationException`, `SerializationUtils`, `SerializerMessageConverter`, `StringRedisSerializer`
- `org.springframework.data.redis.stream`: `Cancelable`, `StreamListener`, `StreamMessageListenerContainer`, `StreamMessageListenerContainer.ConsumerStreamReadRequest`, `StreamMessageListenerContainer.ConsumerStreamReadRequestBuilder`, `StreamMessageListenerContainer.StreamMessageListenerContainerOptions`, `StreamMessageListenerContainer.StreamMessageListenerContainerOptionsBuilder`, `StreamMessageListenerContainer.StreamReadRequest`, `StreamMessageListenerContainer.StreamReadRequestBuilder`, `Subscription`, `Task`, `Task.State`
- `org.springframework.data.redis.support.atomic`: `RedisAtomicDouble`, `RedisAtomicInteger`, `RedisAtomicLong`
- `org.springframework.data.redis.support.collections`: `AbstractRedisCollection`, `CollectionUtils`, `DefaultRedisList`, `DefaultRedisMap`, `DefaultRedisSet`, `DefaultRedisZSet`, `RedisCollection`, `RedisCollectionFactoryBean`, `RedisCollectionFactoryBean.CollectionType`, `RedisList`, `RedisMap`, `RedisProperties`, `RedisSet`, `RedisStore`, `RedisZSet`
- `org.springframework.data.redis.util`: `ByteUtils`, `KeyUtils`, `KeyUtils.SourceKeysFunction`, `RedisClientLibraryInfo`

### Gap `org.springframework.data.redis.cache`, planned in roadmap/spring_boot_starter_data.md: The cache starter's RedisCacheManager (spring.cache.type=redis), with Redis, postponed indefinitely. (17)

- `org.springframework.data.redis.cache`: `BatchStrategies`, `BatchStrategy`, `CacheKeyPrefix`, `CacheStatistics`, `CacheStatisticsCollector`, `CacheStatisticsProvider`, `FixedDurationTtlFunction`, `RedisCache`, `RedisCacheConfiguration`, `RedisCacheManager`, `RedisCacheManager.RedisCacheManagerBuilder`, `RedisCacheWriter`, `RedisCacheWriter.CacheLockingConfiguration`, `RedisCacheWriter.CacheLockingConfigurer`, `RedisCacheWriter.RedisCacheWriterConfigurer`, `RedisCacheWriter.TtlFunction`, `ResetStrategy`

### Left out

- **generator** (1)
  - `org.springframework.data.redis.aot` (1, proposed): Runtime hints of native images; the generator is the port's AOT.
- **differs** (182)
  - `org.springframework.data.*Reactive*` (179, proposed): Reactive APIs (Reactor); the port's data API is asynchronous with Future and Stream, in one style (scope.yaml leaves the reactive stacks, spring-data-r2dbc and spring-webflux, out).
  - `org.springframework.data.redis.stream.StreamReceiver*` (3, proposed): A reactive (Reactor) stream receiver; the port's data API is asynchronous with Future and Stream.
- **integration** (38)
  - `org.springframework.data.redis.connection.jedis` (17, proposed): Jedis, a Java Redis client; the planned client is the project's own.
  - `org.springframework.data.redis.connection.lettuce` (21, proposed): Lettuce, a Java Redis client; the planned client is the project's own.
- **jvm** (13)
  - `org.springframework.data.*Kt` (3, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.data.redis.core.convert.Jsr310Converters` (1, proposed): Converters between java.time types and bytes; Dart has DateTime and Duration.
  - `org.springframework.data.redis.hash.BeanUtilsHashMapper` (1, proposed): Maps objects to hashes through Apache Commons BeanUtils (java.beans).
  - `org.springframework.data.redis.repository.cdi` (5, proposed): CDI (Jakarta Contexts and Dependency Injection), a Java EE container.
  - `org.springframework.data.redis.serializer.Jdk*` (2, proposed): Java serialization.
  - `org.springframework.data.redis.serializer.OxmSerializer` (1, proposed): XML through Spring OXM (scope.yaml leaves spring-oxm out).

## spring-data-relational

### Gap `org.springframework.data.relational.core.EntityLifecycleEventDelegate`, planned in unplanned: Entity callbacks and the application events of each save, delete and load. (1)

- `org.springframework.data.relational.core`: `EntityLifecycleEventDelegate`

### Gap `org.springframework.data.relational.core.mapping.Embedded*`, planned in unplanned: Embedded entities (@Embedded, with a prefix and an on-empty rule), stored in the columns of the owning table. (4)

- `org.springframework.data.relational.core.mapping`: `Embedded`, `Embedded.Empty`, `Embedded.Nullable`, `Embedded.OnEmpty`

### Gap `org.springframework.data.relational.core.mapping.InsertOnlyProperty`, planned in unplanned: A property written by the insert and never by an update. (1)

- `org.springframework.data.relational.core.mapping`: `InsertOnlyProperty`

### Gap `org.springframework.data.relational.core.mapping.Sequence`, planned in unplanned: Ids taken from a named database sequence (@Sequence); the port's generated ids come from identity columns (PostgreSQL) and the rowid (SQLite). (1)

- `org.springframework.data.relational.core.mapping`: `Sequence`

### Gap `org.springframework.data.relational.core.mapping.event`, planned in unplanned: Entity callbacks (BeforeConvertCallback, BeforeSaveCallback, AfterSaveCallback, AfterConvertCallback, BeforeDeleteCallback, AfterDeleteCallback) and the matching application events of each save, delete and load. (22)

- `org.springframework.data.relational.core.mapping.event`: `AbstractRelationalEvent`, `AbstractRelationalEventListener`, `AfterConvertCallback`, `AfterConvertEvent`, `AfterDeleteCallback`, `AfterDeleteEvent`, `AfterSaveCallback`, `AfterSaveEvent`, `BeforeConvertCallback`, `BeforeConvertEvent`, `BeforeDeleteCallback`, `BeforeDeleteEvent`, `BeforeSaveCallback`, `BeforeSaveEvent`, `Identifier`, `RelationalDeleteEvent`, `RelationalEvent`, `RelationalEventWithEntity`, `RelationalSaveEvent`, `WithAggregateChange`, `WithEntity`, `WithId`

### Gap `org.springframework.data.relational.domain.SqlSort*`, planned in unplanned: Sort orders given as SQL expressions (SqlSort.unsafe); the port sorts by properties only. (2)

- `org.springframework.data.relational.domain`: `SqlSort`, `SqlSort.SqlOrder`

### Gap `org.springframework.data.relational.repository.query.RelationalExampleMapper`, planned in unplanned: Query by Example (Example, ExampleMatcher, QueryByExampleExecutor, FluentQuery), which SimpleJdbcRepository implements. (1)

- `org.springframework.data.relational.repository.query`: `RelationalExampleMapper`

### Found types with members missing (14)

- `org.springframework.data.relational.core.conversion.MappingRelationalConverter` (Dart `EntityConverter`), 18 of 19: `doReadProjection`, `getConversionContext`, `getEnvironment`, `getPotentiallyConvertedSimpleRead`, `getPotentiallyConvertedSimpleWrite`, `getPropertyAccessor`, `introspectProjection`, `newProjectingConversionContext`, `newValueProvider`, `project`, `readAggregate`, `readAssociation`, `readCollectionOrArray`, `readMap`, `readValue`, `setApplicationContext`, `unwrap`, `writeValue`
- `org.springframework.data.relational.core.conversion.RelationalConverter` (Dart `EntityConverter`), 8 of 9: `getConversionService`, `getEntityInstantiators`, `getMappingContext`, `getPropertyAccessor`, `introspectProjection`, `project`, `readValue`, `writeValue`
- `org.springframework.data.relational.core.dialect.Dialect` (Dart `SqlDialect`), 14 of 15: `getArraySupport`, `getConverters`, `getExistsFunction`, `getIdGeneration`, `getIdentifierProcessing`, `getInsertRenderContext`, `getLikeEscaper`, `getSelectContext`, `getUpsertRenderContext`, `limit`, `lock`, `orderByNullHandling`, `simpleTypes`, `supportsSingleQueryLoading`
- `org.springframework.data.relational.core.dialect.PostgresDialect`, 9 of 9: `getArraySupport`, `getConverters`, `getExistsFunction`, `getIdGeneration`, `getIdentifierProcessing`, `getUpsertRenderContext`, `limit`, `lock`, `simpleTypes`
- `org.springframework.data.relational.core.mapping.DefaultNamingStrategy` (Dart `NamingStrategy`), 2 of 3: `INSTANCE`, `setForeignKeyNaming`
- `org.springframework.data.relational.core.mapping.NamingStrategy`, 2 of 5: `getKeyColumn`, `getSchema`
- `org.springframework.data.relational.core.mapping.RelationalMappingContext`, 11 of 13: `applyDefaults`, `createPersistentEntity`, `createPersistentProperty`, `getAggregatePath`, `isForceQuote`, `isSingleQueryLoadingEnabled`, `setApplicationContext`, `setEnvironment`, `setForceQuote`, `setSingleQueryLoadingEnabled`, `setSqlIdentifierSanitizer`
- `org.springframework.data.relational.core.mapping.RelationalPersistentEntity` (Dart `PersistentEntity`), 1 of 2: `getQualifiedTableName`
- `org.springframework.data.relational.core.mapping.RelationalPersistentProperty` (Dart `PersistentProperty`), 12 of 14: `getEmbeddedPrefix`, `getKeyColumn`, `getQualifierColumnType`, `getReverseColumnName`, `getSequence`, `hasExplicitColumnName`, `hasSequence`, `isEmbedded`, `isInsertOnly`, `isOrdered`, `isQualified`, `shouldCreateEmptyEmbedded`
- `org.springframework.data.relational.core.mapping.Table`, 1 of 3: `name`
- `org.springframework.data.relational.core.query.Criteria`, 14 of 16: `and`, `from`, `getColumn`, `getCombinator`, `getComparator`, `getGroup`, `getPrevious`, `getValue`, `hasPrevious`, `ignoreCase`, `isGroup`, `isIgnoreCase`, `or`, `where`
- `org.springframework.data.relational.core.sql.render.SqlRenderer` (Dart `SqlGenerator`), 2 of 2: `create`, `render`
- `org.springframework.data.relational.core.sqlgeneration.SqlGenerator`, 2 of 2: `findAll`, `getAliasFactory`
- `org.springframework.data.relational.repository.query.RelationalParametersParameterAccessor` (Dart `Criteria`), 2 of 2: `getBindableParameters`, `getValues`

### Left out

- **generator** (12)
  - `org.springframework.data.relational.RelationalManagedTypes` (1, proposed): The entity types found at startup; the generator lists them at build time.
  - `org.springframework.data.relational.core.mapping.BasicRelationalPersistentProperty` (1, proposed): A persistent property read by reflection; the generator describes each property at build time (PersistentProperty).
  - `org.springframework.data.relational.repository.query` (8, proposed): Relational query creation and parameters of query methods, prepared at build time (PartTree and QueryMethod constants); the stores turn a Criteria into SQL.
  - `org.springframework.data.relational.repository.support` (2, proposed): Entity information and the query lookup strategy, decided by the generator at build time.
- **internal** (200)
  - `org.springframework.data.relational.auditing.RelationalAuditingCallback` (1, proposed): The entity callback that audits before a save; the repositories call AuditingHandler before they save.
  - `org.springframework.data.relational.core.DialectCapable` (1, proposed): An interface of objects that have a dialect; the stores have their SqlDialect.
  - `org.springframework.data.relational.core.conversion` (50, proposed): Spring Data Relational's aggregate change model (DbAction, AggregateChange, the entity writers) and converter; JdbcDataStore writes an aggregate with its children its own way, EntityConverter converts.
  - `org.springframework.data.relational.core.dialect` (14, proposed): The parts of a dialect (limit, lock, escaping, insert and null ordering clauses); SqlDialect and its implementations have them.
  - `org.springframework.data.relational.core.mapping.AggregatePath*` (5, proposed): Paths through an aggregate with their tables and columns; JdbcDataStore and SqlGenerator walk an aggregate's children their own way.
  - `org.springframework.data.relational.core.mapping.OptimisticLockingUtils` (1, proposed): Helpers of optimistic locking; the stores check the @Version themselves.
  - `org.springframework.data.relational.core.mapping.PersistentPropertyTranslator` (1, proposed): Translates property names to column names for the row document; SqlGenerator maps properties to columns.
  - `org.springframework.data.relational.core.mapping.RelationalPredicates` (1, proposed): Predicates over persistent properties; the generator describes each property at build time.
  - `org.springframework.data.relational.core.mapping.SqlIdentifierSanitizer` (1, proposed): Checks the identifiers derived from names; the dialect quotes every table and column name.
  - `org.springframework.data.relational.core.sql` (122, proposed): The SQL statement builder (StatementBuilder, Select, Conditions, Expressions) Spring Data renders its SQL with; the port's SqlGenerator and dialects write the SQL text, applications write SQL in @Query or JdbcClient.
  - `org.springframework.data.relational.core.sqlgeneration` (2, proposed): SQL of single-query loading of aggregates; SqlGenerator writes the port's SQL.
  - `org.springframework.data.relational.domain.RowDocument` (1, proposed): A row read as a document, the inner format of single-query loading; JdbcDataStore reads rows its own way.
- **differs** (12)
  - `org.springframework.data.relational.core.conversion.DbActionExecutionException` (1, proposed): Wraps a failed write; the port's stores throw the DataAccessException itself (DuplicateKeyException, OptimisticLockingFailureException...).
  - `org.springframework.data.relational.core.dialect.*ArrayColumns*` (3, proposed): Collections stored in database array columns; the port stores a collection as child rows (@MappedCollection) or as JSON (@Json), and a collection property with neither is a problem reported before any statement runs (CollectionColumns).
  - `org.springframework.data.relational.core.mapping.ForeignKeyNaming` (1, proposed): Whether DefaultNamingStrategy renames the foreign key columns; a NamingStrategy bean of the application names them.
  - `org.springframework.data.relational.core.query.Criteria$CriteriaStep` (1, proposed): The fluent builder of a Criteria (where(...).is(...)); the port's Criteria is built from the Part and OrPart lists of a derived query.
  - `org.springframework.data.relational.core.query.CriteriaDefinition*` (3, proposed): The fluent builder of a Criteria (where(...).is(...)); the port's Criteria is built from the Part and OrPart lists of a derived query.
  - `org.springframework.data.relational.core.query.Query` (1, proposed): The query object of JdbcAggregateTemplate; DataStore's find, count, exists and deleteWhere take a Criteria, a Sort, an offset and a limit as named parameters.
  - `org.springframework.data.relational.core.query.Update` (1, proposed): The update of R2DBC's template (update(Query, Update)); scope.yaml leaves spring-data-r2dbc out.
  - `org.springframework.data.relational.core.query.ValueFunction` (1, proposed): A value function of R2DBC's criteria; scope.yaml leaves spring-data-r2dbc out.
- **integration** (8)
  - `org.springframework.data.relational.core.dialect.*Db2*` (1, proposed): A dialect of a database the port has no driver for (DB2); the port has SQLite and PostgreSQL.
  - `org.springframework.data.relational.core.dialect.H2Dialect` (1, proposed): A dialect of a database the port has no driver for (H2); the port has SQLite and PostgreSQL.
  - `org.springframework.data.relational.core.dialect.HsqlDbDialect` (1, proposed): A dialect of a database the port has no driver for (HSQLDB); the port has SQLite and PostgreSQL.
  - `org.springframework.data.relational.core.dialect.MariaDbDialect` (1, proposed): A dialect of a database the port has no driver for (MariaDB); the port has SQLite and PostgreSQL.
  - `org.springframework.data.relational.core.dialect.MySqlDialect` (1, proposed): A dialect of a database the port has no driver for (MySQL); the port has SQLite and PostgreSQL.
  - `org.springframework.data.relational.core.dialect.OracleDialect` (1, proposed): A dialect of a database the port has no driver for (Oracle); the port has SQLite and PostgreSQL.
  - `org.springframework.data.relational.core.dialect.SqlServer*` (2, proposed): A dialect of a database the port has no driver for (SQL Server); the port has SQLite and PostgreSQL.
- **jvm** (1)
  - `org.springframework.data.*Kt` (1, proposed): Kotlin extensions; Dart has extension methods of its own.

## spring-data-rest-core

### Gap `org.springframework.data.rest`, planned in unplanned: Spring Data REST, repositories exported as hypermedia REST resources. (88)

- `org.springframework.data.rest.core`: `AggregateReference`, `AssociationAggregateReference`, `Path`, `RepositoryConstraintViolationException`, `ResolvingAggregateReference`, `StringToLdapNameConverter`, `UriToEntityConverter`, `ValidationErrors`
- `org.springframework.data.rest.core.annotation`: `Description`, `HandleAfterCreate`, `HandleAfterDelete`, `HandleAfterLinkDelete`, `HandleAfterLinkSave`, `HandleAfterSave`, `HandleBeforeCreate`, `HandleBeforeDelete`, `HandleBeforeLinkDelete`, `HandleBeforeLinkSave`, `HandleBeforeSave`, `RepositoryEventHandler`, `RepositoryRestResource`, `RepositoryRestResource.None`, `RestResource`
- `org.springframework.data.rest.core.config`: `EntityLookupRegistrar`, `EntityLookupRegistrar.IdMappingRegistrar`, `EntityLookupRegistrar.LookupRegistrar`, `EntityLookupRegistrar.LookupRegistrar.Lookup`, `EnumTranslationConfiguration`, `JsonSchemaFormat`, `MetadataConfiguration`, `Projection`, `ProjectionDefinitionConfiguration`, `RepositoryRestConfiguration`, `ResourceMappingConfiguration`
- `org.springframework.data.rest.core.event`: `AbstractRepositoryEventListener`, `AfterCreateEvent`, `AfterDeleteEvent`, `AfterLinkDeleteEvent`, `AfterLinkSaveEvent`, `AfterSaveEvent`, `AnnotatedEventHandlerInvoker`, `BeforeCreateEvent`, `BeforeDeleteEvent`, `BeforeLinkDeleteEvent`, `BeforeLinkSaveEvent`, `BeforeSaveEvent`, `ExceptionEvent`, `LinkedEntityEvent`, `RepositoryEvent`, `ValidatingRepositoryEventListener`
- `org.springframework.data.rest.core.mapping`: `AnnotationBasedResourceDescription`, `CollectionResourceMapping`, `ConfigurableHttpMethods`, `CrudMethodsSupportedHttpMethods`, `ExposureConfiguration`, `ExposureConfigurer`, `ExposureConfigurer.AggregateResourceHttpMethodsFilter`, `ExposureConfigurer.AssociationResourceHttpMethodsFilter`, `HttpMethods`, `MethodResourceMapping`, `ParameterMetadata`, `ParametersMetadata`, `PersistentEntitiesResourceMappings`, `PropertyAwareResourceMapping`, `RepositoryDetectionStrategy`, `RepositoryDetectionStrategy.RepositoryDetectionStrategies`, `RepositoryResourceMappings`, `ResolvableResourceDescriptionSupport`, `ResourceDescription`, `ResourceMapping`, `ResourceMappings`, `ResourceMetadata`, `ResourceType`, `SearchResourceMappings`, `SimpleResourceDescription`, `SupportedHttpMethods`, `SupportedHttpMethods.NoSupportedMethods`, `TypedResourceDescription`
- `org.springframework.data.rest.core.projection`: `ProjectionDefinitions`
- `org.springframework.data.rest.core.support`: `DefaultSelfLinkProvider`, `EntityLookup`, `EntityLookupSupport`, `RepositoryRelProvider`, `ResourceStringUtils`, `SelfLinkProvider`, `SimpleRelProvider`, `UnwrappingRepositoryInvokerFactory`
- `org.springframework.data.rest.core.util`: `MapUtils`

## spring-data-rest-hal-explorer

## spring-data-rest-webmvc

### Gap `org.springframework.data.rest`, planned in unplanned: Spring Data REST, repositories exported as hypermedia REST resources. (111)

- `org.springframework.data.rest.webmvc`: `BasePathAwareController`, `BasePathAwareHandlerMapping`, `BaseUri`, `ControllerUtils`, `EmbeddedResourcesAssembler`, `HttpHeadersPreparer`, `IncomingRequest`, `PersistentEntityResource`, `PersistentEntityResource.Builder`, `PersistentEntityResourceAssembler`, `ProfileController`, `ProfileResourceProcessor`, `RepositoryController`, `RepositoryLinksResource`, `RepositoryRestController`, `RepositoryRestDispatcherServlet`, `RepositoryRestExceptionHandler`, `RepositoryRestHandlerAdapter`, `RepositoryRestHandlerMapping`, `RepositorySearchesResource`, `RepresentationModelAssemblers`, `ResourceNotFoundException`, `ResourceStatus.StatusAndHeaders`, `RestControllerConfiguration`, `RestMediaTypes`, `RootResourceInformation`
- `org.springframework.data.rest.webmvc.alps`: `AlpsController`, `AlpsJacksonJsonHttpMessageConverter`, `RootResourceInformationToAlpsDescriptorConverter`
- `org.springframework.data.rest.webmvc.config`: `CorsConfigurationAware`, `PersistentEntityResourceAssemblerArgumentResolver`, `PersistentEntityResourceHandlerMethodArgumentResolver`, `ProjectionDefinitionRegistar`, `RepositoryRestConfigurer`, `RepositoryRestMvcConfiguration`, `RepresentationModelAssemblersArgumentResolver`, `ResourceMetadataHandlerMethodArgumentResolver`, `RootResourceInformationHandlerMethodArgumentResolver`, `StaticResourceProvider`
- `org.springframework.data.rest.webmvc.convert`: `UriListHttpMessageConverter`
- `org.springframework.data.rest.webmvc.json`: `AggregateReferenceResolvingModule`, `BindContextFactory`, `DomainObjectReader`, `EnumTranslator`, `Jackson2MappingAwareSortTranslator.SortTranslator`, `Jackson2Serializers.EnumTranslatingDeserializer`, `Jackson2Serializers.EnumTranslatingSerializer`, `JacksonMappingAwareSortTranslator`, `JacksonMappingAwareSortTranslator.SortTranslator`, `JacksonMetadata`, `JacksonSerializers`, `JacksonSerializers.EnumTranslatingDeserializer`, `JacksonSerializers.EnumTranslatingSerializer`, `JsonSchema`, `JsonSchema.Definitions`, `JsonSchema.EnumProperty`, `JsonSchema.JsonSchemaProperty`, `JsonSchemaPropertyCustomizer`, `MappedJacksonProperties`, `MappingAwareDefaultedPageableArgumentResolver`, `MappingAwarePageableArgumentResolver`, `MappingAwareSortArgumentResolver`, `PersistentEntitiesBindContextFactory`, `PersistentEntityJackson2Module.AssociationUriResolvingDeserializerModifier`, `PersistentEntityJackson2Module.AssociationUriResolvingDeserializerModifier.ValueInstantiatorCustomizer`, `PersistentEntityJackson2Module.LookupObjectSerializer`, `PersistentEntityJackson2Module.UriStringDeserializer`, `PersistentEntityJacksonModule`, `PersistentEntityJacksonModule.AssociationUriResolvingDeserializerModifier`, `PersistentEntityJacksonModule.AssociationUriResolvingDeserializerModifier.ValueInstantiatorCustomizer`, `PersistentEntityJacksonModule.LookupObjectSerializer`, `PersistentEntityJacksonModule.UriStringDeserializer`, `PersistentEntityToJsonSchemaConverter`, `PersistentEntityToJsonSchemaConverter.ValueTypeSchemaPropertyCustomizerFactory`, `SortTranslator`
- `org.springframework.data.rest.webmvc.json.patch`: `BindContext`, `JsonPatchPatchConverter`, `Patch`, `PatchConverter`, `PatchException`, `PatchOperation`
- `org.springframework.data.rest.webmvc.mapping`: `Associations`, `DefaultLinkCollector`, `LinkCollector`
- `org.springframework.data.rest.webmvc.spi`: `BackendIdConverter`, `BackendIdConverter.DefaultIdConverter`
- `org.springframework.data.rest.webmvc.support`: `BackendId`, `BackendIdHandlerMethodArgumentResolver`, `ConstraintViolationExceptionMessage`, `ConstraintViolationMessage`, `DefaultExcerptProjector`, `DefaultedPageable`, `DefaultedPageableHandlerMethodArgumentResolver`, `DomainClassResolver`, `ETag`, `ETagArgumentResolver`, `ETagDoesntMatchException`, `ExceptionMessage`, `ExcerptProjector`, `HttpMethodHandlerMethodArgumentResolver`, `JpaHelper`, `PagingAndSortingTemplateVariables`, `PersistentEntityProjector`, `PersistentEntityResourceProcessor`, `Projector`, `RepositoryConstraintViolationExceptionMessage`, `RepositoryConstraintViolationExceptionMessage.ValidationError`, `RepositoryEntityLinks`, `RepositoryLinkBuilder`
- `org.springframework.data.rest.webmvc.util`: `InputStreamHttpInputMessage`, `UriUtils`
