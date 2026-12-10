# Spring Framework

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `spring-aop` | in | 24 / 37 | 13 | 0 | 96 / 121 | 0 / 0 |
| `spring-aspects` | out (generator), proposed: AspectJ weaving; the generator writes the proxies at build time. |  |  |  |  |  |
| `spring-beans` | in | 68 / 69 | 1 | 0 | 300 / 496 | 0 / 0 |
| `spring-context` | in | 147 / 229 | 82 | 0 | 371 / 805 | 0 / 0 |
| `spring-context-indexer` | out (generator), proposed: A javac index of components; the generator scans at build time. |  |  |  |  |  |
| `spring-context-support` | in | 0 / 11 | 11 | 0 | 0 / 0 | 0 / 0 |
| `spring-core` | in | 96 / 98 | 2 | 0 | 415 / 658 | 0 / 0 |
| `spring-core-test` | out (jvm), proposed: Tests of Java code generation and compilation (AOT on the JVM). |  |  |  |  |  |
| `spring-expression` | in | 44 / 44 | 0 | 0 | 86 / 333 | 0 / 0 |
| `spring-instrument` | out (jvm), proposed: A JVM agent (load-time weaving). |  |  |  |  |  |
| `spring-jdbc` | in | 41 / 77 | 36 | 0 | 211 / 292 | 0 / 0 |
| `spring-jms` | out (jvm), proposed: JMS, a Java API; no JMS broker client in Dart. |  |  |  |  |  |
| `spring-messaging` | in | 1 / 164 | 163 | 0 | 0 / 0 | 0 / 0 |
| `spring-orm` | out (jvm), proposed: JPA and Hibernate, Java ORMs; the data starter is Spring Data JDBC's model. |  |  |  |  |  |
| `spring-oxm` | out (jvm), proposed: XML marshalling (JAXB, XStream). |  |  |  |  |  |
| `spring-r2dbc` | out (differs), proposed: Reactive database access; Dart's database access is asynchronous already. |  |  |  |  |  |
| `spring-test` | in | 22 / 43 | 21 | 0 | 63 / 87 | 0 / 0 |
| `spring-tx` | in | 45 / 64 | 19 | 0 | 118 / 194 | 0 / 0 |
| `spring-web` | in | 159 / 259 | 100 | 0 | 612 / 1152 | 0 / 0 |
| `spring-webflux` | out (differs), proposed: The reactive web stack; the port has one web stack, asynchronous, in the style of Web MVC. |  |  |  |  |  |
| `spring-webmvc` | in | 23 / 155 | 132 | 0 | 197 / 257 | 0 / 0 |
| `spring-websocket` | in | 14 / 100 | 86 | 0 | 64 / 102 | 0 / 0 |

## spring-aop

### Gap `org.springframework.aop.interceptor.*MonitoringInterceptor`, planned in unplanned: Ready-made timing interceptors (PerformanceMonitorInterceptor). (1)

- `org.springframework.aop.interceptor`: `AbstractMonitoringInterceptor`

### Gap `org.springframework.aop.interceptor.*TraceInterceptor`, planned in unplanned: Ready-made tracing interceptors (SimpleTraceInterceptor, CustomizableTraceInterceptor). (3)

- `org.springframework.aop.interceptor`: `AbstractTraceInterceptor`, `CustomizableTraceInterceptor`, `SimpleTraceInterceptor`

### Gap `org.springframework.aop.interceptor.AsyncUncaughtExceptionHandler`, planned in roadmap/spring_boot_starter_scheduling.md: Where the errors of void @Async methods go (the roadmap's @Async on the pool, an open question there). (1)

- `org.springframework.aop.interceptor`: `AsyncUncaughtExceptionHandler`

### Gap `org.springframework.aop.interceptor.DebugInterceptor`, planned in unplanned: A ready-made interceptor that logs and counts calls. (1)

- `org.springframework.aop.interceptor`: `DebugInterceptor`

### Gap `org.springframework.aop.interceptor.PerformanceMonitorInterceptor`, planned in unplanned: Ready-made timing interceptors (PerformanceMonitorInterceptor). (1)

- `org.springframework.aop.interceptor`: `PerformanceMonitorInterceptor`

### Gap `org.springframework.aop.interceptor.SimpleAsyncUncaughtExceptionHandler`, planned in roadmap/spring_boot_starter_scheduling.md: The default handler of the errors of void @Async methods. (1)

- `org.springframework.aop.interceptor`: `SimpleAsyncUncaughtExceptionHandler`

### Gap `org.springframework.aop.support.ControlFlowPointcut`, planned in unplanned: A pointcut that matches by the call stack (cflow). (1)

- `org.springframework.aop.support`: `ControlFlowPointcut`

### Gap `org.springframework.aop.target.HotSwappableTargetSource`, planned in unplanned: Swapping the target of a proxy at run time. (1)

- `org.springframework.aop.target`: `HotSwappableTargetSource`

### Gap `org.springframework.aop.target.dynamic`, planned in unplanned: Refreshable target sources (a bean replaced behind its proxy). (3)

- `org.springframework.aop.target.dynamic`: `AbstractRefreshableTargetSource`, `BeanFactoryRefreshableTargetSource`, `Refreshable`

### Found types with members missing (15)

- `org.aopalliance.intercept.MethodInvocation` (Dart `AopTarget`), 1 of 1: `getMethod`
- `org.springframework.aop.Advisor`, 2 of 3: `EMPTY_ADVICE`, `isPerInstance`
- `org.springframework.aop.Pointcut`, 3 of 3: `TRUE`, `getClassFilter`, `getMethodMatcher`
- `org.springframework.aop.aspectj.AspectJExpressionPointcut` (Dart `ExpressionPointcut`), 8 of 10: `getClassFilter`, `getCurrentProxiedBeanName`, `getMethodMatcher`, `getPointcutExpression`, `setBeanFactory`, `setParameterNames`, `setParameterTypes`, `setPointcutDeclarationScope`
- `org.springframework.aop.aspectj.annotation.AnnotationAwareAspectJAutoProxyCreator` (Dart `AspectAutoProxyCreator`), 6 of 6: `findCandidateAdvisors`, `initBeanFactory`, `isEligibleAspectBean`, `isInfrastructureClass`, `setAspectJAdvisorFactory`, `setIncludePatterns`
- `org.springframework.aop.aspectj.annotation.AspectMetadata`, 7 of 7: `getAjType`, `getAspectClass`, `getAspectName`, `getPerClausePointcut`, `isLazilyInstantiated`, `isPerThisOrPerTarget`, `isPerTypeWithin`
- `org.springframework.aop.framework.Advised` (Dart `AdvisedWrapper`), 15 of 19: `getAdvisorCount`, `getAdvisors`, `getProxiedInterfaces`, `getTargetSource`, `indexOf`, `isExposeProxy`, `isFrozen`, `isInterfaceProxied`, `isPreFiltered`, `isProxyTargetClass`, `replaceAdvisor`, `setExposeProxy`, `setPreFiltered`, `setTargetSource`, `toProxyConfigString`
- `org.springframework.aop.framework.AdvisedSupport` (Dart `AdvisedWrapper`), 27 of 31: `EMPTY_TARGET_SOURCE`, `addAdvisors`, `addInterface`, `adviceChanged`, `adviceIncluded`, `copyConfigurationFrom`, `countAdvicesOfType`, `getAdvisorChainFactory`, `getAdvisorCount`, `getAdvisors`, `getAdvisorsInternal`, `getInterceptorsAndDynamicInterceptionAdvice`, `getProxiedInterfaces`, `getTargetClass`, `getTargetSource`, `indexOf`, `isInterfaceProxied`, `isPreFiltered`, `removeInterface`, `replaceAdvisor`, `setAdvisorChainFactory`, `setInterfaces`, `setPreFiltered`, `setTarget`, `setTargetClass`, `setTargetSource`, `toProxyConfigString`
- `org.springframework.aop.framework.AopProxyFactory`, 1 of 1: `createAopProxy`
- `org.springframework.aop.framework.ProxyFactory`, 1 of 2: `getProxyClass`
- `org.springframework.aop.support.AopUtils`, 12 of 13: `canApply`, `findAdvisorsThatCanApply`, `getMostSpecificMethod`, `getTargetClass`, `invokeJoinpointUsingReflection`, `isCglibProxy`, `isEqualsMethod`, `isFinalizeMethod`, `isHashCodeMethod`, `isJdkDynamicProxy`, `isToStringMethod`, `selectInvocableMethod`
- `org.springframework.aop.support.ComposablePointcut`, 2 of 4: `getClassFilter`, `getMethodMatcher`
- `org.springframework.aop.support.NameMatchMethodPointcut`, 4 of 5: `addMethodName`, `isMatch`, `setMappedName`, `setMappedNames`
- `org.springframework.aop.support.StaticMethodMatcherPointcut` (Dart `AopPointcut`), 3 of 3: `getClassFilter`, `getMethodMatcher`, `setClassFilter`
- `org.springframework.aop.support.annotation.AnnotationMatchingPointcut`, 4 of 4: `forClassAnnotation`, `forMethodAnnotation`, `getClassFilter`, `getMethodMatcher`

### Left out

- **differs** (59)
  - `org.aopalliance.aop.Advice` (1, proposed): The advice marker; advice is a MethodInterceptor or an @Aspect method (@Before, @AfterReturning, @AfterThrowing, @After, @Around).
  - `org.aopalliance.intercept.Constructor*` (2, proposed): Constructor interception; generated proxies advise members, not constructors.
  - `org.springframework.aop.AfterAdvice` (1, proposed): The advice interfaces of ProxyFactory; advice is a MethodInterceptor or an @Aspect method (@Before, @AfterReturning, @AfterThrowing).
  - `org.springframework.aop.AfterReturningAdvice` (1, proposed): The advice interfaces of ProxyFactory; advice is a MethodInterceptor or an @Aspect method (@Before, @AfterReturning, @AfterThrowing).
  - `org.springframework.aop.BeforeAdvice` (1, proposed): The advice interfaces of ProxyFactory; advice is a MethodInterceptor or an @Aspect method (@Before, @AfterReturning, @AfterThrowing).
  - `org.springframework.aop.ClassFilter` (1, proposed): An AopPointcut tests the member signature and the bean name in one check.
  - `org.springframework.aop.DynamicIntroductionAdvice` (1, proposed): Introductions are @DeclareParents, written into the generated proxies.
  - `org.springframework.aop.Introduction*` (4, proposed): Introductions are @DeclareParents, written into the generated proxies.
  - `org.springframework.aop.MethodBeforeAdvice` (1, proposed): The advice interfaces of ProxyFactory; advice is a MethodInterceptor or an @Aspect method (@Before, @AfterReturning, @AfterThrowing).
  - `org.springframework.aop.MethodMatcher` (1, proposed): An AopPointcut tests the member signature and the bean name in one check.
  - `org.springframework.aop.TargetSource` (1, proposed): A generated proxy calls its bean directly; a lazy target is a @Lazy injection point or an ObjectProvider.
  - `org.springframework.aop.ThrowsAdvice` (1, proposed): The advice interfaces of ProxyFactory; advice is a MethodInterceptor or an @Aspect method (@Before, @AfterReturning, @AfterThrowing).
  - `org.springframework.aop.aspectj.TypePatternClassFilter` (1, proposed): A within() pointcut of an ExpressionPointcut.
  - `org.springframework.aop.config` (13, proposed): The aop XML namespace; aspects are annotated classes and Advisor beans.
  - `org.springframework.aop.framework.AbstractSingletonProxyFactoryBean` (1, proposed): A proxy declared as an XML factory bean; aspects, Advisor beans and ProxyFactory.forBean create proxies.
  - `org.springframework.aop.framework.ProxyFactoryBean` (1, proposed): A proxy declared as an XML factory bean; aspects, Advisor beans and ProxyFactory.forBean create proxies.
  - `org.springframework.aop.support.Abstract*PointcutAdvisor` (3, proposed): Advisor base classes; DefaultPointcutAdvisor pairs any pointcut with an interceptor, or an advisor implements PointcutAdvisor.
  - `org.springframework.aop.support.*Regexp*` (3, proposed): Regular expressions over qualified method names; Dart has no packages, and an AopPointcut tests a RegExp on the MethodSignature.
  - `org.springframework.aop.support.ClassFilters` (1, proposed): ComposablePointcut combines pointcuts.
  - `org.springframework.aop.support.*Introduction*` (4, proposed): Introductions are @DeclareParents, written into the generated proxies.
  - `org.springframework.aop.support.DynamicMethodMatcher*` (2, proposed): Pointcuts match at startup; argument checks are args() in an ExpressionPointcut or a check inside the interceptor.
  - `org.springframework.aop.support.MethodMatchers` (1, proposed): ComposablePointcut combines pointcuts.
  - `org.springframework.aop.support.Pointcuts` (1, proposed): ComposablePointcut combines pointcuts.
  - `org.springframework.aop.support.RootClassFilter` (1, proposed): An AopPointcut tests the member signature and the bean name in one check.
  - `org.springframework.aop.support.StaticMethodMatcher` (1, proposed): An AopPointcut tests the member signature and the bean name in one check, at startup.
  - `org.springframework.aop.support.annotation.AnnotationClassFilter` (1, proposed): AnnotationMatchingPointcut matches class or member annotations.
  - `org.springframework.aop.support.annotation.AnnotationMethodMatcher` (1, proposed): AnnotationMatchingPointcut matches class or member annotations.
  - `org.springframework.aop.target` (8, proposed): Swappable target sources (prototype, lazy, bean lookup); a generated proxy calls its bean directly, and a lazy target is a @Lazy injection point or an ObjectProvider.
- **internal** (51)
  - `org.aopalliance.aop.AspectException` (1, proposed): AopConfigException and AopInvocationException.
  - `org.aopalliance.intercept.Interceptor` (1, proposed): The AOP Alliance base interfaces; the port's MethodInterceptor and MethodInvocation stand alone.
  - `org.aopalliance.intercept.Invocation` (1, proposed): The AOP Alliance base interfaces; the port's MethodInterceptor and MethodInvocation stand alone.
  - `org.aopalliance.intercept.Joinpoint` (1, proposed): The AOP Alliance base interfaces; the port's MethodInterceptor and MethodInvocation stand alone.
  - `org.springframework.aop.ProxyMethodInvocation` (1, proposed): A MethodInvocation that knows its proxy; AopContext.currentProxy gives it.
  - `org.springframework.aop.SpringProxy` (1, proposed): A marker of Spring's proxies; the container knows its generated proxies.
  - `org.springframework.aop.TargetClassAware` (1, proposed): The target class behind a proxy; AopTarget and AopUtils give it.
  - `org.springframework.aop.aspectj.AbstractAspectJAdvice` (1, proposed): Spring runs AspectJ's weaver library to match and run advice; the port parses pointcut expressions itself and runs every kind of advice through AspectAdviceInterceptor.
  - `org.springframework.aop.aspectj.*AspectInstanceFactory` (8, proposed): Factories of aspect instances; AspectAdviceInterceptor gets its aspect from a function over the bean factory.
  - `org.springframework.aop.aspectj.AspectJA*` (7, proposed): Spring runs AspectJ's weaver library to match and run advice; the port parses pointcut expressions itself and runs every kind of advice through AspectAdviceInterceptor.
  - `org.springframework.aop.aspectj.AspectJExpressionPointcutAdvisor` (1, proposed): An advisor of an AspectJ expression; DefaultPointcutAdvisor takes an ExpressionPointcut.
  - `org.springframework.aop.aspectj.AspectJM*` (1, proposed): Spring runs AspectJ's weaver library to match and run advice; the port parses pointcut expressions itself and runs every kind of advice through AspectAdviceInterceptor.
  - `org.springframework.aop.aspectj.AspectJP*` (3, proposed): Spring runs AspectJ's weaver library to match and run advice; the port parses pointcut expressions itself and runs every kind of advice through AspectAdviceInterceptor.
  - `org.springframework.aop.aspectj.InstantiationModelAwarePointcutAdvisor` (1, proposed): Advisors of lazily instantiated (per-this, per-target) aspects; aspects are singleton beans.
  - `org.springframework.aop.aspectj.MethodInvocationProceedingJoinPoint` (1, proposed): The ProceedingJoinPoint over a MethodInvocation; the port's MethodInvocation is a ProceedingJoinPoint.
  - `org.springframework.aop.framework.AdvisedSupportListener` (1, proposed): Listeners of proxy configuration changes; a generated proxy's advisors are fixed when it is created.
  - `org.springframework.aop.framework.AopProxyUtils` (1, proposed): Helpers over runtime proxies; AopUtils and AopTarget.
  - `org.springframework.aop.framework.ProxyCreatorSupport` (1, proposed): The base of proxy factories; ProxyFactory and AspectJProxyFactory.
  - `org.springframework.aop.framework.ProxyProcessorSupport` (1, proposed): The base of proxy-creating post-processors; AspectAutoProxyCreator.
  - `org.springframework.aop.framework.adapter` (9, proposed): Adapters of the before, after-returning and throws advice interfaces to interceptors; advice is a MethodInterceptor or an @Aspect method.
  - `org.springframework.aop.interceptor.AsyncExecution*` (2, proposed): The @Async interceptor's plumbing; @Async runs on the TaskExecutor bean, for @EventListener methods.
  - `org.springframework.aop.interceptor.Expose*` (2, proposed): Exposes the current invocation and bean name to advice; JoinPoint and MethodInvocation carry them.
  - `org.springframework.aop.support.AbstractExpressionPointcut` (1, proposed): The base of expression pointcuts; ExpressionPointcut.
  - `org.springframework.aop.support.DefaultBeanFactoryPointcutAdvisor` (1, proposed): Advisor base classes; DefaultPointcutAdvisor pairs any pointcut with an interceptor.
  - `org.springframework.aop.support.NameMatchMethodPointcutAdvisor` (1, proposed): An advisor over method names; DefaultPointcutAdvisor takes a NameMatchMethodPointcut.
  - `org.springframework.aop.support.StaticMethodMatcherPointcutAdvisor` (1, proposed): Advisor base classes; DefaultPointcutAdvisor pairs any pointcut with an interceptor.
- **jvm** (6)
  - `org.springframework.aop.RawTargetAccess` (1, proposed): A marker for CGLIB proxies that may return their raw target.
  - `org.springframework.aop.aspectj.AspectJWeaverMessageHandler` (1, proposed): The AspectJ weaver's messages.
  - `org.springframework.aop.aspectj.ShadowMatchUtils` (1, proposed): The AspectJ weaver's shadow matches.
  - `org.springframework.aop.framework.CglibAopProxy$SerializableNoOp` (1, proposed): CGLIB.
  - `org.springframework.aop.target.ThreadLocal*` (2, proposed): A target per thread; an isolate has one thread.
- **generator** (36)
  - `org.springframework.aop.aspectj.DeclareParentsAdvisor` (1, proposed): The generator writes @DeclareParents into the proxies.
  - `org.springframework.aop.aspectj.annotation.*AdvisorFactory*` (6, proposed): Reading @Aspect classes by reflection; the generator reads them at build time and writes their advice (AspectAdvice, AspectMetadata).
  - `org.springframework.aop.aspectj.annotation.BeanFactoryAspectJAdvisorsBuilder` (1, proposed): Reading @Aspect classes by reflection; the generator reads them at build time and writes their advice (AspectAdvice, AspectMetadata).
  - `org.springframework.aop.aspectj.annotation.*AspectInstanceFactory*` (1, proposed): Factories of aspect instances read by reflection; the generator writes AspectMetadata and the interceptor gets the aspect bean.
  - `org.springframework.aop.aspectj.annotation.NotAnAtAspectException` (1, proposed): A class that is not an aspect; the generator fails the build.
  - `org.springframework.aop.aspectj.autoproxy` (1, proposed): Auto-proxying for AspectJ advisors; AspectAutoProxyCreator applies the generated advice.
  - `org.springframework.aop.framework.AbstractAdvisingBeanPostProcessor` (1, proposed): Proxy creation at run time; proxy classes are generated at build time and AspectAutoProxyCreator applies the advisors.
  - `org.springframework.aop.framework.*AdvisorChainFactory` (2, proposed): Builds the interceptor chain per method at run time; the generated proxy holds the chain of each member.
  - `org.springframework.aop.framework.AopInfrastructureBean` (1, proposed): A marker of beans never proxied; the generator knows the infrastructure beans.
  - `org.springframework.aop.framework.AopProxy` (1, decided (framework/core/spring_core_dart/README.md)): JDK and CGLIB proxies created at run time; proxy classes are generated at build time.
  - `org.springframework.aop.framework.DefaultAopProxyFactory` (1, decided (framework/core/spring_core_dart/README.md)): JDK and CGLIB proxies created at run time; proxy classes are generated at build time.
  - `org.springframework.aop.framework.ProxyConfig` (1, proposed): The settings of runtime proxy creation (proxy target class, expose proxy, frozen); the generator decides the proxy kind and AopContext exposes the proxy.
  - `org.springframework.aop.framework.ReflectiveMethodInvocation` (1, proposed): A MethodInvocation that calls the target by reflection; the generated proxy calls it directly.
  - `org.springframework.aop.framework.autoproxy` (10, proposed): Auto-proxy creators; AspectAutoProxyCreator applies every Advisor bean and aspect to the generated proxies (a bean() pointcut selects beans by name).
  - `org.springframework.aop.framework.autoproxy.target` (3, proposed): Target source creators; a generated proxy calls its bean directly.
  - `org.springframework.aop.scope` (4, proposed): Scoped proxies; the generator writes them (ScopedProxyMode).
- **integration** (3)
  - `org.springframework.aop.target.*Pool*` (3, proposed): Pooled targets over Apache Commons Pool.

## spring-beans

### Gap `org.springframework.beans.factory.BeanFactoryInitializer`, planned in unplanned: Spring 6.2's callback that initializes beans before the singletons (bootstrap initialization). (1)

- `org.springframework.beans.factory`: `BeanFactoryInitializer`

### Found types with members missing (39)

- `org.springframework.beans.BeanUtils` (Dart `Introspection`), 19 of 19: `copyProperties`, `findDeclaredMethod`, `findDeclaredMethodWithMinimalParameters`, `findEditorByConvention`, `findMethod`, `findMethodWithMinimalParameters`, `findPrimaryConstructor`, `findPropertyForMethod`, `findPropertyType`, `getParameterNames`, `getPropertyDescriptor`, `getPropertyDescriptors`, `getResolvableConstructor`, `getWriteMethodParameter`, `hasUniqueWriteMethod`, `instantiateClass`, `isSimpleProperty`, `isSimpleValueType`, `resolveSignature`
- `org.springframework.beans.BeanWrapper`, 3 of 6: `getPropertyDescriptor`, `getPropertyDescriptors`, `getWrappedClass`
- `org.springframework.beans.BeanWrapperImpl` (Dart `BeanWrapper`), 8 of 9: `convertForProperty`, `createNotWritablePropertyException`, `getLocalPropertyHandler`, `getPropertyDescriptor`, `getPropertyDescriptors`, `newNestedPropertyAccessor`, `setBeanInstance`, `setIntrospectionClass`
- `org.springframework.beans.CachedIntrospectionResults` (Dart `Introspector`), 2 of 2: `acceptClassLoader`, `clearClassLoader`
- `org.springframework.beans.InvalidPropertyException`, 1 of 2: `getBeanClass`
- `org.springframework.beans.MethodInvocationException`, 2 of 2: `ERROR_CODE`, `getErrorCode`
- `org.springframework.beans.NotWritablePropertyException`, 1 of 1: `getPossibleMatches`
- `org.springframework.beans.PropertyAccessor`, 13 of 13: `NESTED_PROPERTY_SEPARATOR`, `NESTED_PROPERTY_SEPARATOR_CHAR`, `PROPERTY_KEY_PREFIX`, `PROPERTY_KEY_PREFIX_CHAR`, `PROPERTY_KEY_SUFFIX`, `PROPERTY_KEY_SUFFIX_CHAR`, `getPropertyType`, `getPropertyTypeDescriptor`, `getPropertyValue`, `isReadableProperty`, `isWritableProperty`, `setPropertyValue`, `setPropertyValues`
- `org.springframework.beans.PropertyBatchUpdateException`, 5 of 6: `contains`, `getExceptionCount`, `getPropertyAccessException`, `getPropertyAccessExceptions`, `printStackTrace`
- `org.springframework.beans.TypeConverter`, 1 of 1: `convertIfNecessary`
- `org.springframework.beans.TypeMismatchException`, 1 of 6: `initPropertyName`
- `org.springframework.beans.factory.BeanCreationException`, 5 of 6: `addRelatedCause`, `contains`, `getRelatedCauses`, `getResourceDescription`, `printStackTrace`
- `org.springframework.beans.factory.BeanDefinitionStoreException`, 2 of 2: `getBeanName`, `getResourceDescription`
- `org.springframework.beans.factory.BeanFactory`, 1 of 10: `FACTORY_BEAN_PREFIX_CHAR`
- `org.springframework.beans.factory.BeanFactoryUtils`, 8 of 12: `GENERATED_BEAN_NAME_SEPARATOR`, `beanNamesForAnnotationIncludingAncestors`, `beanNamesIncludingAncestors`, `beanOfType`, `beanOfTypeIncludingAncestors`, `countBeansIncludingAncestors`, `isGeneratedBeanName`, `originalBeanName`
- `org.springframework.beans.factory.BeanNotOfRequiredTypeException`, 1 of 4: `getGenericRequiredType`
- `org.springframework.beans.factory.BeanRegistry$SupplierContext` (Dart `DependencyResolver`), 2 of 2: `bean`, `beanProvider`
- `org.springframework.beans.factory.FactoryBean` (Dart `InvocationHandlerFactory`), 4 of 4: `OBJECT_TYPE_ATTRIBUTE`, `getObject`, `getObjectType`, `isSingleton`
- `org.springframework.beans.factory.InjectionPoint` (Dart `Dependency`), 10 of 10: `field`, `getAnnotatedElement`, `getAnnotation`, `getAnnotations`, `getDeclaredType`, `getField`, `getMember`, `getMethodParameter`, `methodParameter`, `obtainMethodParameter`
- `org.springframework.beans.factory.ListableBeanFactory`, 1 of 10: `findAllAnnotationsOnBean`
- `org.springframework.beans.factory.NoSuchBeanDefinitionException`, 3 of 4: `getBeanType`, `getNumberOfBeansFound`, `getResolvableType`
- `org.springframework.beans.factory.NoUniqueBeanDefinitionException`, 2 of 2: `getBeanNamesFound`, `getNumberOfBeansFound`
- `org.springframework.beans.factory.ObjectProvider`, 4 of 9: `UNFILTERED`, `iterator`, `orderedStream`, `stream`
- `org.springframework.beans.factory.UnsatisfiedDependencyException`, 1 of 1: `getInjectionPoint`
- `org.springframework.beans.factory.annotation.AutowiredAnnotationBeanPostProcessor` (Dart `DependencyResolver`), 16 of 16: `determineBeanType`, `determineCandidateConstructors`, `determineRequiredStatus`, `getOrder`, `logger`, `postProcessMergedBeanDefinition`, `postProcessProperties`, `processAheadOfTime`, `processInjection`, `resetBeanDefinition`, `setAutowiredAnnotationType`, `setAutowiredAnnotationTypes`, `setBeanFactory`, `setOrder`, `setRequiredParameterName`, `setRequiredParameterValue`
- `org.springframework.beans.factory.annotation.Configurable`, 4 of 4: `autowire`, `dependencyCheck`, `preConstruction`, `value`
- `org.springframework.beans.factory.config.AutowireCapableBeanFactory`, 13 of 16: `AUTOWIRE_BY_NAME`, `AUTOWIRE_BY_TYPE`, `AUTOWIRE_CONSTRUCTOR`, `AUTOWIRE_NO`, `ORIGINAL_INSTANCE_SUFFIX`, `applyBeanPropertyValues`, `autowire`, `autowireBeanProperties`, `configureBean`, `createBean`, `resolveBeanByName`, `resolveDependency`, `resolveNamedBean`
- `org.springframework.beans.factory.config.BeanDefinition`, 21 of 43: `ROLE_APPLICATION`, `ROLE_INFRASTRUCTURE`, `ROLE_SUPPORT`, `SCOPE_PROTOTYPE`, `SCOPE_SINGLETON`, `getBeanClassName`, `getConstructorArgumentValues`, `getOriginatingBeanDefinition`, `getParentName`, `getPropertyValues`, `getResolvableType`, `getResourceDescription`, `getRole`, `hasConstructorArgumentValues`, `hasPropertyValues`, `isAbstract`, `isLazyInit`, `setBeanClassName`, `setLazyInit`, `setParentName`, `setRole`
- `org.springframework.beans.factory.config.BeanExpressionContext`, 1 of 4: `getScope`
- `org.springframework.beans.factory.config.ConfigurableBeanFactory`, 21 of 43: `SCOPE_PROTOTYPE`, `SCOPE_SINGLETON`, `addPropertyEditorRegistrar`, `copyConfigurationFrom`, `copyRegisteredEditorsTo`, `destroyBean`, `getApplicationStartup`, `getBeanClassLoader`, `getBootstrapExecutor`, `getMergedBeanDefinition`, `getTempClassLoader`, `getTypeConverter`, `isCacheBeanMetadata`, `registerCustomEditor`, `resolveAliases`, `setApplicationStartup`, `setBeanClassLoader`, `setBootstrapExecutor`, `setCacheBeanMetadata`, `setTempClassLoader`, `setTypeConverter`
- `org.springframework.beans.factory.config.ConfigurableListableBeanFactory`, 6 of 11: `clearMetadataCache`, `getBeanNamesIterator`, `ignoreDependencyInterface`, `ignoreDependencyType`, `isAutowireCandidate`, `prepareSingletonBootstrap`
- `org.springframework.beans.factory.config.DependencyDescriptor` (Dart `DependencyKind`), 16 of 16: `fallbackMatchAllowed`, `forFallbackMatch`, `getDependencyName`, `getDependencyType`, `getResolvableType`, `getTypeDescriptor`, `increaseNestingLevel`, `initParameterNameDiscovery`, `isEager`, `isRequired`, `resolveCandidate`, `resolveNotUnique`, `resolveShortcut`, `setContainingClass`, `supportsLazyResolution`, `usesStandardBeanLookup`
- `org.springframework.beans.factory.config.Scope` (Dart `SimpleMapScope`), 1 of 5: `resolveContextualObject`
- `org.springframework.beans.factory.config.SingletonBeanRegistry`, 2 of 6: `addSingletonCallback`, `getSingletonCount`
- `org.springframework.beans.factory.config.SmartInstantiationAwareBeanPostProcessor`, 3 of 4: `determineBeanType`, `determineCandidateConstructors`, `getEarlyBeanReference`
- `org.springframework.beans.factory.support.AbstractBeanFactory` (Dart `DefaultListableBeanFactory`), 46 of 77: `addBeanPostProcessors`, `addPropertyEditorRegistrar`, `afterPrototypeCreation`, `beforePrototypeCreation`, `cacheMergedBeanDefinition`, `checkMergedBeanDefinition`, `cleanupAfterBeanCreationFailure`, `clearMergedBeanDefinition`, `clearMetadataCache`, `copyConfigurationFrom`, `copyRegisteredEditorsTo`, `createBean`, `doGetBean`, `evaluateBeanDefinitionString`, `getBeanClassLoader`, `getCustomEditors`, `getCustomTypeConverter`, `getMergedBeanDefinition`, `getMergedLocalBeanDefinition`, `getObjectForBeanInstance`, `getPropertyEditorRegistrars`, `getTempClassLoader`, `getTypeConverter`, `getTypeForFactoryBean`, `hasBeanCreationStarted`, `hasDestructionAwareBeanPostProcessors`, `hasInstantiationAwareBeanPostProcessors`, `initBeanWrapper`, `isActuallyInCreation`, `isBeanEligibleForMetadataCaching`, `isCacheBeanMetadata`, `isPrototypeCurrentlyInCreation`, `markBeanAsCreated`, `originalBeanName`, `predictBeanType`, `registerCustomEditor`, `registerCustomEditors`, `registerDisposableBeanIfNecessary`, `removeSingletonIfCreatedForTypeCheckOnly`, `requiresDestruction`, `resolveBeanClass`, `setBeanClassLoader`, `setCacheBeanMetadata`, `setTempClassLoader`, `setTypeConverter`, `transformedBeanName`
- `org.springframework.beans.factory.support.BeanDefinitionOverrideException`, 4 of 4: `getBeanDefinition`, `getBeanName`, `getExistingDefinition`, `getResourceDescription`
- `org.springframework.beans.factory.support.BeanDefinitionRegistry`, 1 of 8: `isBeanDefinitionOverridable`
- `org.springframework.beans.factory.support.DefaultListableBeanFactory` (Dart `DependencyResolver`), 45 of 62: `STRICT_LOCKING_PROPERTY_NAME`, `addSingleton`, `allowAliasOverriding`, `cacheMergedBeanDefinition`, `checkForAliasCircle`, `checkMergedBeanDefinition`, `clearMergedBeanDefinition`, `clearMetadataCache`, `copyConfigurationFrom`, `destroySingleton`, `determineAutowireCandidate`, `determineHighestPriorityCandidate`, `determinePrimaryCandidate`, `doResolveDependency`, `findAllAnnotationsOnBean`, `findAutowireCandidates`, `getAutowireCandidateResolver`, `getBeanNamesIterator`, `getBootstrapExecutor`, `getDependencyComparator`, `getOrder`, `getPriority`, `getSerializationId`, `isAllowBeanDefinitionOverriding`, `isAllowEagerClassLoading`, `isAutowireCandidate`, `isBeanDefinitionOverridable`, `isBeanEligibleForMetadataCaching`, `isCurrentThreadAllowedToHoldSingletonLock`, `isPrimary`, `matchesBeanName`, `obtainInstanceFromSupplier`, `prepareSingletonBootstrap`, `registerBeanDefinition`, `removeBeanDefinition`, `resetBeanDefinition`, `resolveDependency`, `resolveNamedBean`, `setAllowBeanDefinitionOverriding`, `setAllowEagerClassLoading`, `setAutowireCandidateResolver`, `setBootstrapExecutor`, `setDependencyComparator`, `setSerializationId`, `writeReplace`

### Left out

- **internal** (39)
  - `org.springframework.beans.AbstractNestablePropertyAccessor*` (3, proposed): The property accessor hierarchy of Spring's reflection-based beans; BeanWrapper is the port's one accessor, over @Introspected classes.
  - `org.springframework.beans.AbstractPropertyAccessor` (1, proposed): The property accessor hierarchy of Spring's reflection-based beans; BeanWrapper is the port's one accessor, over @Introspected classes.
  - `org.springframework.beans.BeanInstantiationException` (1, proposed): A failed instantiation by reflection; a generated supplier calls the constructor and BeanCreationException carries the failure.
  - `org.springframework.beans.BeanMetadata*` (3, proposed): Metadata attributes of bean definitions; a generated definition carries its metadata as fields.
  - `org.springframework.beans.ConfigurablePropertyAccessor` (1, proposed): The property accessor hierarchy of Spring's reflection-based beans; BeanWrapper is the port's one accessor, over @Introspected classes.
  - `org.springframework.beans.ConversionNotSupportedException` (1, proposed): A value without a converter; BeanWrapper throws TypeMismatchException.
  - `org.springframework.beans.FatalBeanException` (1, proposed): An intermediate exception class; BeansException and its subclasses.
  - `org.springframework.beans.InvalidPropertyPathException` (1, proposed): Spring 7.1's error of a malformed property path; BeanWrapper throws InvalidPropertyException.
  - `org.springframework.beans.PropertyAccessException` (1, proposed): An intermediate exception class; TypeMismatchException and MethodInvocationException extend BeansException.
  - `org.springframework.beans.PropertyAccessorFactory` (1, proposed): Creates property accessors; BeanWrapper is created directly.
  - `org.springframework.beans.PropertyMatches` (1, proposed): Suggestions of similar property names in errors; BeanWrapper's exceptions name the property.
  - `org.springframework.beans.PropertyPath*` (3, proposed): Spring 7.1's parsed property paths; BeanWrapper parses its paths itself.
  - `org.springframework.beans.TypeConverterSupport` (1, proposed): The base of type converters; the ConversionService converts values.
  - `org.springframework.beans.factory.BeanExpressionException` (1, proposed): A failed SpEL evaluation in a definition; the SpEL exceptions (EvaluationException) reach the caller.
  - `org.springframework.beans.factory.FactoryBeanNotInitializedException` (1, proposed): A factory bean asked for its object too early; the container creates a factory before its product.
  - `org.springframework.beans.factory.NamedBean` (1, proposed): A bean that knows its name; BeanNameAware gives it.
  - `org.springframework.beans.factory.config.NamedBeanHolder` (1, proposed): A bean with its name, from resolveNamedBean; getBeanNamesForType and getBean give both.
  - `org.springframework.beans.factory.config.PlaceholderConfigurerSupport` (1, proposed): The environment resolves placeholders in @Value and in definitions; there is no configurer bean.
  - `org.springframework.beans.factory.config.PropertyResourceConfigurer` (1, proposed): The environment resolves placeholders in @Value and in definitions; there is no configurer bean.
  - `org.springframework.beans.factory.support.AbstractAutowireCapableBeanFactory` (1, proposed): The bean factory hierarchy; DefaultListableBeanFactory is the one factory.
  - `org.springframework.beans.factory.support.*BeanDefinition` (4, proposed): The bean definition class hierarchy; the generated BeanDefinition is one class, with a supplier.
  - `org.springframework.beans.factory.support.*AutowireCandidate*` (4, proposed): Autowire candidate resolution at run time; the generator writes the candidates' qualifiers and types, and the factory matches them.
  - `org.springframework.beans.factory.support.BeanRegistryAdapter` (1, proposed): The context's adapter behind BeanRegistry.
  - `org.springframework.beans.factory.support.DefaultSingletonBeanRegistry` (1, proposed): The bean factory hierarchy; DefaultListableBeanFactory is the one factory.
  - `org.springframework.beans.factory.support.FactoryBeanRegistrySupport` (1, proposed): The bean factory hierarchy; DefaultListableBeanFactory is the one factory.
  - `org.springframework.beans.factory.support.InstanceSupplier` (1, proposed): The supplier of a definition; a generated BeanDefinition has a Dart function.
  - `org.springframework.beans.factory.support.SimpleBeanDefinitionRegistry` (1, proposed): A registry without a factory; DefaultListableBeanFactory is the registry.
- **jvm** (55)
  - `org.springframework.beans.*BeanInfoFactory` (3, proposed): java.beans BeanInfo.
  - `org.springframework.beans.PropertyEditorRegistr*` (3, proposed): java.beans property editors; the ConversionService converts values.
  - `org.springframework.beans.PropertyValuesEditor` (1, proposed): A java.beans property editor.
  - `org.springframework.beans.factory.BeanClassLoaderAware` (1, proposed): Class loaders.
  - `org.springframework.beans.*Kt` (2, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.beans.factory.BeanRegistrarDsl*` (3, proposed): The Kotlin DSL of bean registrars.
  - `org.springframework.beans.factory.CannotLoadBeanClassException` (1, proposed): Class loading.
  - `org.springframework.beans.factory.config.CustomEditorConfigurer` (1, proposed): java.beans property editors.
  - `org.springframework.beans.factory.config.DeprecatedBeanWarner` (1, proposed): Warns about beans of deprecated classes found by reflection; Dart's analyzer warns at build time.
  - `org.springframework.beans.factory.groovy` (1, proposed): Groovy bean definitions.
  - `org.springframework.beans.factory.serviceloader` (4, proposed): java.util.ServiceLoader.
  - `org.springframework.beans.propertyeditors` (28, proposed): java.beans property editors; the ConversionService converts values.
  - `org.springframework.beans.support` (6, proposed): Reflection-based method invocation and property editor registration.
- **differs** (67)
  - `org.springframework.beans.DirectFieldAccessor` (1, proposed): BeanWrapper reads and writes the @Introspected fields.
  - `org.springframework.beans.Mergeable` (1, proposed): Merging of XML parent and child collections.
  - `org.springframework.beans.MutablePropertyValues` (1, proposed): The values to bind are a Map (DataBinder.bind, BeanWrapper.setPropertyValues).
  - `org.springframework.beans.PropertyValue` (1, proposed): The values to bind are a Map (DataBinder.bind, BeanWrapper.setPropertyValues).
  - `org.springframework.beans.PropertyValues` (1, proposed): The values to bind are a Map (DataBinder.bind, BeanWrapper.setPropertyValues).
  - `org.springframework.beans.SimpleTypeConverter` (1, proposed): A converter outside a bean; the ConversionService converts values.
  - `org.springframework.beans.factory.BeanInitializationException` (1, proposed): An exception for init callbacks to throw; BeanCreationException wraps whatever they throw.
  - `org.springframework.beans.factory.BeanIsAbstractException` (1, proposed): Abstract (XML parent) bean definitions.
  - `org.springframework.beans.factory.BeanRegistry$Spec` (1, proposed): The options of registerBean are its named parameters (types, scope, lazy, primary, ...).
  - `org.springframework.beans.factory.annotation.BeanFactoryAnnotationUtils` (1, proposed): A qualified lookup is getBean<T>(qualifier:).
  - `org.springframework.beans.factory.config.AbstractFactoryBean` (1, proposed): A base class of factory beans; a FactoryBean is implemented directly and the container caches its singleton product.
  - `org.springframework.beans.factory.config.BeanDefinitionCustomizer` (1, proposed): Customizes a registered definition; registerBean takes the options as named parameters.
  - `org.springframework.beans.factory.config.CustomScopeConfigurer` (1, proposed): A scope is registered with ConfigurableBeanFactory.registerScope (or as a CustomScope bean).
  - `org.springframework.beans.factory.config.EmbeddedValueResolver` (1, proposed): Resolves placeholders and SpEL in strings; the bean factory's resolveEmbeddedValue, and EmbeddedValueResolverAware gets a StringValueResolver function.
  - `org.springframework.beans.factory.config.*FactoryBean` (12, proposed): Factory beans of XML configuration (lists, maps, sets, properties, constants, property paths, method results, service locators); a @Bean method builds the value in Dart.
  - `org.springframework.beans.factory.config.MethodInvokingBean` (1, proposed): A bean of XML configuration that calls a method; a @Bean method or an init callback calls it in Dart.
  - `org.springframework.beans.factory.config.PropertyOverrideConfigurer` (1, proposed): Overrides bean properties from a properties file (beanName.property=value); beans read the environment through @Value and @ConfigurationProperties.
  - `org.springframework.beans.factory.config.Yaml*` (5, proposed): YAML read into Properties or maps; YamlPropertySourceLoader reads YAML into property sources (package:yaml).
  - `org.springframework.beans.factory.support.BeanDefinitionBuilder` (1, proposed): BeanRegistry.registerBean with named options, or a BeanDefinition built directly.
  - `org.springframework.beans.factory.support.Managed*` (5, proposed): Collections of XML definitions; a @Bean method builds collections in Dart.
  - `org.springframework.beans.factory.support.MethodReplacer` (1, proposed): Replaced methods of XML definitions.
  - `org.springframework.beans.factory.support.StaticListableBeanFactory` (1, proposed): A factory of ready-made instances; DefaultListableBeanFactory.registerSingleton.
  - `org.springframework.beans.factory.xml` (26, proposed): XML bean definitions; beans are declared with annotations and Dart code.
- **generator** (89)
  - `org.springframework.beans.factory.annotation.AnnotatedBeanDefinition` (1, proposed): Definitions with annotation metadata read from classes; the generator writes the annotations into the BeanDefinition.
  - `org.springframework.beans.factory.annotation.AnnotatedGenericBeanDefinition` (1, proposed): Definitions with annotation metadata read from classes; the generator writes the annotations into the BeanDefinition.
  - `org.springframework.beans.factory.annotation.AnnotationBeanWiringInfoResolver` (1, proposed): Wiring of @Configurable objects; the generator writes it.
  - `org.springframework.beans.factory.annotation.Autowire` (1, proposed): Autowiring by name or type of XML-era definitions; the generator resolves every injection point.
  - `org.springframework.beans.factory.annotation.CustomAutowireConfigurer` (1, proposed): Registers custom qualifier annotations; the generator recognises a Qualifier subclass as a qualifier.
  - `org.springframework.beans.factory.annotation.InitDestroyAnnotationBeanPostProcessor` (1, proposed): Finds init and destroy methods by reflection; the generator writes them into the definitions.
  - `org.springframework.beans.factory.annotation.InjectionMetadata*` (2, proposed): Injection points found by reflection; the generator resolves them at build time.
  - `org.springframework.beans.factory.annotation.ParameterResolutionDelegate` (1, proposed): Resolves constructor and method parameters by reflection; the generated supplier resolves them.
  - `org.springframework.beans.factory.annotation.QualifierAnnotationAutowireCandidateResolver` (1, proposed): Matches qualifier annotations at run time; the generator writes the qualifiers and the factory matches them by value.
  - `org.springframework.beans.factory.aot` (24, proposed): Ahead-of-time code generation for native images; the generator is the port's AOT.
  - `org.springframework.beans.factory.config.AutowiredPropertyMarker` (1, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.config.BeanDefinitionHolder` (1, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.config.BeanDefinitionVisitor` (1, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.config.BeanReference` (1, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.config.ConstructorArgumentValues*` (2, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.config.Runtime*Reference` (2, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.config.TypedStringValue` (1, proposed): The metadata model of bean definitions; a generated definition is code whose supplier resolves its arguments.
  - `org.springframework.beans.factory.parsing` (24, proposed): Reading bean definitions and reporting problems in them; the generator reads the configuration at build time and fails the build on a problem.
  - `org.springframework.beans.factory.support.*BeanDefinitionReader*` (4, proposed): Readers of bean definitions (XML, properties, Groovy); the generator reads the configuration at build time.
  - `org.springframework.beans.factory.support.BeanDefinitionDefaults` (1, proposed): Defaults of scanned definitions; the generator applies them at build time.
  - `org.springframework.beans.factory.support.BeanDefinitionValidationException` (1, proposed): An invalid definition; the generator fails the build on it.
  - `org.springframework.beans.factory.support.BeanDefinitionValueResolver` (1, proposed): Resolves the values of definitions; the generated supplier resolves its arguments.
  - `org.springframework.beans.factory.support.*BeanNameGenerator` (2, proposed): Bean names are chosen by the generator at build time.
  - `org.springframework.beans.factory.support.*InstantiationStrategy` (3, proposed): Instantiation by reflection or a CGLIB subclass; the generated supplier calls the constructor.
  - `org.springframework.beans.factory.support.LookupOverride` (1, proposed): Lookup and replaced methods of definitions; the generator writes the @Lookup subclass, and XML replaced methods do not exist.
  - `org.springframework.beans.factory.support.MethodOverride*` (2, proposed): Lookup and replaced methods of definitions; the generator writes the @Lookup subclass, and XML replaced methods do not exist.
  - `org.springframework.beans.factory.support.RegisteredBean*` (2, proposed): A registered bean for AOT processing; the generator is the port's AOT.
  - `org.springframework.beans.factory.support.ReplaceOverride` (1, proposed): Lookup and replaced methods of definitions; the generator writes the @Lookup subclass, and XML replaced methods do not exist.
  - `org.springframework.beans.factory.wiring` (4, proposed): Wiring of @Configurable objects created outside the container; the generator writes it.

## spring-context

### Gap `org.springframework.cache.Cache$ValueRetrievalException`, planned in roadmap/fix_plan.md: The failure of Cache.get(key, valueLoader); the cache README says Cache has no value loader, the fix plan lists it. (1)

- `org.springframework.cache`: `Cache.ValueRetrievalException`

### Gap `org.springframework.context.ApplicationStartupAware`, planned in unplanned: The Aware callback that hands a bean the ApplicationStartup. (1)

- `org.springframework.context`: `ApplicationStartupAware`

### Gap `org.springframework.context.annotation.Role`, planned in unplanned: The role of a bean definition (application, support, infrastructure), for tools and for leaving infrastructure beans out. (1)

- `org.springframework.context.annotation`: `Role`

### Gap `org.springframework.context.event.EventPublicationInterceptor*`, planned in unplanned: An interceptor that publishes an event after each call of the advised method. (2)

- `org.springframework.context.event`: `EventPublicationInterceptor`, `EventPublicationInterceptor.ApplicationEventFactory`

### Gap `org.springframework.context.i18n`, planned in unplanned: The locale of the current request (LocaleContextHolder), which message lookups and formatting follow. (5)

- `org.springframework.context.i18n`: `LocaleContext`, `LocaleContextHolder`, `SimpleLocaleContext`, `SimpleTimeZoneAwareLocaleContext`, `TimeZoneAwareLocaleContext`

### Gap `org.springframework.format`, planned in unplanned: The Formatter SPI and @DateTimeFormat, @NumberFormat and @DurationFormat for binding and printing values. (36)

- `org.springframework.format`: `AnnotationFormatterFactory`, `Formatter`, `FormatterRegistrar`, `FormatterRegistry`, `Parser`, `Printer`
- `org.springframework.format.annotation`: `DateTimeFormat`, `DateTimeFormat.ISO`, `DurationFormat`, `DurationFormat.Style`, `DurationFormat.Unit`, `NumberFormat`, `NumberFormat.Style`
- `org.springframework.format.datetime`: `DateFormatter`, `DateFormatterRegistrar`, `DateTimeFormatAnnotationFormatterFactory`
- `org.springframework.format.datetime.standard`: `DateTimeContext`, `DateTimeContextHolder`, `DateTimeFormatterFactory`, `DateTimeFormatterFactoryBean`, `DateTimeFormatterRegistrar`, `DurationFormatAnnotationFormatterFactory`, `DurationFormatter`, `DurationFormatterUtils`, `InstantFormatter`, `Jsr310DateTimeFormatAnnotationFormatterFactory`, `TemporalAccessorParser`, `TemporalAccessorPrinter`
- `org.springframework.format.number`: `AbstractNumberFormatter`, `CurrencyStyleFormatter`, `NumberFormatAnnotationFormatterFactory`, `NumberStyleFormatter`, `PercentStyleFormatter`
- `org.springframework.format.support`: `DefaultFormattingConversionService`, `FormattingConversionService`, `FormattingConversionServiceFactoryBean`

### Gap `org.springframework.scheduling.annotation.AsyncConfigurer`, planned in roadmap/spring_boot_starter_scheduling.md: The executor and error handler of @Async methods (the roadmap's @Async on the pool); today the TaskExecutor bean is the executor. (1)

- `org.springframework.scheduling.annotation`: `AsyncConfigurer`

### Gap `org.springframework.scheduling.annotation.SchedulingConfigurer`, planned in roadmap/fix_plan.md: Registering scheduled tasks in code (the scheduling README lists it as not done yet). (1)

- `org.springframework.scheduling.annotation`: `SchedulingConfigurer`

### Gap `org.springframework.scheduling.config`, planned in roadmap/fix_plan.md: SchedulingConfigurer and ScheduledTaskRegistrar, tasks registered in code (the scheduling README lists them as not done yet). (14)

- `org.springframework.scheduling.config`: `ContextLifecycleScheduledTaskRegistrar`, `CronTask`, `DelayedTask`, `FixedDelayTask`, `FixedRateTask`, `IntervalTask`, `OneTimeTask`, `ScheduledTaskHolder`, `ScheduledTaskRegistrar`, `Task`, `TaskExecutionOutcome`, `TaskExecutionOutcome.Status`, `TaskSchedulerRouter`, `TriggerTask`

### Gap `org.springframework.scheduling.support.*ScheduledTaskObservation*`, planned in unplanned: Observations of scheduled task runs (Micrometer's Observation API, which the port has). (5)

- `org.springframework.scheduling.support`: `DefaultScheduledTaskObservationConvention`, `ScheduledTaskObservationContext`, `ScheduledTaskObservationConvention`, `ScheduledTaskObservationDocumentation`, `ScheduledTaskObservationDocumentation.LowCardinalityKeyNames`

### Gap `org.springframework.ui`, planned in roadmap/spring_boot_starter_web.md: The Model of server-rendered views (the roadmap's MVC views, to investigate). (4)

- `org.springframework.ui`: `ConcurrentModel`, `ExtendedModelMap`, `Model`, `ModelMap`

### Gap `org.springframework.validation.*BindingErrorProcessor`, planned in unplanned: Customizing the errors of failed bindings (BindingErrorProcessor of DataBinder). (2)

- `org.springframework.validation`: `BindingErrorProcessor`, `DefaultBindingErrorProcessor`

### Gap `org.springframework.validation.SimpleErrors`, planned in unplanned: Spring 6.1's Errors over one object without binding, for validating in code. (1)

- `org.springframework.validation`: `SimpleErrors`

### Gap `org.springframework.validation.beanvalidation.BeanValidationPostProcessor`, planned in unplanned: Validating the constraints of every bean after its initialization. (1)

- `org.springframework.validation.beanvalidation`: `BeanValidationPostProcessor`

### Gap `org.springframework.validation.method`, planned in unplanned: Spring 6.1's method validation results, behind the built-in validation of controller method parameters (HandlerMethodValidationException). (5)

- `org.springframework.validation.method`: `MethodValidationException`, `MethodValidationResult`, `MethodValidator`, `ParameterErrors`, `ParameterValidationResult`

### Gap `org.springframework.validation.support`, planned in roadmap/spring_boot_starter_web.md: Models that carry binding results to views, part of server-rendered views (the roadmap's MVC views, to investigate). (2)

- `org.springframework.validation.support`: `BindingAwareConcurrentModel`, `BindingAwareModelMap`

### Found types with members missing (79)

- `org.springframework.cache.Cache` (Dart `DPoPProofJtiCache`), 10 of 10: `clear`, `evict`, `evictIfPresent`, `get`, `getName`, `getNativeCache`, `invalidate`, `put`, `putIfAbsent`, `retrieve`
- `org.springframework.cache.Cache$ValueWrapper` (Dart `ValueWrapper`), 1 of 1: `get`
- `org.springframework.cache.CacheManager`, 1 of 3: `resetCaches`
- `org.springframework.cache.annotation.AnnotationCacheOperationSource`, 5 of 5: `allowPublicMethodsOnly`, `determineCacheOperations`, `findCacheOperations`, `isCandidateClass`, `setPublicMethodsOnly`
- `org.springframework.cache.annotation.CacheConfig`, 1 of 5: `value`
- `org.springframework.cache.concurrent.ConcurrentMapCache` (Dart `InMemoryCache`), 6 of 14: `fromStoreValue`, `getNativeCache`, `isStoreByValue`, `lookup`, `retrieve`, `toStoreValue`
- `org.springframework.cache.concurrent.ConcurrentMapCacheManager` (Dart `InMemoryCacheManager`), 6 of 11: `createConcurrentMapCache`, `isStoreByValue`, `removeCache`, `resetCaches`, `setBeanClassLoader`, `setStoreByValue`
- `org.springframework.cache.interceptor.LoggingCacheErrorHandler`, 1 of 7: `logCacheError`
- `org.springframework.cache.interceptor.SimpleCacheResolver`, 1 of 1: `getCacheNames`
- `org.springframework.cache.interceptor.SimpleKeyGenerator` (Dart `SupabaseKeyGenerator`), 1 of 2: `generateKey`
- `org.springframework.cache.support.CompositeCacheManager`, 3 of 6: `afterPropertiesSet`, `resetCaches`, `setCacheManagers`
- `org.springframework.cache.support.NoOpCache`, 2 of 10: `getNativeCache`, `retrieve`
- `org.springframework.cache.support.NoOpCacheManager`, 1 of 3: `resetCaches`
- `org.springframework.cache.support.SimpleCacheManager`, 2 of 2: `loadCaches`, `setCaches`
- `org.springframework.context.ApplicationContext`, 1 of 6: `getApplicationName`
- `org.springframework.context.ApplicationContextInitializer` (Dart `ContextInitializer`), 1 of 1: `initialize`
- `org.springframework.context.ApplicationListener`, 2 of 3: `forPayload`, `supportsAsyncExecution`
- `org.springframework.context.ConfigurableApplicationContext`, 12 of 28: `APPLICATION_STARTUP_BEAN_NAME`, `BOOTSTRAP_EXECUTOR_BEAN_NAME`, `CONFIG_LOCATION_DELIMITERS`, `CONVERSION_SERVICE_BEAN_NAME`, `ENVIRONMENT_BEAN_NAME`, `LOAD_TIME_WEAVER_BEAN_NAME`, `SHUTDOWN_HOOK_THREAD_NAME`, `SYSTEM_ENVIRONMENT_BEAN_NAME`, `SYSTEM_PROPERTIES_BEAN_NAME`, `getApplicationStartup`, `setApplicationStartup`, `setClassLoader`
- `org.springframework.context.PayloadApplicationEvent`, 1 of 2: `getResolvableType`
- `org.springframework.context.SmartLifecycle`, 2 of 7: `pause`, `restart`
- `org.springframework.context.annotation.AnnotationConfigApplicationContext`, 3 of 6: `scan`, `setBeanNameGenerator`, `setScopeMetadataResolver`
- `org.springframework.context.annotation.Bean`, 2 of 7: `bootstrap`, `value`
- `org.springframework.context.annotation.CommonAnnotationBeanPostProcessor`, 16 of 16: `autowireResource`, `buildLazyResourceProxy`, `getResource`, `ignoreResourceType`, `postProcessAfterInstantiation`, `postProcessBeforeInstantiation`, `postProcessMergedBeanDefinition`, `postProcessProperties`, `processAheadOfTime`, `processInjection`, `resetBeanDefinition`, `setAlwaysUseJndiLookup`, `setBeanFactory`, `setFallbackToDefaultTypeMatch`, `setJndiFactory`, `setResourceFactory`
- `org.springframework.context.annotation.ComponentScan`, 7 of 11: `basePackageClasses`, `basePackages`, `nameGenerator`, `resourcePattern`, `scopeResolver`, `scopedProxy`, `value`
- `org.springframework.context.annotation.ComponentScan$Filter` (Dart `Filter`), 1 of 4: `value`
- `org.springframework.context.annotation.ConditionContext`, 1 of 5: `getClassLoader`
- `org.springframework.context.annotation.Configuration`, 1 of 2: `value`
- `org.springframework.context.annotation.DeferredImportSelector`, 1 of 1: `getImportGroup`
- `org.springframework.context.annotation.FilterType`, 2 of 5: `ASPECTJ`, `CUSTOM`
- `org.springframework.context.annotation.ImportSelector`, 1 of 2: `getExclusionFilter`
- `org.springframework.context.annotation.Scope` (Dart `SimpleMapScope`), 3 of 3: `proxyMode`, `scopeName`, `value`
- `org.springframework.context.annotation.ScopedProxyMode`, 1 of 4: `DEFAULT`
- `org.springframework.context.event.ApplicationEventMulticaster`, 3 of 8: `addApplicationListenerBean`, `removeApplicationListenerBean`, `removeApplicationListenerBeans`
- `org.springframework.context.event.EventListener`, 2 of 5: `defaultExecution`, `value`
- `org.springframework.context.event.GenericApplicationListener`, 2 of 2: `forEventType`, `supportsEventType`
- `org.springframework.context.event.SmartApplicationListener`, 1 of 4: `getListenerId`
- `org.springframework.context.expression.BeanExpressionContextAccessor`, 1 of 5: `getSpecificTargetClasses`
- `org.springframework.context.expression.BeanFactoryAccessor`, 1 of 5: `getSpecificTargetClasses`
- `org.springframework.context.expression.EnvironmentAccessor`, 1 of 5: `getSpecificTargetClasses`
- `org.springframework.context.expression.StandardBeanExpressionResolver`, 5 of 8: `DEFAULT_EXPRESSION_PREFIX`, `DEFAULT_EXPRESSION_SUFFIX`, `setExpressionParser`, `setExpressionPrefix`, `setExpressionSuffix`
- `org.springframework.context.support.AbstractMessageSource`, 3 of 13: `getDefaultMessage`, `getMessageFromParent`, `resolveCodeWithoutArguments`
- `org.springframework.context.support.DefaultLifecycleProcessor`, 7 of 18: `CHECKPOINT_PROPERTY_NAME`, `EXIT_PROPERTY_NAME`, `ON_REFRESH_VALUE`, `getLifecycleBeans`, `getPhase`, `setConcurrentStartupForPhase`, `setConcurrentStartupForPhases`
- `org.springframework.context.support.DefaultMessageSourceResolvable` (Dart `DefaultMessageRendering`), 5 of 6: `getArguments`, `getCode`, `getCodes`, `getDefaultMessage`, `resolvableToString`
- `org.springframework.context.support.ReloadableResourceBundleMessageSource`, 16 of 19: `calculateAllFilenames`, `calculateFilenamesForLocale`, `clearCacheIncludingAncestors`, `collectPropertiesToMerge`, `getMergedProperties`, `getProperties`, `loadProperties`, `mergeProperties`, `newProperties`, `refreshProperties`, `resolveCodeWithoutArguments`, `resolveResource`, `setConcurrentRefresh`, `setFileEncodings`, `setFileExtensions`, `setPropertiesPersister`
- `org.springframework.context.support.StaticMessageSource`, 1 of 4: `resolveCodeWithoutArguments`
- `org.springframework.resilience.annotation.ConcurrencyLimit`, 1 of 4: `value`
- `org.springframework.resilience.annotation.ConcurrencyLimitBeanPostProcessor` (Dart `ConcurrencyLimitInterceptor`), 1 of 1: `setEmbeddedValueResolver`
- `org.springframework.resilience.annotation.RetryAnnotationBeanPostProcessor` (Dart `RetryInterceptor`), 2 of 2: `setApplicationEventPublisher`, `setEmbeddedValueResolver`
- `org.springframework.resilience.annotation.Retryable`, 2 of 17: `timeUnit`, `value`
- `org.springframework.resilience.retry.MethodRetryPredicate`, 1 of 2: `forMethod`
- `org.springframework.scheduling.TaskScheduler`, 1 of 4: `getClock`
- `org.springframework.scheduling.TriggerContext`, 1 of 4: `getClock`
- `org.springframework.scheduling.annotation.Scheduled`, 1 of 11: `timeUnit`
- `org.springframework.scheduling.annotation.ScheduledAnnotationBeanPostProcessor`, 13 of 19: `DEFAULT_TASK_SCHEDULER_BEAN_NAME`, `afterSingletonsInstantiated`, `createRunnable`, `getOrder`, `logger`, `onApplicationEvent`, `postProcessBeforeDestruction`, `postProcessMergedBeanDefinition`, `processScheduled`, `requiresDestruction`, `setApplicationContext`, `setBeanName`, `setEmbeddedValueResolver`
- `org.springframework.scheduling.concurrent.SimpleAsyncTaskScheduler` (Dart `TimerTaskScheduler`), 15 of 19: `DEFAULT_PHASE`, `close`, `doExecute`, `execute`, `getClock`, `getPhase`, `isRunning`, `onApplicationEvent`, `setApplicationContext`, `setClock`, `setPhase`, `setTargetTaskExecutor`, `start`, `stop`, `submit`
- `org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor` (Dart `IsolateTaskExecutor`), 18 of 22: `cancelRemainingTask`, `createQueue`, `execute`, `getCorePoolSize`, `getKeepAliveSeconds`, `getMaxPoolSize`, `getQueueCapacity`, `getThreadPoolExecutor`, `initializeExecutor`, `initiateEarlyShutdown`, `setAllowCoreThreadTimeOut`, `setCorePoolSize`, `setKeepAliveSeconds`, `setMaxPoolSize`, `setPrestartAllCoreThreads`, `setQueueCapacity`, `setStrictEarlyShutdown`, `setTaskDecorator`
- `org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler` (Dart `TimerTaskScheduler`), 15 of 19: `createExecutor`, `execute`, `getActiveCount`, `getClock`, `getPoolSize`, `getScheduledExecutor`, `getScheduledThreadPoolExecutor`, `initializeExecutor`, `setClock`, `setContinueExistingPeriodicTasksAfterShutdownPolicy`, `setExecuteExistingDelayedTasksAfterShutdownPolicy`, `setPoolSize`, `setRemoveOnCancelPolicy`, `setTaskDecorator`, `submit`
- `org.springframework.scheduling.config.ScheduledTask`, 1 of 3: `getTask`
- `org.springframework.scheduling.support.CronExpression`, 1 of 3: `isValidExpression`
- `org.springframework.scheduling.support.CronTrigger`, 4 of 6: `forFixedExecution`, `forLenientExecution`, `resumeFixedExecution`, `resumeLenientExecution`
- `org.springframework.scheduling.support.PeriodicTrigger`, 2 of 6: `getInitialDelayDuration`, `getPeriodDuration`
- `org.springframework.stereotype.Component`, 1 of 1: `value`
- `org.springframework.stereotype.Controller`, 1 of 1: `value`
- `org.springframework.stereotype.Repository` (Dart `DataRepository`), 1 of 1: `value`
- `org.springframework.stereotype.Service`, 1 of 1: `value`
- `org.springframework.validation.AbstractBindingResult`, 7 of 27: `findEditor`, `formatFieldValue`, `getActualFieldValue`, `getPropertyEditorRegistry`, `getSuppressedFields`, `recordFieldValue`, `recordSuppressedField`
- `org.springframework.validation.BeanPropertyBindingResult`, 2 of 3: `createBeanWrapper`, `getPropertyAccessor`
- `org.springframework.validation.BindException` (Dart `ConfigurationPropertiesBindException`), 32 of 33: `addAllErrors`, `addError`, `findEditor`, `getAllErrors`, `getBindingResult`, `getErrorCount`, `getFieldError`, `getFieldErrorCount`, `getFieldErrors`, `getFieldType`, `getFieldValue`, `getGlobalError`, `getGlobalErrorCount`, `getGlobalErrors`, `getMessage`, `getModel`, `getNestedPath`, `getObjectName`, `getPropertyEditorRegistry`, `getRawFieldValue`, `getSuppressedFields`, `getTarget`, `hasFieldErrors`, `hasGlobalErrors`, `popNestedPath`, `pushNestedPath`, `recordFieldValue`, `recordSuppressedField`, `reject`, `rejectValue`, `resolveMessageCodes`, `setNestedPath`
- `org.springframework.validation.BindingResult`, 5 of 11: `findEditor`, `getPropertyEditorRegistry`, `getSuppressedFields`, `recordFieldValue`, `recordSuppressedField`
- `org.springframework.validation.DataBinder`, 36 of 62: `DEFAULT_AUTO_GROW_COLLECTION_LIMIT`, `addCustomFormatter`, `addValidators`, `applyPropertyValues`, `checkAllowedFields`, `checkRequiredFields`, `convertIfNecessary`, `createBeanPropertyBindingResult`, `createDirectFieldBindingResult`, `doBind`, `findCustomEditor`, `getBindingErrorProcessor`, `getInternalBindingResult`, `getMaxNestedPathDepth`, `getNameResolver`, `getPropertyAccessor`, `getPropertyEditorRegistry`, `getSimpleTypeConverter`, `getTypeConverter`, `getValidator`, `getValidatorsToApply`, `initBeanPropertyAccess`, `initDirectFieldAccess`, `isAllowed`, `isDeclarativeBinding`, `logger`, `registerCustomEditor`, `replaceValidators`, `setBindingErrorProcessor`, `setDeclarativeBinding`, `setExcludedValidators`, `setMaxNestedPathDepth`, `setNameResolver`, `setValidator`, `shouldConstructArgument`, `shouldNotBindPropertyValues`
- `org.springframework.validation.DefaultMessageCodesResolver`, 4 of 7: `CODE_SEPARATOR`, `buildFieldList`, `postProcessMessageCode`, `setMessageCodeFormatter`
- `org.springframework.validation.Errors`, 5 of 23: `NESTED_PATH_SEPARATOR`, `failOnError`, `getFieldErrorCount`, `getFieldType`, `getGlobalErrorCount`
- `org.springframework.validation.MapBindingResult`, 2 of 3: `getActualFieldValue`, `getTargetMap`
- `org.springframework.validation.ObjectError`, 3 of 4: `contains`, `unwrap`, `wrap`
- `org.springframework.validation.SmartValidator`, 2 of 3: `unwrap`, `validateValue`
- `org.springframework.validation.Validator`, 3 of 5: `forInstanceOf`, `forType`, `validateObject`
- `org.springframework.validation.beanvalidation.LocalValidatorFactoryBean` (Dart `BeanValidator`), 23 of 25: `afterPropertiesSet`, `close`, `destroy`, `getConstraintValidatorFactory`, `getMessageInterpolator`, `getParameterNameProvider`, `getTraversableResolver`, `getValidationPropertyMap`, `getValidator`, `postProcessConfiguration`, `setApplicationContext`, `setConfigurationInitializer`, `setConstraintValidatorFactory`, `setMappingLocations`, `setMessageInterpolator`, `setParameterNameDiscoverer`, `setProviderClass`, `setTraversableResolver`, `setValidationProperties`, `setValidationPropertyMap`, `setValidationProviderResolver`, `unwrap`, `usingContext`
- `org.springframework.validation.beanvalidation.MethodValidationPostProcessor`, 7 of 7: `afterPropertiesSet`, `createMethodValidationAdvice`, `setAdaptConstraintViolations`, `setValidatedAnnotationType`, `setValidator`, `setValidatorFactory`, `setValidatorProvider`
- `org.springframework.validation.beanvalidation.SpringValidatorAdapter` (Dart `BeanValidator`), 10 of 14: `determineErrorCode`, `determineField`, `forExecutables`, `getArgumentsForConstraint`, `getConstraintsForClass`, `getRejectedValue`, `getResolvableField`, `processConstraintViolations`, `requiresMessageFormat`, `unwrap`

### Left out

- **jvm** (156)
  - `org.springframework.cache.*Kt` (2, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.context.*Kt` (3, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.context.annotation.*LoadTimeWeaving*` (4, proposed): Load-time weaving of the JVM.
  - `org.springframework.context.annotation.*MBeanExport*` (2, proposed): JMX, a Java platform API.
  - `org.springframework.context.annotation.ReflectiveScan` (1, proposed): Registers classes for reflection in native images.
  - `org.springframework.context.i18n.LocaleContextThreadLocalAccessor` (1, proposed): Micrometer context propagation of thread-locals.
  - `org.springframework.context.support.BeanDefinitionDsl*` (4, proposed): The Kotlin bean definition DSL.
  - `org.springframework.context.support.GenericGroovyApplicationContext` (1, proposed): Groovy bean definitions.
  - `org.springframework.context.support.MessageSourceResourceBundle` (1, proposed): A java.util.ResourceBundle over a MessageSource.
  - `org.springframework.context.support.ResourceBundleMessageSource` (1, proposed): java.util.ResourceBundle; ReloadableResourceBundleMessageSource reads the .properties bundles.
  - `org.springframework.context.weaving` (4, proposed): Load-time weaving of the JVM.
  - `org.springframework.ejb` (1, proposed): EJB, a Java platform API.
  - `org.springframework.format.number.money` (3, proposed): JSR-354 money and currency (javax.money), a Java API.
  - `org.springframework.format.support.FormatterPropertyEditorAdapter` (1, proposed): A java.beans property editor.
  - `org.springframework.instrument` (12, proposed): Load-time weaving of the JVM.
  - `org.springframework.jmx` (64, proposed): JMX, a Java platform API.
  - `org.springframework.jndi` (13, proposed): JNDI, a Java platform API.
  - `org.springframework.scheduling.SchedulingAwareRunnable` (1, proposed): A task that tells the scheduler it runs long, for thread pools.
  - `org.springframework.scheduling.SchedulingTaskExecutor` (1, proposed): An executor that prefers short tasks, for thread pools.
  - `org.springframework.scheduling.concurrent.Concurrent*` (3, proposed): Adapters of java.util.concurrent and Jakarta Concurrency executors.
  - `org.springframework.scheduling.concurrent.*ThreadFactory` (2, proposed): Thread factories.
  - `org.springframework.scheduling.concurrent.DefaultManaged*` (2, proposed): Jakarta Concurrency (JNDI-managed executors).
  - `org.springframework.scheduling.concurrent.ExecutorConfigurationSupport` (1, proposed): The base of thread pool executors.
  - `org.springframework.scheduling.concurrent.*FactoryBean` (3, proposed): Factory beans of java.util.concurrent executors and fork-join pools.
  - `org.springframework.scheduling.concurrent.ScheduledExecutorTask` (1, proposed): A task of a java.util.concurrent scheduled executor.
  - `org.springframework.scripting` (21, proposed): Scripted beans (Groovy, BeanShell, JSR-223).
  - `org.springframework.ui.*Kt` (2, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.validation.beanvalidation.MessageSourceResourceBundleLocator` (1, proposed): A java.util.ResourceBundle over a MessageSource for Hibernate Validator.
- **internal** (65)
  - `org.springframework.cache.annotation.AbstractCachingConfiguration*` (2, proposed): The caching configuration behind @EnableCaching; the cache auto-configuration.
  - `org.springframework.cache.annotation.CachingConfigurationSelector` (1, proposed): The caching configuration behind @EnableCaching; the cache auto-configuration.
  - `org.springframework.cache.annotation.ProxyCachingConfiguration` (1, proposed): The caching configuration behind @EnableCaching; the cache auto-configuration.
  - `org.springframework.cache.concurrent.ConcurrentMapCacheFactoryBean` (1, proposed): A factory bean of one in-memory cache; InMemoryCacheManager creates the caches.
  - `org.springframework.cache.interceptor.AbstractCacheInvoker` (1, proposed): The cache aspect's plumbing; CacheInterceptor and the generated proxies apply the cache annotations.
  - `org.springframework.cache.interceptor.*CacheOperationSource` (4, proposed): Sources of cache operations (by method name, composite, fallback); AnnotationCacheOperationSource reads the generated annotations.
  - `org.springframework.cache.interceptor.BasicOperation` (1, proposed): The base interface of cache operations; CacheOperation.
  - `org.springframework.cache.interceptor.BeanFactoryCacheOperationSourceAdvisor` (1, proposed): The advisor of the cache interceptor; the starter pairs CacheAnnotationPointcut with CacheInterceptor.
  - `org.springframework.cache.interceptor.CacheAspectSupport*` (3, proposed): The cache aspect's plumbing; CacheInterceptor and the generated proxies apply the cache annotations.
  - `org.springframework.cache.interceptor.*Operation$Builder` (4, proposed): Builders of cache operations; the operations are created with named parameters.
  - `org.springframework.cache.interceptor.CacheOperationInvoker*` (2, proposed): The cache aspect's plumbing; CacheInterceptor and the generated proxies apply the cache annotations.
  - `org.springframework.cache.support.NullValue` (1, proposed): The marker of a cached null; the starter's caches store null themselves.
  - `org.springframework.cache.support.SimpleValueWrapper` (1, proposed): The implementation of ValueWrapper.
  - `org.springframework.context.event.AbstractApplicationEventMulticaster` (1, proposed): The base of multicasters; SimpleApplicationEventMulticaster.
  - `org.springframework.context.event.ApplicationListenerMethodAdapter` (1, proposed): The listener of an @EventListener method; EventListenerMethod.
  - `org.springframework.context.event.GenericApplicationListenerAdapter` (1, proposed): Adapts listeners to GenericApplicationListener; ApplicationListenerAdapter.
  - `org.springframework.context.event.MethodFailureEvent` (1, proposed): Spring 7's base of method failure events; MethodRetryEvent is the one event.
  - `org.springframework.context.event.SourceFilteringListener` (1, proposed): A listener for one event source; a listener checks the source itself.
  - `org.springframework.context.expression.AnnotatedElementKey` (1, proposed): SpEL evaluation helpers of the cache and event annotations; the cache interceptor evaluates its SpEL and event conditions are Dart functions.
  - `org.springframework.context.expression.CachedExpressionEvaluator*` (2, proposed): SpEL evaluation helpers of the cache and event annotations; the cache interceptor evaluates its SpEL and event conditions are Dart functions.
  - `org.springframework.context.expression.MethodBasedEvaluationContext` (1, proposed): SpEL evaluation helpers of the cache and event annotations; the cache interceptor evaluates its SpEL and event conditions are Dart functions.
  - `org.springframework.context.support.Abstract*ApplicationContext` (3, proposed): The application context hierarchy; AnnotationConfigApplicationContext is the one implementation.
  - `org.springframework.context.support.AbstractResourceBasedMessageSource` (1, proposed): The base of resource-based message sources; ReloadableResourceBundleMessageSource.
  - `org.springframework.context.support.GenericApplicationContext` (1, proposed): The application context hierarchy; AnnotationConfigApplicationContext is the one implementation.
  - `org.springframework.context.support.MessageSourceSupport` (1, proposed): The base of message sources; AbstractMessageSource.
  - `org.springframework.context.support.ReloadableResourceBundleMessageSource$PropertiesHolder` (1, proposed): The cached file of a message source.
  - `org.springframework.context.support.StaticApplicationContext` (1, proposed): A context of programmatically registered beans; AnnotationConfigApplicationContext with BeanRegistry.registerBean.
  - `org.springframework.resilience.annotation.ResilientMethodsConfiguration` (1, proposed): The configuration behind @EnableResilientMethods; the resilience auto-configuration.
  - `org.springframework.resilience.retry.*RetryInterceptor` (2, proposed): The @Retryable interceptor's plumbing; RetryInterceptor.
  - `org.springframework.resilience.retry.MethodRetrySpec` (1, proposed): The retry settings of a method; RetryInterceptor builds a RetryPolicy from @Retryable.
  - `org.springframework.scheduling.SchedulingException` (1, proposed): A scheduling failure; the scheduler's errors reach the error handler.
  - `org.springframework.scheduling.annotation.AnnotationAsyncExecutionInterceptor` (1, proposed): The @Async interceptor's plumbing; @Async runs on the TaskExecutor bean, for @EventListener methods.
  - `org.springframework.scheduling.annotation.SchedulingConfiguration` (1, proposed): The configuration behind @EnableScheduling; the scheduling auto-configuration.
  - `org.springframework.scheduling.config.TaskManagementConfigUtils` (1, proposed): Bean names of the scheduling infrastructure.
  - `org.springframework.scheduling.support.CronField$Type` (1, proposed): The fields of a cron expression; CronExpression parses them.
  - `org.springframework.scheduling.support.*Runnable` (3, proposed): The scheduler's task wrappers; TaskScheduler and ScheduledAnnotationBeanPostProcessor run Dart functions.
  - `org.springframework.scheduling.support.NoOpTaskScheduler` (1, proposed): A scheduler that schedules nothing; spring.task.scheduling.enabled=false switches scheduling off.
  - `org.springframework.scheduling.support.SimpleTriggerContext` (1, proposed): The implementation of TriggerContext.
  - `org.springframework.scheduling.support.TaskUtils` (1, proposed): Error handlers of scheduled tasks; the scheduler's ErrorHandler.
  - `org.springframework.validation.AbstractErrors` (1, proposed): Binding result and error plumbing; AbstractBindingResult, BeanPropertyBindingResult and MapBindingResult.
  - `org.springframework.validation.AbstractPropertyBindingResult` (1, proposed): Binding result and error plumbing; AbstractBindingResult, BeanPropertyBindingResult and MapBindingResult.
  - `org.springframework.validation.BindingResultUtils` (1, proposed): Finds a binding result in a model; part of server-rendered views.
  - `org.springframework.validation.DirectFieldBindingResult` (1, proposed): A binding result over fields; BeanPropertyBindingResult reads the @Introspected fields.
  - `org.springframework.validation.beanvalidation.CustomValidatorBean` (1, proposed): The adapters between Spring's Validator and a Jakarta Validation provider; BeanValidator is both and validates the constraints itself.
  - `org.springframework.validation.beanvalidation.LocaleContextMessageInterpolator` (1, proposed): Messages in the current request's locale; part of the per-request locale gap (LocaleContextHolder).
  - `org.springframework.validation.beanvalidation.MethodValidationAdapter*` (2, proposed): Spring 6.1's method validation over Jakarta Validation; MethodValidationInterceptor throws ConstraintViolationException.
  - `org.springframework.validation.beanvalidation.OptionalValidatorFactoryBean` (1, proposed): The adapters between Spring's Validator and a Jakarta Validation provider; BeanValidator is both and validates the constraints itself.
  - `org.springframework.validation.beanvalidation.SpringConstraintValidatorFactory` (1, proposed): Creates constraint validators as beans; the port's constraints validate themselves.
- **generator** (53)
  - `org.springframework.cache.annotation.AnnotationCacheOperationSource$CacheOperationProvider` (1, proposed): Reading the cache annotations by reflection; the generator reads them and AnnotationCacheOperationSource gets them.
  - `org.springframework.cache.annotation.*CacheAnnotationParser` (2, proposed): Reading the cache annotations by reflection; the generator reads them and AnnotationCacheOperationSource gets them.
  - `org.springframework.context.annotation.AdviceMode*` (2, proposed): Proxy or AspectJ weaving; proxies are always generated.
  - `org.springframework.context.annotation.AnnotatedBeanDefinitionReader` (1, proposed): Registers annotated classes at run time; the generator reads them at build time.
  - `org.springframework.context.annotation.*BeanNameGenerator` (4, proposed): Bean names are chosen by the generator at build time.
  - `org.springframework.context.annotation.AnnotationConfigRegistry` (1, proposed): Registers or scans classes at run time; a context is built from generated BeanModules.
  - `org.springframework.context.annotation.AnnotationConfigUtils` (1, proposed): Registers the annotation post-processors; the generator wires them.
  - `org.springframework.context.annotation.*ScopeMetadata*` (4, proposed): Scope metadata read from annotations; the generator writes the scope into the definition.
  - `org.springframework.context.annotation.AutoProxyRegistrar` (1, proposed): Registers the auto-proxy creator; the generator wires AspectAutoProxyCreator.
  - `org.springframework.context.annotation.ClassPath*` (2, decided (framework/core/spring_core_dart/README.md)): Classpath scanning; the generator scans the libraries at build time (@ComponentScan per directory).
  - `org.springframework.context.annotation.CommonAnnotationBeanPostProcessor$LookupElement` (1, proposed): Injection points of @Resource found by reflection; the generator resolves them.
  - `org.springframework.context.annotation.ConfigurationClass*` (3, decided (framework/core/spring_core_dart/README.md)): Configuration class processing and CGLIB enhancement at run time; the generator reads the classes and writes a subclass at build time.
  - `org.springframework.context.annotation.ContextAnnotationAutowireCandidateResolver` (1, proposed): Resolves @Lazy injection points with runtime proxies; the generator writes the lazy proxies.
  - `org.springframework.context.annotation.DeferredImportSelector$Group*` (2, proposed): Groups of deferred import selectors; the generator orders the selected modules.
  - `org.springframework.context.annotation.ImportAwareAotBeanPostProcessor` (1, proposed): Ahead-of-time support of ImportAware; the generator is the port's AOT.
  - `org.springframework.context.annotation.ImportRuntimeHints` (1, proposed): Runtime hints of native images; the generator is the port's AOT.
  - `org.springframework.context.annotation.ProxyType` (1, proposed): The generator picks the proxy kind (implements or subclass) from the class.
  - `org.springframework.context.annotation.Proxyable` (1, proposed): The generator picks the proxy kind (implements or subclass) from the class.
  - `org.springframework.context.annotation.ResourceElementResolver` (1, proposed): Resolves @Resource fields and methods by reflection; the generator resolves them.
  - `org.springframework.context.annotation.ScannedGenericBeanDefinition` (1, proposed): Definitions of scanned classes; the generator writes them.
  - `org.springframework.context.annotation.TypeFilterUtils` (1, proposed): Creates scanning filters; the generator applies them.
  - `org.springframework.context.aot` (7, proposed): Ahead-of-time processing of the context; the generator is the port's AOT.
  - `org.springframework.context.event.*EventListenerFactory` (2, proposed): Turns @EventListener methods into listeners by reflection; the generator registers them (EventListenerMethod).
  - `org.springframework.context.event.EventListenerMethodProcessor` (1, proposed): Finds @EventListener methods by reflection; the generator finds them at build time.
  - `org.springframework.context.index` (2, proposed): A javac index of components; the generator scans at build time.
  - `org.springframework.scheduling.annotation.*AsyncConfiguration` (2, proposed): The configuration behind @EnableAsync; the generator wires @Async.
  - `org.springframework.scheduling.annotation.AsyncAnnotation*` (2, proposed): The @Async advisor and post-processor; the generator wires @Async.
  - `org.springframework.scheduling.annotation.AsyncConfigurationSelector` (1, proposed): The configuration behind @EnableAsync; the generator wires @Async.
  - `org.springframework.stereotype.Indexed` (1, proposed): A javac index of components; the generator scans at build time.
  - `org.springframework.validation.DataBinder$NameResolver` (1, proposed): Names of constructor parameters for binding; the generator reads them.
  - `org.springframework.validation.annotation.ValidationAnnotationUtils` (1, proposed): Reads @Validated and @Valid hints by reflection; the generator reads them.
- **differs** (37)
  - `org.springframework.cache.annotation.EnableCaching` (1, decided (framework/starters/spring_boot_starter_cache/README.md)): Adding the cache starter turns caching on; spring.cache.type=none turns it off.
  - `org.springframework.cache.config` (2, proposed): The cache XML namespace and its constants.
  - `org.springframework.cache.interceptor.AbstractCacheResolver` (1, proposed): The base of cache resolvers; a custom resolver implements CacheResolver directly.
  - `org.springframework.cache.interceptor.CacheProxyFactoryBean` (1, proposed): A cache proxy declared as a factory bean; the generated proxies apply the cache annotations.
  - `org.springframework.cache.support.AbstractCacheManager` (1, proposed): The base of cache managers; a custom manager implements CacheManager directly.
  - `org.springframework.cache.support.AbstractValueAdaptingCache` (1, proposed): The base of caches that store null as a marker; a custom cache implements Cache directly and stores null itself.
  - `org.springframework.context.Phased` (1, proposed): An object with a phase; SmartLifecycle has the phase.
  - `org.springframework.context.annotation.*BeanDefinitionParser` (2, proposed): The context XML namespace.
  - `org.springframework.context.annotation.Bean$Bootstrap` (1, decided (framework/core/spring_core_dart/README.md)): Background initialization of a bean; refresh() is synchronous and refreshAsync() awaits init callbacks that return a Future.
  - `org.springframework.context.annotation.ComponentScans` (1, proposed): The container of a repeatable annotation; Dart annotations repeat without one.
  - `org.springframework.context.annotation.EnableAspectJAutoProxy` (1, proposed): Aspects need no switch; the generator writes proxies for the beans an aspect matches.
  - `org.springframework.context.annotation.ImportAware` (1, decided (framework/core/spring_core_dart/README.md)): An imported configuration does not see the importing class's metadata; selectImports() returns BeanModule instances, without metadata.
  - `org.springframework.context.annotation.ImportResource` (1, proposed): Imports XML bean definitions; beans are declared with annotations and Dart code.
  - `org.springframework.context.annotation.PropertySources` (1, proposed): The container of a repeatable annotation; Dart annotations repeat without one.
  - `org.springframework.context.config` (1, proposed): The context XML namespace.
  - `org.springframework.context.support.*Xml*` (4, proposed): XML bean definitions; beans are declared with annotations and Dart code.
  - `org.springframework.context.support.ApplicationObjectSupport` (1, proposed): A base class giving the application context; ApplicationContextAware.
  - `org.springframework.context.support.ConversionServiceFactoryBean` (1, proposed): A factory bean of a ConversionService; a conversionService bean is a DefaultConversionService with addConverter calls.
  - `org.springframework.context.support.EmbeddedValueResolutionSupport` (1, proposed): A base class giving the embedded value resolver; EmbeddedValueResolverAware.
  - `org.springframework.context.support.PropertySourcesPlaceholderConfigurer` (1, proposed): The environment resolves placeholders in @Value and in definitions; there is no configurer bean.
  - `org.springframework.resilience.annotation.EnableResilientMethods` (1, decided (framework/core/spring_core_dart/README.md)): spring.resilience.enabled=true, a build switch; without it the build writes no proxy for the annotations.
  - `org.springframework.scheduling.annotation.EnableAsync` (1, decided (framework/core/spring_core_dart/README.md)): A TaskExecutor bean switches @Async on (the scheduling starter declares one).
  - `org.springframework.scheduling.annotation.EnableScheduling` (1, decided (framework/starters/spring_boot_starter_scheduling/README.md)): The scheduling starter's dependency switches scheduling on; spring.task.scheduling.enabled=false switches it off.
  - `org.springframework.scheduling.annotation.Schedules` (1, proposed): The container of a repeatable annotation; Dart annotations repeat without one.
  - `org.springframework.scheduling.config.*BeanDefinitionParser` (4, proposed): The task XML namespace.
  - `org.springframework.scheduling.config.TaskExecutorFactoryBean` (1, proposed): An executor of the task XML namespace.
  - `org.springframework.scheduling.config.TaskNamespaceHandler` (1, proposed): The task XML namespace.
  - `org.springframework.validation.DefaultMessageCodesResolver$Format` (1, proposed): The order of the parts of error codes; DefaultMessageCodesResolver's postfixFormat flag.
  - `org.springframework.validation.MessageCodeFormatter` (1, proposed): Formats error codes; DefaultMessageCodesResolver's prefix and postfixFormat.

## spring-context-support

### Gap `org.springframework.cache.transaction`, planned in unplanned: Caches whose puts and evictions wait for the transaction's commit (TransactionAwareCacheDecorator). (3)

- `org.springframework.cache.transaction`: `AbstractTransactionSupportingCacheManager`, `TransactionAwareCacheDecorator`, `TransactionAwareCacheManagerProxy`

### Gap `org.springframework.mail`, planned in unplanned: Sending mail (MailSender, SimpleMailMessage and their exceptions); Spring Boot's side is spring-boot-mail. (8)

- `org.springframework.mail`: `MailAuthenticationException`, `MailException`, `MailMessage`, `MailParseException`, `MailPreparationException`, `MailSendException`, `MailSender`, `SimpleMailMessage`

### Left out

- **jvm** (31)
  - `org.springframework.cache.caffeine` (2, proposed): Caffeine, a Java cache library.
  - `org.springframework.cache.jcache` (18, proposed): JCache (JSR-107), a Java API.
  - `org.springframework.mail.javamail` (7, proposed): Jakarta Mail (JavaMail), a Java API; a Dart MailSender would speak SMTP itself.
  - `org.springframework.ui.freemarker` (4, proposed): FreeMarker, a Java template engine.
- **integration** (19)
  - `org.springframework.scheduling.quartz` (19, proposed): Quartz, a Java scheduler.

## spring-core

### Gap `org.springframework.core.io.WritableResource`, planned in unplanned: A resource that can be written (WritableResource.getOutputStream). (1)

- `org.springframework.core.io`: `WritableResource`

### Gap `org.springframework.core.retry.RetryState`, planned in unplanned: Spring 7.1's state of the retries of an operation (the count and the failures) for listeners and callers. (1)

- `org.springframework.core.retry`: `RetryState`

### Found types with members missing (62)

- `org.springframework.core.MethodParameter`, 35 of 36: `adaptAnnotation`, `adaptAnnotationArray`, `findParameterIndex`, `forExecutable`, `forFieldAwareConstructor`, `forParameter`, `getAnnotatedElement`, `getConstructor`, `getContainingClass`, `getDeclaringClass`, `getExecutable`, `getGenericParameterType`, `getMember`, `getMethod`, `getMethodAnnotation`, `getMethodAnnotations`, `getNestedGenericParameterType`, `getNestedParameterType`, `getNestingLevel`, `getParameterAnnotation`, `getParameterAnnotations`, `getParameterIndex`, `getParameterName`, `getParameterType`, `getTypeIndexForCurrentLevel`, `getTypeIndexForLevel`, `hasMethodAnnotation`, `hasParameterAnnotation`, `hasParameterAnnotations`, `initParameterNameDiscovery`, `isOptional`, `nested`, `nestedIfOptional`, `withContainingClass`, `withTypeIndex`
- `org.springframework.core.NestedExceptionUtils`, 1 of 2: `getMostSpecificCause`
- `org.springframework.core.NestedRuntimeException` (Dart `NestedException`), 3 of 3: `contains`, `getMostSpecificCause`, `getRootCause`
- `org.springframework.core.OrderComparator`, 7 of 8: `INSTANCE`, `compare`, `findOrder`, `getOrder`, `getPriority`, `sortIfNecessary`, `withSourceProvider`
- `org.springframework.core.ParameterizedTypeReference` (Dart `BeanOutputConverter`), 1 of 2: `forType`
- `org.springframework.core.ResolvableType` (Dart `TypeInfo`), 35 of 37: `NONE`, `as`, `asCollection`, `asMap`, `clearCache`, `equalsType`, `forArrayComponent`, `forClass`, `forClassWithGenerics`, `forConstructorParameter`, `forField`, `forInstance`, `forMethodParameter`, `forMethodReturnType`, `forParameter`, `forRawClass`, `forType`, `getComponentType`, `getGeneric`, `getGenerics`, `getInterfaces`, `getNested`, `getRawClass`, `getSource`, `getSuperType`, `hasGenerics`, `hasResolvableGenerics`, `hasUnresolvableGenerics`, `isArray`, `isAssignableFrom`, `isAssignableFromResolvedPart`, `resolve`, `resolveGeneric`, `resolveGenerics`, `toClass`
- `org.springframework.core.annotation.AnnotatedElementUtils` (Dart `Mapping`), 14 of 14: `findAllMergedAnnotations`, `findMergedAnnotation`, `findMergedAnnotationAttributes`, `findMergedRepeatableAnnotations`, `forAnnotations`, `getAllAnnotationAttributes`, `getAllMergedAnnotations`, `getMergedAnnotation`, `getMergedAnnotationAttributes`, `getMergedRepeatableAnnotations`, `getMetaAnnotationTypes`, `hasAnnotation`, `hasMetaAnnotationTypes`, `isAnnotated`
- `org.springframework.core.annotation.AnnotationAwareOrderComparator` (Dart `OrderComparator`), 4 of 5: `INSTANCE`, `findOrder`, `getPriority`, `sortIfNecessary`
- `org.springframework.core.annotation.MergedAnnotations$SearchStrategy` (Dart `SearchStrategy`), 4 of 4: `DIRECT`, `INHERITED_ANNOTATIONS`, `SUPERCLASS`, `TYPE_HIERARCHY`
- `org.springframework.core.annotation.Order` (Dart `SortOrder`), 1 of 1: `value`
- `org.springframework.core.convert.ConversionFailedException`, 1 of 3: `getSourceType`
- `org.springframework.core.convert.TypeDescriptor` (Dart `TypeInfo`), 23 of 24: `array`, `collection`, `elementTypeDescriptor`, `forObject`, `getAnnotation`, `getAnnotations`, `getElementTypeDescriptor`, `getMapKeyTypeDescriptor`, `getMapValueTypeDescriptor`, `getName`, `getObjectType`, `getResolvableType`, `getSource`, `hasAnnotation`, `isArray`, `isAssignableTo`, `isCollection`, `isMap`, `isPrimitive`, `map`, `narrow`, `nested`, `upcast`
- `org.springframework.core.convert.converter.Converter` (Dart `JwtGrantedAuthoritiesSource`), 1 of 2: `andThen`
- `org.springframework.core.convert.converter.ConverterRegistry`, 1 of 3: `addConverterFactory`
- `org.springframework.core.convert.support.GenericConversionService`, 5 of 9: `addConverterFactory`, `canBypassConvert`, `convertNullSource`, `getConverter`, `getDefaultConverter`
- `org.springframework.core.env.AbstractPropertyResolver`, 6 of 20: `DEFAULT_PLACEHOLDER_ESCAPE_CHARACTER_PROPERTY_NAME`, `convertValueIfNecessary`, `getDefaultEscapeCharacter`, `getPropertyAsRawString`, `logger`, `resolveNestedPlaceholders`
- `org.springframework.core.env.ConfigurableEnvironment`, 1 of 7: `getSystemProperties`
- `org.springframework.core.env.MissingRequiredPropertiesException`, 1 of 2: `getMessage`
- `org.springframework.core.env.MutablePropertySources`, 6 of 15: `assertLegalRelativeAddition`, `contains`, `removeIfPresent`, `size`, `spliterator`, `stream`
- `org.springframework.core.env.PropertySource`, 6 of 8: `containsProperty`, `getProperty`, `getSource`, `logger`, `named`, `source`
- `org.springframework.core.env.PropertySources` (Dart `MutablePropertySources`), 2 of 3: `contains`, `stream`
- `org.springframework.core.env.PropertySourcesPropertyResolver`, 2 of 4: `getPropertyAsRawString`, `logKeyFound`
- `org.springframework.core.env.SimpleCommandLinePropertySource`, 1 of 4: `containsOption`
- `org.springframework.core.env.StandardEnvironment`, 2 of 3: `SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME`, `SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME`
- `org.springframework.core.io.AbstractResource`, 8 of 13: `contentLength`, `getFile`, `getFileForLastModifiedCheck`, `getURL`, `isFile`, `isOpen`, `lastModified`, `readableChannel`
- `org.springframework.core.io.ByteArrayResource` (Dart `InMemoryMultipartFile`), 7 of 7: `contentLength`, `exists`, `getByteArray`, `getContentAsByteArray`, `getContentAsString`, `getDescription`, `getInputStream`
- `org.springframework.core.io.ClassPathResource` (Dart `ContextResource`), 5 of 10: `getClassLoader`, `getInputStream`, `getPath`, `getURL`, `resolveURL`
- `org.springframework.core.io.DefaultResourceLoader`, 5 of 8: `clearResourceCaches`, `getClassLoader`, `getResourceByPath`, `getResourceCache`, `setClassLoader`
- `org.springframework.core.io.DescriptiveResource`, 1 of 4: `getInputStream`
- `org.springframework.core.io.FileSystemResource` (Dart `MultipartBodyPart`), 18 of 20: `contentLength`, `createRelative`, `exists`, `getContentAsByteArray`, `getContentAsString`, `getDescription`, `getFilePath`, `getFilename`, `getInputStream`, `getOutputStream`, `getPath`, `getURI`, `getURL`, `isReadable`, `isWritable`, `lastModified`, `readableChannel`, `writableChannel`
- `org.springframework.core.io.InputStreamResource` (Dart `StreamingBodyHttpMessageConverter`), 4 of 4: `exists`, `getDescription`, `getInputStream`, `isOpen`
- `org.springframework.core.io.Resource` (Dart `Media`), 16 of 17: `consumeContent`, `contentLength`, `createRelative`, `exists`, `getContentAsByteArray`, `getContentAsString`, `getDescription`, `getFile`, `getFilePath`, `getFilename`, `getURL`, `isFile`, `isOpen`, `isReadable`, `lastModified`, `readableChannel`
- `org.springframework.core.io.ResourceLoader` (Dart `RemoteAddressResolver`), 4 of 4: `CLASSPATH_ALL_URL_PREFIX`, `CLASSPATH_URL_PREFIX`, `getClassLoader`, `getResource`
- `org.springframework.core.io.UrlResource`, 7 of 12: `createRelativeURL`, `customizeConnection`, `from`, `getFile`, `getInputStream`, `isFile`, `setUseCaches`
- `org.springframework.core.io.support.EncodedResource`, 6 of 8: `consumeContent`, `getCharset`, `getContentAsString`, `getInputStream`, `getReader`, `requiresReader`
- `org.springframework.core.io.support.PathMatchingResourcePatternResolver`, 16 of 21: `addAllClassLoaderJarRoots`, `addClassPathManifestEntries`, `clearCache`, `convertClassLoaderURL`, `determineRootDir`, `doFindAllClassPathResources`, `doFindPathMatchingFileResources`, `doFindPathMatchingJarResources`, `findAllClassPathResources`, `findAllModulePathResources`, `findPathMatchingResources`, `getClassLoader`, `getJarFile`, `isJarResource`, `resolveRootDirResource`, `setUseCaches`
- `org.springframework.core.io.support.PropertiesLoaderUtils`, 2 of 3: `fillProperties`, `loadAllProperties`
- `org.springframework.core.io.support.ResourcePropertySource`, 2 of 2: `withName`, `withResourceName`
- `org.springframework.core.io.support.SpringFactoriesLoader` (Dart `AutoConfigurationModule`), 7 of 7: `FACTORIES_RESOURCE_LOCATION`, `forDefaultResourceLocation`, `forResourceLocation`, `instantiateFactory`, `load`, `loadFactories`, `loadFactoriesResource`
- `org.springframework.core.log.LogFormatUtils`, 1 of 2: `traceDebug`
- `org.springframework.core.metrics.ApplicationStartup`, 1 of 2: `DEFAULT`
- `org.springframework.core.metrics.StartupStep`, 1 of 7: `close`
- `org.springframework.core.metrics.StartupStep$Tag` (Dart `Tag`), 2 of 2: `getKey`, `getValue`
- `org.springframework.core.retry.RetryException`, 2 of 4: `getExceptions`, `getLastException`
- `org.springframework.core.retry.RetryListener`, 2 of 7: `onRetryPolicyInterruption`, `onRetryableExecution`
- `org.springframework.core.retry.RetryPolicy` (Dart `ExponentialBackOff`), 6 of 6: `builder`, `getBackOff`, `getTimeout`, `shouldRetry`, `withDefaults`, `withMaxRetries`
- `org.springframework.core.retry.RetryPolicy$Builder` (Dart `RetryPolicyBuilder`), 6 of 17: `DEFAULT_DELAY`, `DEFAULT_JITTER`, `DEFAULT_MAX_DELAY`, `DEFAULT_MAX_RETRIES`, `DEFAULT_MULTIPLIER`, `DEFAULT_TIMEOUT`
- `org.springframework.core.retry.Retryable` (Dart `RetryListener`), 2 of 2: `execute`, `getName`
- `org.springframework.core.retry.support.CompositeRetryListener`, 3 of 8: `addListener`, `onRetryPolicyInterruption`, `onRetryableExecution`
- `org.springframework.core.task.AsyncTaskExecutor` (Dart `IsolateTaskExecutor`), 1 of 2: `submitCompletable`
- `org.springframework.core.task.SimpleAsyncTaskExecutor`, 18 of 19: `NO_CONCURRENCY`, `UNBOUNDED_CONCURRENCY`, `close`, `decorateTaskIfNecessary`, `doExecute`, `getConcurrencyLimit`, `getThreadFactory`, `isActive`, `isThrottleActive`, `newThread`, `setCancelRemainingTasksOnClose`, `setConcurrencyLimit`, `setRejectTasksWhenLimitReached`, `setTaskDecorator`, `setTaskTerminationTimeout`, `setThreadFactory`, `setVirtualThreads`, `submit`
- `org.springframework.core.task.SyncTaskExecutor`, 3 of 4: `onAccessRejected`, `onLimitReached`, `setRejectTasksWhenLimitReached`
- `org.springframework.util.AntPathMatcher`, 5 of 16: `doMatch`, `getStringMatcher`, `setCachePatterns`, `tokenizePath`, `tokenizePattern`
- `org.springframework.util.InvalidMimeTypeException` (Dart `InvalidMediaTypeException`), 1 of 1: `getMimeType`
- `org.springframework.util.MimeType` (Dart `Media`), 20 of 20: `WILDCARD_TYPE`, `appendTo`, `checkParameters`, `compareTo`, `equalsTypeAndSubtype`, `getCharset`, `getParameter`, `getParameters`, `getSubtype`, `getSubtypeSuffix`, `getType`, `includes`, `isCompatibleWith`, `isConcrete`, `isLessSpecific`, `isMoreSpecific`, `isPresentIn`, `isWildcardSubtype`, `isWildcardType`, `unquote`
- `org.springframework.util.MultiValueMap` (Dart `MultipartHttpMessageConverter`), 10 of 10: `add`, `addAll`, `addIfAbsent`, `asSingleValueMap`, `fromMultiValue`, `fromSingleValue`, `getFirst`, `set`, `setAll`, `toSingleValueMap`
- `org.springframework.util.StringUtils` (Dart `Resources`), 47 of 47: `addStringToArray`, `applyRelativePath`, `arrayToCommaDelimitedString`, `arrayToDelimitedString`, `capitalize`, `cleanPath`, `collectionToCommaDelimitedString`, `collectionToDelimitedString`, `commaDelimitedListToSet`, `commaDelimitedListToStringArray`, `concatenateStringArrays`, `containsWhitespace`, `countOccurrencesOf`, `delete`, `deleteAny`, `delimitedListToStringArray`, `endsWithIgnoreCase`, `getFilename`, `getFilenameExtension`, `hasLength`, `hasText`, `matchesCharacter`, `parseLocale`, `parseLocaleString`, `parseTimeZoneString`, `pathEquals`, `quote`, `quoteIfString`, `removeDuplicateStrings`, `replace`, `sortStringArray`, `split`, `splitArrayElementsIntoProperties`, `startsWithIgnoreCase`, `stripFilenameExtension`, `substringMatch`, `toStringArray`, `tokenizeToStringArray`, `trimAllWhitespace`, `trimArrayElements`, `trimLeadingCharacter`, `trimTrailingCharacter`, `truncate`, `uncapitalize`, `uncapitalizeAsProperty`, `unqualify`, `uriDecode`
- `org.springframework.util.StringValueResolver`, 1 of 1: `resolveStringValue`
- `org.springframework.util.backoff.BackOffExecution`, 1 of 2: `STOP`
- `org.springframework.util.backoff.ExponentialBackOff`, 8 of 19: `DEFAULT_INITIAL_INTERVAL`, `DEFAULT_JITTER`, `DEFAULT_MAX_ATTEMPTS`, `DEFAULT_MAX_ELAPSED_TIME`, `DEFAULT_MAX_INTERVAL`, `DEFAULT_MULTIPLIER`, `getMaxElapsedTime`, `setMaxElapsedTime`
- `org.springframework.util.backoff.FixedBackOff`, 2 of 7: `DEFAULT_INTERVAL`, `UNLIMITED_ATTEMPTS`
- `org.springframework.util.unit.DataUnit`, 1 of 6: `fromSuffix`

### Left out

- **generator** (131)
  - `org.springframework.aot` (90, proposed): Ahead-of-time processing for GraalVM native images; the generator is the port's AOT.
  - `org.springframework.core.MethodIntrospector*` (2, proposed): Finding annotated methods by reflection; the generator finds them at build time.
  - `org.springframework.core.annotation.AliasFor` (1, proposed): Aliased attributes of composed annotations; a Dart meta-annotation is a subclass of the annotation class, whose constructor passes the values on, and the generator reads it.
  - `org.springframework.core.annotation.AnnotatedElementAdapter` (1, proposed): Annotations read by reflection; the generator reads them at build time.
  - `org.springframework.core.annotation.AnnotatedMethod*` (2, proposed): Methods and parameters with their annotations, read by reflection; the generator writes them into BeanMethod.
  - `org.springframework.core.annotation.AnnotationAttributes` (1, proposed): Annotation attributes read by reflection; the generator writes the annotation instances themselves.
  - `org.springframework.core.annotation.AnnotationConfigurationException` (1, proposed): Invalid annotation declarations; the generator fails the build on them.
  - `org.springframework.core.annotation.AnnotationFilter` (1, proposed): Filters of annotations read by reflection; the generator reads them at build time.
  - `org.springframework.core.annotation.AnnotationUtils` (1, proposed): Finding annotations by reflection; the generator writes them into the bean definitions (BeanDefinition.annotations).
  - `org.springframework.core.annotation.MergedAnnotation` (1, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.MergedAnnotation$*` (1, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.MergedAnnotationCollectors` (1, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.MergedAnnotationPredicates` (1, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.MergedAnnotationSelector*` (2, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.MergedAnnotations` (1, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.MergedAnnotations$Search` (1, proposed): Merged annotations read by reflection; the generator merges them at build time and writes them into the bean definitions.
  - `org.springframework.core.annotation.OrderUtils` (1, proposed): The @Order of a class by reflection; the generator writes it into the bean definition.
  - `org.springframework.core.io.support.PropertySourceDescriptor` (1, proposed): The description of a @PropertySource; the generator writes a PropertySourceDeclaration.
  - `org.springframework.core.io.support.SpringFactoriesLoader$*` (2, proposed): Loading META-INF/spring.factories; the generator finds the starters' modules at build time.
  - `org.springframework.core.type` (7, proposed): Class, method and annotation metadata read from classes; the generator reads the source at build time and a condition gets the bean definition (ConditionContext.definition).
  - `org.springframework.core.type.classreading` (5, proposed): Reading class files with ASM; the generator reads the source.
  - `org.springframework.core.type.filter` (7, proposed): Scanning filters; the generator applies the Filter and FilterType of @ComponentScan at build time.
- **fact** (213)
  - `org.springframework.asm` (20, decided (a fact)): ASM, repackaged; bytecode reading.
  - `org.springframework.cglib` (130, decided (a fact)): CGLIB, repackaged; runtime subclasses (the generator writes proxies).
  - `org.springframework.javapoet` (22, decided (a fact)): JavaPoet, repackaged; Java source generation.
  - `org.springframework.objenesis` (41, decided (a fact)): Objenesis, repackaged; instances without constructors.
- **internal** (29)
  - `org.springframework.core.AliasRegistry` (1, proposed): The registries' alias methods (BeanRegistry.registerAlias and the bean factory's aliases).
  - `org.springframework.core.AttributeAccessor*` (2, proposed): Attributes of bean definitions; a generated definition carries its metadata as fields.
  - `org.springframework.core.ExceptionDepthComparator` (1, proposed): The distance between exception classes; Introspector.typeDepth measures it from generated metadata.
  - `org.springframework.core.InfrastructureProxy` (1, proposed): A marker of infrastructure proxies; the container knows its generated proxies.
  - `org.springframework.core.OrderComparator$OrderSourceProvider` (1, proposed): An order source of the comparator; OrderComparator.sort takes a fallback function.
  - `org.springframework.core.SimpleAliasRegistry` (1, proposed): The bean factory keeps the aliases.
  - `org.springframework.core.convert.support.ConversionServiceFactory` (1, proposed): Registers converter objects; converters are functions given to addConverter.
  - `org.springframework.core.env.AbstractEnvironment` (1, proposed): The base of environments; StandardEnvironment is the one implementation of ConfigurableEnvironment.
  - `org.springframework.core.env.CommandLinePropertySource` (1, proposed): The base of command line sources; SimpleCommandLinePropertySource is the one.
  - `org.springframework.core.env.EnvironmentCapable` (1, proposed): An object that has an environment; the context's environment getter.
  - `org.springframework.core.env.PropertySource$StubPropertySource` (1, proposed): A placeholder source replaced during startup.
  - `org.springframework.core.io.AbstractFileResolvingResource` (1, proposed): The base of resources that resolve to files; FileSystemResource and UrlResource.
  - `org.springframework.core.io.support.LocalizedResourceHelper` (1, proposed): Finds resources per locale; ReloadableResourceBundleMessageSource looks up its locale candidates (Locales).
  - `org.springframework.core.io.support.PropertiesLoaderSupport` (1, proposed): The base of beans that load properties files; PropertiesLoaderUtils.
  - `org.springframework.core.io.support.ResourcePatternUtils` (1, proposed): Helpers for ResourcePatternResolver; DefaultResourceLoader and PathMatchingResourcePatternResolver do it.
  - `org.springframework.core.io.support.ResourceRegion` (1, proposed): A part of a resource for range responses; the web starter serves one range with Resource.openRead(start, end).
  - `org.springframework.core.metrics.StartupStep$Tags` (1, proposed): The tags of a startup step; StartupStep.tag records them.
  - `org.springframework.util.AntPathMatcher$*` (2, proposed): The matcher's internals.
  - `org.springframework.util.ConcurrencyThrottleSupport` (1, proposed): The base of concurrency throttles; ConcurrencyLimit does it.
  - `org.springframework.util.*PropertiesPersister` (2, proposed): Reading and writing java.util.Properties; PropertiesParser reads .properties files.
  - `org.springframework.util.ExceptionTypeFilter` (1, proposed): Exception class filters; the retry policies match includes and excludes along the cause chain.
  - `org.springframework.util.InstanceFilter` (1, proposed): The base of ExceptionTypeFilter.
  - `org.springframework.util.PropertyPlaceholderHelper$PlaceholderResolver` (1, proposed): The resolver function of PropertyPlaceholderHelper.
  - `org.springframework.util.RouteMatcher` (1, proposed): Destination matching of the messaging handlers (STOMP, RSocket).
  - `org.springframework.util.RouteMatcher$Route` (1, proposed): Destination matching of the messaging handlers (STOMP, RSocket).
  - `org.springframework.util.SimpleRouteMatcher` (1, proposed): Destination matching of the messaging handlers (STOMP, RSocket).
- **jvm** (108)
  - `org.springframework.core.BridgeMethodResolver` (1, proposed): Reflection over bridge methods.
  - `org.springframework.core.CollectionFactory` (1, proposed): Creating Java collections by type; Dart collection literals.
  - `org.springframework.core.ConfigurableObjectInputStream` (1, proposed): Java serialization.
  - `org.springframework.core.Constants$ConstantException` (1, proposed): Reflection over static fields.
  - `org.springframework.core.Conventions` (1, proposed): Variable names derived from classes by reflection, for model attributes.
  - `org.springframework.core.CoroutinesUtils` (1, proposed): Kotlin coroutines.
  - `org.springframework.core.*ClassLoader` (3, proposed): Class loaders.
  - `org.springframework.core.DecoratingProxy` (1, proposed): The decorated class behind a JDK proxy.
  - `org.springframework.core.*ParameterNameDiscoverer` (4, proposed): Parameter names by reflection or bytecode; the generator reads them from the source.
  - `org.springframework.core.GenericTypeResolver` (1, proposed): Reflection over generic types; the generator records type arguments at build time.
  - `org.springframework.core.Kotlin*` (2, proposed): Kotlin reflection and detection.
  - `org.springframework.core.MethodClassKey` (1, proposed): A cache key of reflected methods.
  - `org.springframework.core.Named*ThreadLocal` (2, proposed): Thread-locals; the port keeps such state in Zones.
  - `org.springframework.core.NativeDetector*` (2, proposed): GraalVM native image detection.
  - `org.springframework.core.NestedCheckedException` (1, proposed): The base of checked exceptions; Dart has none.
  - `org.springframework.core.Nullness` (1, proposed): Nullness read from JSpecify annotations by reflection; Dart has null safety.
  - `org.springframework.core.PropagationContextElement*` (2, proposed): Kotlin coroutine context propagation.
  - `org.springframework.core.ResolvableTypeProvider` (1, proposed): Generic type information of an object at run time (reflection).
  - `org.springframework.core.SpringProperties` (1, proposed): A spring.properties file on the classpath and JVM system properties.
  - `org.springframework.core.SpringVersion` (1, proposed): The version in the jar's manifest.
  - `org.springframework.core.annotation.SynthesizingMethodParameter` (1, proposed): Method parameters with synthesized annotations, read by reflection.
  - `org.springframework.core.convert.Property` (1, proposed): A property described by reflection (getter, setter, field).
  - `org.springframework.core.convert.support.ConvertingPropertyEditorAdapter` (1, proposed): A java.beans property editor.
  - `org.springframework.core.env.PropertiesPropertySource` (1, proposed): A source over java.util.Properties; a parsed .properties file is a MapPropertySource (ResourcePropertySource).
  - `org.springframework.core.*Kt` (1, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.core.io.ClassRelativeResourceLoader` (1, proposed): Resources relative to a Java class.
  - `org.springframework.core.io.DefaultResourceLoader$ClassPath*` (2, proposed): Classpath resources of a class loader; Resources finds the embedded resources.
  - `org.springframework.core.io.InputStreamSource` (1, proposed): A source of java.io.InputStream; a Resource is read as bytes or a Stream.
  - `org.springframework.core.io.ModuleResource` (1, proposed): Resources of a Java module.
  - `org.springframework.core.io.ResourceEditor` (1, proposed): A java.beans property editor.
  - `org.springframework.core.io.Vfs*` (2, proposed): JBoss VFS.
  - `org.springframework.core.io.support.ResourceArrayPropertyEditor` (1, proposed): A java.beans property editor.
  - `org.springframework.core.log.LogDelegateFactory` (1, proposed): Composite Commons Logging loggers; the logging starter's appenders.
  - `org.springframework.core.metrics.jfr` (1, proposed): Java Flight Recorder.
  - `org.springframework.core.serializer` (8, proposed): Java serialization.
  - `org.springframework.core.task.VirtualThreadTaskExecutor` (1, proposed): Java virtual threads.
  - `org.springframework.core.task.support` (4, proposed): Adapters to java.util.concurrent executors and task decorators; Dart zones carry context into a task.
  - `org.springframework.lang` (6, proposed): Static-analysis annotations for Java tools; Dart has null safety and package:meta.
  - `org.springframework.util.AlternativeJdkIdGenerator` (1, proposed): A faster, less random UUID generator of the JDK; RandomIdGenerator, the port's JdkIdGenerator, uses a secure generator only.
  - `org.springframework.util.ClassUtils` (1, proposed): Reflection and class loading.
  - `org.springframework.util.CommonsLogWriter` (1, proposed): A java.io.Writer over Commons Logging.
  - `org.springframework.util.ConcurrentLruCache` (1, proposed): A cache shared by concurrent threads; an isolate has one thread.
  - `org.springframework.util.ConcurrentReferenceHashMap` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.ConcurrentReferenceHashMap$Entry` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.ConcurrentReferenceHashMap$Reference` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.ConcurrentReferenceHashMap$ReferenceManager` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.ConcurrentReferenceHashMap$ReferenceType` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.ConcurrentReferenceHashMap$Restructure` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.ConcurrentReferenceHashMap$Segment` (1, proposed): A map of soft and weak references shared by concurrent threads.
  - `org.springframework.util.CustomizableThreadCreator` (1, proposed): Threads.
  - `org.springframework.util.*ByteArrayOutputStream` (2, proposed): java.io streams; Dart's BytesBuilder.
  - `org.springframework.util.FileCopyUtils` (1, proposed): java.io and java.nio file helpers; dart:io.
  - `org.springframework.util.FileSystemUtils` (1, proposed): java.io and java.nio file helpers; dart:io.
  - `org.springframework.util.MethodInvoker` (1, proposed): Reflection.
  - `org.springframework.util.MultiValueMapCollector` (1, proposed): A Java stream collector; Dart's collection literals build a Map<String, List<String>>.
  - `org.springframework.util.ReflectionUtils*` (5, proposed): Reflection.
  - `org.springframework.util.ResourceUtils` (1, proposed): Classpath and file URLs of the JVM; Resources and DefaultResourceLoader resolve locations.
  - `org.springframework.util.SerializationUtils` (1, proposed): Java serialization.
  - `org.springframework.util.StreamUtils` (1, proposed): java.io stream helpers; Dart streams.
  - `org.springframework.util.SystemPropertyUtils` (1, proposed): JVM system properties.
  - `org.springframework.util.TypeUtils` (1, proposed): Reflection over Java types.
  - `org.springframework.util.concurrent` (2, proposed): CompletableFuture helpers; Dart has Future.
  - `org.springframework.util.function` (7, proposed): Functional interfaces that rethrow checked exceptions, and supplier helpers; Dart has function types, late fields and only unchecked exceptions.
  - `org.springframework.util.xml` (7, proposed): Helpers for Java's XML APIs (DOM, SAX, StAX, XSLT).
- **differs** (90)
  - `org.springframework.core.Reactive*` (4, proposed): Adapters between reactive libraries (Reactor, RxJava); Dart has Future and Stream.
  - `org.springframework.core.annotation.RepeatableContainers` (1, proposed): Containers of repeatable annotations; Dart annotations repeat without one.
  - `org.springframework.core.codec` (25, proposed): The reactive encoders and decoders over DataBuffer (WebFlux, RSocket); the port reads and writes bodies with HttpMessageConverter, streams included.
  - `org.springframework.core.convert.converter.ConditionalConverter` (1, proposed): Converters are functions registered per exact target type (addConverter<S, T>); Dart cannot search a type hierarchy at run time.
  - `org.springframework.core.convert.converter.*GenericConverter*` (3, proposed): Converters are functions registered per exact target type (addConverter<S, T>); Dart cannot search a type hierarchy at run time.
  - `org.springframework.core.convert.converter.ConverterFactory` (1, proposed): Converters are functions registered per exact target type (addConverter<S, T>); Dart cannot search a type hierarchy at run time.
  - `org.springframework.core.convert.converter.ConvertingComparator` (1, proposed): A Dart Comparator function converts before it compares.
  - `org.springframework.core.io.FileSystemResourceLoader` (1, proposed): A loader of file system paths; DefaultResourceLoader reads plain paths and the file prefix itself.
  - `org.springframework.core.io.FileUrlResource` (1, proposed): A resource of a file URL; FileSystemResource.
  - `org.springframework.core.io.buffer` (22, proposed): The reactive stack's byte buffers; Dart carries bytes as Uint8List and Stream<List<int>>.
  - `org.springframework.core.log.LogAccessor` (1, proposed): A wrapper of Commons Logging; SpringLog takes lazily built messages itself.
  - `org.springframework.core.log.LogMessage` (1, proposed): A lazily formatted message for Commons Logging; SpringLog takes a function that builds the message.
  - `org.springframework.core.retry.support.RetryTask` (1, proposed): A TaskCallback that retries; RetryTemplate.execute wraps any function.
  - `org.springframework.core.style` (7, proposed): toString helpers; Dart objects write their own toString, or the generator writes it (@ToString).
  - `org.springframework.core.task.TaskCallback` (1, proposed): A Callable for executors; a Dart function (FutureOr<R> Function()).
  - `org.springframework.core.task.TaskDecorator` (1, proposed): Decorates tasks to carry context to their thread; Dart zones carry it into a task of the same isolate.
  - `org.springframework.util.Assert` (1, proposed): Dart's assert, ArgumentError and StateError.
  - `org.springframework.util.CollectionUtils` (1, proposed): Collection helpers; Dart's collections and package:collection.
  - `org.springframework.util.CompositeIterator` (1, proposed): Iterators chained; Dart's Iterable.followedBy and expand.
  - `org.springframework.util.DigestUtils` (1, proposed): The core's Sha256; package:crypto for other digests.
  - `org.springframework.util.LinkedCaseInsensitiveMap` (1, proposed): A map with keys compared without case; HttpHeaders do it for header names, and package:collection's CanonicalizedMap in general.
  - `org.springframework.util.LinkedMultiValueMap` (1, proposed): A Map<String, List<String>> in Dart.
  - `org.springframework.util.MimeTypeUtils` (1, proposed): MediaType's constants and MediaType.parse.
  - `org.springframework.util.MultiValueMapAdapter` (1, proposed): A Map<String, List<String>> in Dart.
  - `org.springframework.util.NumberUtils` (1, proposed): Number parsing and conversion; Dart's num.parse and the ConversionService.
  - `org.springframework.util.ObjectUtils` (1, proposed): Object helpers (null-safe equality, identity strings, arrays); Dart's operators and Object methods.
  - `org.springframework.util.PatternMatchUtils` (1, proposed): Simple * patterns; Dart's RegExp, and the AntPathMatcher.
  - `org.springframework.util.StopWatch*` (2, proposed): Dart's Stopwatch (dart:core).
  - `org.springframework.util.comparator` (5, proposed): Comparators; Dart Comparator functions and package:collection.

## spring-expression

### Found types with members missing (20)

- `org.springframework.expression.ConstructorExecutor`, 1 of 1: `execute`
- `org.springframework.expression.EvaluationContext` (Dart `QueryExpressionContext`), 15 of 15: `assignVariable`, `getBeanResolver`, `getConstructorResolvers`, `getIndexAccessors`, `getMethodResolvers`, `getOperatorOverloader`, `getPropertyAccessors`, `getRootObject`, `getTypeComparator`, `getTypeConverter`, `getTypeLocator`, `isAssignmentEnabled`, `isCompilationSupported`, `lookupVariable`, `setVariable`
- `org.springframework.expression.Expression`, 1 of 6: `getValueTypeDescriptor`
- `org.springframework.expression.MethodExecutor`, 1 of 1: `execute`
- `org.springframework.expression.Operation` (Dart `EndpointOperation`), 6 of 6: `ADD`, `DIVIDE`, `MODULUS`, `MULTIPLY`, `POWER`, `SUBTRACT`
- `org.springframework.expression.ParserContext`, 1 of 4: `TEMPLATE_EXPRESSION`
- `org.springframework.expression.common.CompositeStringExpression`, 2 of 7: `getExpressions`, `getValueTypeDescriptor`
- `org.springframework.expression.common.LiteralExpression`, 1 of 6: `getValueTypeDescriptor`
- `org.springframework.expression.spel.ExpressionState`, 13 of 19: `convertValue`, `enterScope`, `exitScope`, `findType`, `getEvaluationContext`, `getPropertyAccessors`, `getRootContextObject`, `getScopeRootContextObject`, `getTypeComparator`, `getTypeConverter`, `popActiveContextObject`, `pushActiveContextObject`, `setVariable`
- `org.springframework.expression.spel.SpelNode`, 11 of 12: `generateCode`, `getChild`, `getChildCount`, `getEndPosition`, `getObjectClass`, `getStartPosition`, `getTypedValue`, `isCompilable`, `isWritable`, `setValue`, `toStringAST`
- `org.springframework.expression.spel.SpelParserConfiguration`, 6 of 19: `DEFAULT_MAX_BIG_POWER_BITS`, `SPRING_EXPRESSION_COMPILER_MODE_PROPERTY_NAME`, `SPRING_EXPRESSION_MAX_BIG_POWER_BITS_PROPERTY_NAME`, `getCompilerClassLoader`, `getCompilerMode`, `getMaximumBigPowerBits`
- `org.springframework.expression.spel.SpelParserConfiguration$Builder` (Dart `SpelParserConfigurationBuilder`), 3 of 10: `compilerClassLoader`, `compilerMode`, `maximumBigPowerBits`
- `org.springframework.expression.spel.standard.SpelExpression`, 6 of 12: `compileExpression`, `getEvaluationContext`, `getValueTypeDescriptor`, `revertToInterpreted`, `setEvaluationContext`, `toStringAST`
- `org.springframework.expression.spel.standard.SpelExpressionParser`, 1 of 2: `doParseExpression`
- `org.springframework.expression.spel.support.DataBindingMethodResolver` (Dart `IntrospectionMethodResolver`), 1 of 2: `forInstanceMethodInvocation`
- `org.springframework.expression.spel.support.DataBindingPropertyAccessor` (Dart `IntrospectionPropertyAccessor`), 2 of 2: `forReadOnlyAccess`, `forReadWriteAccess`
- `org.springframework.expression.spel.support.MapAccessor`, 4 of 8: `generateCode`, `getPropertyType`, `getSpecificTargetClasses`, `isCompilable`
- `org.springframework.expression.spel.support.SimpleEvaluationContext`, 2 of 18: `REFLECTIVE_CONVERSION_PROPERTY_NAME`, `isCompilationSupported`
- `org.springframework.expression.spel.support.SimpleEvaluationContext$Builder` (Dart `SimpleEvaluationContextBuilder`), 3 of 11: `withCompilationSupported`, `withConverter`, `withTypedRootObject`
- `org.springframework.expression.spel.support.StandardEvaluationContext`, 6 of 34: `applyDelegatesTo`, `registerMethodFilter`, `removeConstructorResolver`, `removeIndexAccessor`, `removeMethodResolver`, `removePropertyAccessor`

### Left out

- **jvm** (17)
  - `org.springframework.expression.ExpressionInvocationTargetException` (1, proposed): Wraps an exception thrown by a reflected method; SpelEvaluationException carries the cause.
  - `org.springframework.expression.MethodFilter` (1, proposed): Filters reflected methods.
  - `org.springframework.expression.spel.CodeFlow*` (3, proposed): Compiling SpEL to JVM bytecode.
  - `org.springframework.expression.spel.Compil*` (3, proposed): Compiling SpEL to JVM bytecode.
  - `org.springframework.expression.spel.SpelCompilerMode` (1, proposed): Compiling SpEL to JVM bytecode.
  - `org.springframework.expression.spel.standard.SpelCompiler` (1, proposed): Compiling SpEL to JVM bytecode.
  - `org.springframework.expression.spel.support.Reflecti*` (7, decided (framework/core/spring_core_dart/README.md)): Reflection; SpEL reads the @Introspected classes (IntrospectionPropertyAccessor, IntrospectionMethodResolver).
- **internal** (58)
  - `org.springframework.expression.TargetedAccessor` (1, proposed): The target types of an accessor; PropertyAccessor and IndexAccessor decide per object.
  - `org.springframework.expression.TypedValue` (1, proposed): A value with its type descriptor; accessors and resolvers return plain values.
  - `org.springframework.expression.common.ExpressionUtils` (1, proposed): Value conversion helpers of expressions; the evaluation context's TypeConverter.
  - `org.springframework.expression.common.TemplateAwareExpressionParser` (1, proposed): The base of parsers of template expressions; SpelExpressionParser parses templates itself.
  - `org.springframework.expression.spel.InternalParseException` (1, proposed): The parser's internal exception; SpelParseException reaches the caller.
  - `org.springframework.expression.spel.ast.A*` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.B*` (2, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.C*` (2, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.E*` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.F*` (2, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.I*` (5, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.L*` (2, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.M*` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.N*` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.O*` (22, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.P*` (2, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.Q*` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.R*` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.S*` (3, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.T*` (3, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.ValueRef$*` (2, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.ast.VariableReference` (1, proposed): The nodes of the SpEL syntax tree; the port's tree has its own node classes (BinaryOperator, UnaryOperator, Literal, ...) for the same language.
  - `org.springframework.expression.spel.support.BooleanTypedValue` (1, proposed): A TypedValue of a boolean.

## spring-jdbc

### Gap `org.springframework.jdbc.JdbcUpdateAffectedIncorrectNumberOfRowsException`, planned in unplanned: The error of an update that changed another number of rows than expected (the jdbc.object updates and checked updates). (1)

- `org.springframework.jdbc`: `JdbcUpdateAffectedIncorrectNumberOfRowsException`

### Gap `org.springframework.jdbc.core.simple.*JdbcInsert*`, planned in unplanned: SimpleJdbcInsert, inserts built from a table's metadata. (3)

- `org.springframework.jdbc.core.simple`: `AbstractJdbcInsert`, `SimpleJdbcInsert`, `SimpleJdbcInsertOperations`

### Gap `org.springframework.jdbc.core.simple.JdbcClient$Batch*`, planned in unplanned: Spring 7.1's batch statements of JdbcClient. (2)

- `org.springframework.jdbc.core.simple`: `JdbcClient.BatchEntry`, `JdbcClient.BatchSpec`

### Gap `org.springframework.jdbc.datasource.LazyConnectionDataSourceProxy`, planned in unplanned: A DataSource that gets its connection on the first statement (and routes read-only work). (1)

- `org.springframework.jdbc.datasource`: `LazyConnectionDataSourceProxy`

### Gap `org.springframework.jdbc.datasource.lookup`, planned in unplanned: AbstractRoutingDataSource, one DataSource that routes to others by a key (a tenant, read-only work) and its lookups. (7)

- `org.springframework.jdbc.datasource.lookup`: `AbstractRoutingDataSource`, `BeanFactoryDataSourceLookup`, `DataSourceLookup`, `DataSourceLookupFailureException`, `IsolationLevelDataSourceRouter`, `MapDataSourceLookup`, `SingleDataSourceLookup`

### Gap `org.springframework.jdbc.support.DatabaseStartupValidator`, planned in unplanned: A bean that waits until the database accepts connections before the context goes on. (1)

- `org.springframework.jdbc.support`: `DatabaseStartupValidator`

### Gap `org.springframework.jdbc.support.incrementer`, planned in unplanned: Key incrementers over database sequences and tables (DataFieldMaxValueIncrementer); the starter's ids come from identity columns or the application. (21)

- `org.springframework.jdbc.support.incrementer`: `AbstractColumnMaxValueIncrementer`, `AbstractDataFieldMaxValueIncrementer`, `AbstractIdentityColumnMaxValueIncrementer`, `AbstractSequenceMaxValueIncrementer`, `DataFieldMaxValueIncrementer`, `Db2LuwMaxValueIncrementer`, `Db2MainframeMaxValueIncrementer`, `H2SequenceMaxValueIncrementer`, `HanaSequenceMaxValueIncrementer`, `HsqlMaxValueIncrementer`, `HsqlSequenceMaxValueIncrementer`, `MariaDBSequenceMaxValueIncrementer`, `MySQLIdentityColumnMaxValueIncrementer`, `MySQLMaxValueIncrementer`, `OracleSequenceMaxValueIncrementer`, `PostgresSequenceMaxValueIncrementer`, `SqlServerMaxValueIncrementer`, `SqlServerSequenceMaxValueIncrementer`, `SqliteMaxValueIncrementer`, `SybaseAnywhereMaxValueIncrementer`, `SybaseMaxValueIncrementer`

### Found types with members missing (37)

- `org.springframework.jdbc.BadSqlGrammarException`, 1 of 2: `getSQLException`
- `org.springframework.jdbc.IncorrectResultSetColumnCountException`, 2 of 2: `getActualCount`, `getExpectedCount`
- `org.springframework.jdbc.UncategorizedSQLException` (Dart `UncategorizedSqlException`), 1 of 2: `getSQLException`
- `org.springframework.jdbc.core.BeanPropertyRowMapper` (Dart `DataClassRowMapper`), 20 of 20: `constructMappedInstance`, `getColumnValue`, `getConversionService`, `getMappedClass`, `hasMappedProperties`, `initBeanWrapper`, `initialize`, `isCheckFullyPopulated`, `isPrimitivesDefaultedForNullValue`, `logger`, `lowerCaseName`, `mapRow`, `mappedNames`, `newInstance`, `setCheckFullyPopulated`, `setConversionService`, `setMappedClass`, `setPrimitivesDefaultedForNullValue`, `suppressProperty`, `underscoreName`
- `org.springframework.jdbc.core.ColumnMapRowMapper`, 4 of 4: `createColumnMap`, `getColumnKey`, `getColumnValue`, `mapRow`
- `org.springframework.jdbc.core.ConnectionCallback`, 1 of 1: `doInConnection`
- `org.springframework.jdbc.core.DataClassRowMapper` (Dart `EntityRowMapper`), 3 of 3: `constructMappedInstance`, `initialize`, `newInstance`
- `org.springframework.jdbc.core.JdbcOperations` (Dart `JdbcTemplate`), 2 of 10: `call`, `queryForRowSet`
- `org.springframework.jdbc.core.JdbcTemplate`, 25 of 36: `applyStatementSettings`, `call`, `createConnectionProxy`, `createResultsMap`, `extractOutputParameters`, `extractReturnedResults`, `getColumnMapRowMapper`, `getFetchSize`, `getMaxRows`, `handleWarnings`, `isIgnoreWarnings`, `isResultsMapCaseInsensitive`, `isSkipResultsProcessing`, `isSkipUndeclaredResults`, `newArgPreparedStatementSetter`, `newArgTypePreparedStatementSetter`, `processResultSet`, `queryForRowSet`, `setFetchSize`, `setIgnoreWarnings`, `setMaxRows`, `setResultsMapCaseInsensitive`, `setSkipResultsProcessing`, `setSkipUndeclaredResults`, `translateException`
- `org.springframework.jdbc.core.ResultSetExtractor`, 1 of 1: `extractData`
- `org.springframework.jdbc.core.RowMapper`, 1 of 1: `mapRow`
- `org.springframework.jdbc.core.SimplePropertyRowMapper` (Dart `DataClassRowMapper`), 1 of 1: `mapRow`
- `org.springframework.jdbc.core.SingleColumnRowMapper`, 6 of 6: `convertValueToRequiredType`, `getColumnValue`, `mapRow`, `newInstance`, `setConversionService`, `setRequiredType`
- `org.springframework.jdbc.core.namedparam.BeanPropertySqlParameterSource`, 3 of 5: `getParameterNames`, `getReadablePropertyNames`, `getSqlType`
- `org.springframework.jdbc.core.namedparam.MapSqlParameterSource`, 4 of 7: `addValues`, `getParameterNames`, `getValues`, `hasValues`
- `org.springframework.jdbc.core.namedparam.NamedParameterJdbcOperations` (Dart `NamedParameterJdbcTemplate`), 2 of 10: `getJdbcOperations`, `queryForRowSet`
- `org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate`, 9 of 17: `DEFAULT_CACHE_LIMIT`, `getCacheLimit`, `getJdbcOperations`, `getJdbcTemplate`, `getParsedSql`, `getPreparedStatementCreator`, `getPreparedStatementCreatorFactory`, `queryForRowSet`, `setCacheLimit`
- `org.springframework.jdbc.core.namedparam.NamedParameterUtils`, 6 of 6: `buildSqlParameterList`, `buildSqlTypeArray`, `buildValueArray`, `parseSqlStatement`, `parseSqlStatementIntoString`, `substituteNamedParameters`
- `org.springframework.jdbc.core.namedparam.SqlParameterSource`, 4 of 6: `TYPE_UNKNOWN`, `getParameterNames`, `getSqlType`, `getTypeName`
- `org.springframework.jdbc.core.simple.JdbcClient`, 1 of 2: `create`
- `org.springframework.jdbc.core.simple.JdbcClient$ResultQuerySpec` (Dart `ResultQuerySpec`), 6 of 6: `listOfRows`, `optionalValue`, `rowSet`, `singleColumn`, `singleRow`, `singleValue`
- `org.springframework.jdbc.core.simple.JdbcClient$StatementSpec` (Dart `StatementSpec`), 4 of 9: `batch`, `withFetchSize`, `withMaxRows`, `withQueryTimeout`
- `org.springframework.jdbc.core.simple.SimpleJdbcCall` (Dart `FunctionDataStore`), 13 of 13: `declareParameters`, `execute`, `executeFunction`, `executeObject`, `returningResultSet`, `useInParameterNames`, `withCatalogName`, `withFunctionName`, `withNamedBinding`, `withProcedureName`, `withReturnValue`, `withSchemaName`, `withoutProcedureColumnMetaDataAccess`
- `org.springframework.jdbc.datasource.ConnectionHolder`, 6 of 11: `SAVEPOINT_NAME_PREFIX`, `clear`, `createSavepoint`, `getConnectionHandle`, `released`, `supportsSavepoints`
- `org.springframework.jdbc.datasource.DataSourceTransactionManager`, 9 of 18: `afterPropertiesSet`, `doResume`, `doSuspend`, `getResourceFactory`, `isEnforceReadOnly`, `obtainDataSource`, `prepareTransactionalConnection`, `setEnforceReadOnly`, `translateException`
- `org.springframework.jdbc.datasource.DataSourceUtils`, 9 of 12: `CONNECTION_SYNCHRONIZATION_ORDER`, `applyTimeout`, `applyTransactionTimeout`, `doCloseConnection`, `doGetConnection`, `doReleaseConnection`, `getTargetConnection`, `prepareConnectionForTransaction`, `resetConnectionAfterTransaction`
- `org.springframework.jdbc.datasource.IsolationLevelDataSourceAdapter` (Dart `JdbcSessionHook`), 6 of 6: `doGetConnection`, `getCurrentIsolationLevel`, `getCurrentReadOnlyFlag`, `getIsolationLevel`, `setIsolationLevel`, `setIsolationLevelName`
- `org.springframework.jdbc.datasource.SimpleDriverDataSource` (Dart `DriverDataSource`), 2 of 4: `getConnectionFromDriver`, `setDriverClass`
- `org.springframework.jdbc.datasource.UserCredentialsDataSourceAdapter` (Dart `JdbcSessionHook`), 8 of 8: `doGetConnection`, `getConnection`, `removeCredentialsFromCurrentThread`, `setCatalog`, `setCredentialsForCurrentThread`, `setPassword`, `setSchema`, `setUsername`
- `org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseBuilder` (Dart `InMemoryDataStore`), 16 of 17: `addDefaultScripts`, `addScript`, `addScripts`, `build`, `continueOnError`, `generateUniqueName`, `ignoreFailedDrops`, `setBlockCommentEndDelimiter`, `setBlockCommentStartDelimiter`, `setCommentPrefix`, `setCommentPrefixes`, `setDataSourceFactory`, `setDatabaseConfigurer`, `setScriptEncoding`, `setSeparator`, `setType`
- `org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseFactory` (Dart `InMemoryDataStore`), 11 of 11: `DEFAULT_DATABASE_NAME`, `getDataSource`, `getDatabase`, `initDatabase`, `setDataSourceFactory`, `setDatabaseConfigurer`, `setDatabaseName`, `setDatabasePopulator`, `setDatabaseType`, `setGenerateUniqueDatabaseName`, `shutdownDatabase`
- `org.springframework.jdbc.datasource.init.ScriptStatementFailedException` (Dart `ScriptException`), 1 of 1: `buildErrorMessage`
- `org.springframework.jdbc.datasource.init.ScriptUtils`, 6 of 8: `DEFAULT_BLOCK_COMMENT_END_DELIMITER`, `DEFAULT_BLOCK_COMMENT_START_DELIMITER`, `DEFAULT_COMMENT_PREFIX`, `DEFAULT_COMMENT_PREFIXES`, `EOF_STATEMENT_SEPARATOR`, `FALLBACK_STATEMENT_SEPARATOR`
- `org.springframework.jdbc.support.GeneratedKeyHolder` (Dart `KeyHolder`), 2 of 4: `getKeyList`, `getKeys`
- `org.springframework.jdbc.support.JdbcTransactionManager` (Dart `DataSourceTransactionManager`), 7 of 7: `afterPropertiesSet`, `getExceptionTranslator`, `isLazyInit`, `setDatabaseProductName`, `setExceptionTranslator`, `setLazyInit`, `translateException`
- `org.springframework.jdbc.support.KeyHolder`, 2 of 4: `getKeyList`, `getKeys`
- `org.springframework.jdbc.support.SQLErrorCodeSQLExceptionTranslator` (Dart `PostgresDialect`), 6 of 6: `createCustomException`, `doTranslate`, `getSqlErrorCodes`, `setDataSource`, `setDatabaseProductName`, `setSqlErrorCodes`

### Left out

- **jvm** (78)
  - `org.springframework.jdbc.InvalidResultSetAccessException` (1, proposed): An invalid access to a JDBC ResultSet; rows are JdbcRow values.
  - `org.springframework.jdbc.SQLWarningException` (1, proposed): JDBC's SQLWarning.
  - `org.springframework.jdbc.core.AggregatedBatchUpdateException` (1, proposed): JDBC's BatchUpdateException of a batch in parts.
  - `org.springframework.jdbc.core.*PreparedStatement*` (11, proposed): JDBC prepared statements (java.sql); the port's drivers take the SQL and a list of Dart values.
  - `org.springframework.jdbc.core.*CallableStatement*` (3, proposed): JDBC callable statements (java.sql); a database function is called with SQL (@Procedure, SimpleJdbcCall's counterpart in the data store).
  - `org.springframework.jdbc.core.*SqlTypeValue` (3, proposed): Values with a JDBC SQL type (java.sql.Types); the drivers bind Dart values by their type.
  - `org.springframework.jdbc.*Kt` (2, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.jdbc.core.ParameterDisposer` (1, proposed): Cleans up JDBC statement parameters.
  - `org.springframework.jdbc.core.ParameterMapper` (1, proposed): Maps parameters with a JDBC connection for callable statements.
  - `org.springframework.jdbc.core.ResultSetSupportingSqlParameter` (1, proposed): Declared JDBC parameters (in, out, in-out) with SQL types, for stored procedures.
  - `org.springframework.jdbc.core.Sql*Parameter` (3, proposed): Declared JDBC parameters (in, out, in-out) with SQL types, for stored procedures.
  - `org.springframework.jdbc.core.SqlParameterValue` (1, proposed): A value with its JDBC SQL type (java.sql.Types); the drivers bind Dart values by their type.
  - `org.springframework.jdbc.core.SqlReturn*` (3, proposed): Declared results of JDBC stored procedure calls.
  - `org.springframework.jdbc.core.StatementCallback` (1, proposed): JDBC statements (java.sql); executeWithConnection gives the port's JdbcConnection.
  - `org.springframework.jdbc.core.StatementCreatorUtils` (1, proposed): Binds Java values to JDBC statements by SQL type (java.sql.Types).
  - `org.springframework.jdbc.core.metadata` (22, proposed): Call and table metadata read through JDBC's DatabaseMetaData, for SimpleJdbcCall and SimpleJdbcInsert.
  - `org.springframework.jdbc.core.support` (6, proposed): Helpers over JDBC prepared statements and SQL types (java.sql); the port's drivers bind a list of Dart values.
  - `org.springframework.jdbc.datasource.ConnectionProxy` (1, proposed): A proxy of a JDBC connection.
  - `org.springframework.jdbc.datasource.DriverManagerDataSource` (1, proposed): java.sql.DriverManager; DriverDataSource opens connections of the starter's drivers.
  - `org.springframework.jdbc.datasource.ShardingKey*` (2, proposed): JDBC 4.3 sharding keys.
  - `org.springframework.jdbc.datasource.lookup.JndiDataSourceLookup` (1, proposed): JNDI, a Java platform API.
  - `org.springframework.jdbc.support.DatabaseMetaDataCallback` (1, proposed): JDBC's DatabaseMetaData.
  - `org.springframework.jdbc.support.JdbcUtils` (1, proposed): Helpers over JDBC's ResultSet, Connection and DatabaseMetaData; each SqlDialect reads the values of its driver.
  - `org.springframework.jdbc.support.MetaDataAccessException` (1, proposed): JDBC's DatabaseMetaData.
  - `org.springframework.jdbc.support.SqlArrayValue` (1, proposed): JDBC arrays (java.sql.Array); the drivers bind Dart lists.
  - `org.springframework.jdbc.support.SqlValue` (1, proposed): Values that set themselves on a JDBC statement.
  - `org.springframework.jdbc.support.lob` (6, proposed): JDBC large objects (Blob, Clob).
- **differs** (54)
  - `org.springframework.jdbc.config` (2, proposed): The jdbc XML namespace.
  - `org.springframework.jdbc.core.RowCallbackHandler` (1, proposed): Rows one by one; queryForStream gives them as a Stream.
  - `org.springframework.jdbc.core.RowCountCallbackHandler` (1, proposed): Rows one by one; queryForStream gives them as a Stream.
  - `org.springframework.jdbc.core.SqlRowSetResultSetExtractor` (1, proposed): Disconnected row sets over a JDBC ResultSet; a query gives its rows as a list or a Stream.
  - `org.springframework.jdbc.core.namedparam.EmptySqlParameterSource` (1, proposed): An empty parameter source; an empty MapSqlParameterSource.
  - `org.springframework.jdbc.core.namedparam.SimplePropertySqlParameterSource` (1, proposed): Parameters from a record's or class's properties; BeanPropertySqlParameterSource reads the @Introspected properties.
  - `org.springframework.jdbc.core.namedparam.SqlParameterSourceUtils` (1, proposed): Builds batches of parameter sources; the batch methods take lists of values.
  - `org.springframework.jdbc.datasource.AbstractDataSource` (1, proposed): The base of JDBC DataSources; a custom data source implements the port's DataSource interface (PooledDataSource and DriverDataSource are the starter's).
  - `org.springframework.jdbc.datasource.DelegatingDataSource` (1, decided (framework/starters/spring_boot_starter_data/README.md)): A wrapper of DataSources; JdbcSessionHook beans prepare the connections' sessions.
  - `org.springframework.jdbc.datasource.SingleConnectionDataSource` (1, proposed): A DataSource of one connection; the in-memory databases of tests (TestDatabase).
  - `org.springframework.jdbc.datasource.TransactionAwareDataSourceProxy` (1, proposed): A DataSource that joins the current transaction; DataSourceUtils and JdbcTemplate join it.
  - `org.springframework.jdbc.datasource.embedded.ConnectionProperties` (1, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.embedded.DataSourceFactory` (1, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.embedded.EmbeddedDatabase` (1, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseConfigurer*` (3, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseFactoryBean` (1, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseType` (1, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.embedded.OutputStreamFactory` (1, proposed): Embedded Java databases (H2, HSQL, Derby); the data starter's in-memory SQLite (TestDatabase, @DataTest) stands for them.
  - `org.springframework.jdbc.datasource.init.*DatabasePopulator*` (3, proposed): Runs SQL scripts; ScriptUtils runs them, and the starter's ScriptDatabaseInitializer at startup (spring.sql.init.*).
  - `org.springframework.jdbc.datasource.init.DataSourceInitializer` (1, proposed): Runs SQL scripts at startup; the starter's ScriptDatabaseInitializer (spring.sql.init.*).
  - `org.springframework.jdbc.datasource.init.ResourceDatabasePopulator` (1, proposed): Runs SQL scripts; ScriptUtils runs them, and the starter's ScriptDatabaseInitializer at startup (spring.sql.init.*).
  - `org.springframework.jdbc.object` (15, proposed): JDBC operations as reusable objects (SqlQuery, SqlUpdate, StoredProcedure), Spring's older API; JdbcTemplate, JdbcClient and repositories (@Procedure) do their work.
  - `org.springframework.jdbc.support.AbstractFallbackSQLExceptionTranslator` (1, proposed): Each SqlDialect translates its driver's errors into DataAccessException (Spring's error code tables); there is no pluggable translator.
  - `org.springframework.jdbc.support.CustomSQL*` (3, proposed): Each SqlDialect translates its driver's errors into DataAccessException (Spring's error code tables); there is no pluggable translator.
  - `org.springframework.jdbc.support.SQLErrorCodes*` (2, proposed): Each SqlDialect translates its driver's errors into DataAccessException (Spring's error code tables); there is no pluggable translator.
  - `org.springframework.jdbc.support.SQLExceptionSubclassTranslator` (1, proposed): Each SqlDialect translates its driver's errors into DataAccessException (Spring's error code tables); there is no pluggable translator.
  - `org.springframework.jdbc.support.SQLExceptionTranslator` (1, proposed): Each SqlDialect translates its driver's errors into DataAccessException (Spring's error code tables); there is no pluggable translator.
  - `org.springframework.jdbc.support.SQLStateSQLExceptionTranslator` (1, proposed): Each SqlDialect translates its driver's errors into DataAccessException (Spring's error code tables); there is no pluggable translator.
  - `org.springframework.jdbc.support.rowset` (4, proposed): Disconnected row sets over a JDBC ResultSet; a query gives its rows as a list (queryForList, JdbcResult) or a Stream.
- **internal** (14)
  - `org.springframework.jdbc.core.RowMapperResultSetExtractor` (1, proposed): The extractor behind query with a RowMapper; JdbcTemplate.query applies the mapper itself.
  - `org.springframework.jdbc.core.SqlProvider` (1, proposed): An object that tells its SQL for error messages; the port's exceptions carry the SQL.
  - `org.springframework.jdbc.core.namedparam.AbstractSqlParameterSource` (1, proposed): The base of parameter sources; MapSqlParameterSource and BeanPropertySqlParameterSource implement SqlParameterSource.
  - `org.springframework.jdbc.core.simple.AbstractJdbcCall` (1, proposed): The base of SimpleJdbcCall.
  - `org.springframework.jdbc.core.simple.SimpleJdbcCallOperations` (1, proposed): The interface of SimpleJdbcCall.
  - `org.springframework.jdbc.datasource.AbstractDriverBasedDataSource` (1, proposed): The base of DataSources over a JDBC driver; DriverDataSource.
  - `org.springframework.jdbc.datasource.*ConnectionHandle` (2, proposed): Handles of JDBC connections; ConnectionHolder holds the port's JdbcConnection.
  - `org.springframework.jdbc.datasource.JdbcTransactionObjectSupport` (1, proposed): The base of JDBC transaction objects; DataSourceTransactionObject.
  - `org.springframework.jdbc.datasource.SmartDataSource` (1, proposed): A DataSource that tells whether to close a connection; DataSourceUtils releases them.
  - `org.springframework.jdbc.datasource.init.CannotReadScriptException` (1, proposed): Failures of a SQL script; ScriptException and ScriptStatementFailedException.
  - `org.springframework.jdbc.datasource.init.ScriptParseException` (1, proposed): Failures of a SQL script; ScriptException and ScriptStatementFailedException.
  - `org.springframework.jdbc.datasource.init.UncategorizedScriptException` (1, proposed): Failures of a SQL script; ScriptException and ScriptStatementFailedException.
  - `org.springframework.jdbc.support.JdbcAccessor` (1, proposed): The base of JdbcTemplate.

## spring-messaging

### Gap `org.springframework.messaging`, planned in roadmap/spring_boot_starter_websocket.md: The messaging abstraction under STOMP (messages, channels, handlers, templates, converters, @MessageMapping), planned with STOMP for both sides. (162)

- `org.springframework.messaging`: `Message`, `MessageChannel`, `MessageDeliveryException`, `MessageHandler`, `MessageHandlingException`, `MessageHeaders`, `MessagingException`, `PollableChannel`, `SubscribableChannel`
- `org.springframework.messaging.converter`: `AbstractJsonMessageConverter`, `AbstractMessageConverter`, `ByteArrayMessageConverter`, `CompositeMessageConverter`, `ContentTypeResolver`, `DefaultContentTypeResolver`, `GenericMessageConverter`, `JacksonJsonMessageConverter`, `MessageConverter`, `SimpleMessageConverter`, `SmartMessageConverter`, `StringMessageConverter`
- `org.springframework.messaging.core`: `AbstractDestinationResolvingMessagingTemplate`, `AbstractMessageReceivingTemplate`, `AbstractMessageSendingTemplate`, `AbstractMessagingTemplate`, `BeanFactoryMessageChannelDestinationResolver`, `CachingDestinationResolverProxy`, `CompositeMessagePostProcessor`, `DestinationResolutionException`, `DestinationResolver`, `DestinationResolvingMessageReceivingOperations`, `DestinationResolvingMessageRequestReplyOperations`, `DestinationResolvingMessageSendingOperations`, `GenericMessagingTemplate`, `MessagePostProcessor`, `MessageReceivingOperations`, `MessageRequestReplyOperations`, `MessageSendingOperations`
- `org.springframework.messaging.handler`: `AbstractMessageCondition`, `CompositeMessageCondition`, `DestinationPatternsMessageCondition`, `HandlerMethod`, `MessageCondition`, `MessagingAdviceBean`
- `org.springframework.messaging.handler.annotation`: `DestinationVariable`, `Header`, `Headers`, `MessageExceptionHandler`, `MessageMapping`, `Payload`, `SendTo`, `ValueConstants`
- `org.springframework.messaging.handler.annotation.support`: `AbstractNamedValueMethodArgumentResolver`, `AbstractNamedValueMethodArgumentResolver.NamedValueInfo`, `AnnotationExceptionHandlerMethodResolver`, `DefaultMessageHandlerMethodFactory`, `DestinationVariableMethodArgumentResolver`, `HeaderMethodArgumentResolver`, `HeadersMethodArgumentResolver`, `MessageHandlerMethodFactory`, `MessageMethodArgumentResolver`, `MethodArgumentNotValidException`, `MethodArgumentTypeMismatchException`, `PayloadMethodArgumentResolver`
- `org.springframework.messaging.handler.invocation`: `AbstractAsyncReturnValueHandler`, `AbstractExceptionHandlerMethodResolver`, `AbstractMethodMessageHandler`, `AsyncHandlerMethodReturnValueHandler`, `CompletableFutureReturnValueHandler`, `HandlerMethodArgumentResolver`, `HandlerMethodArgumentResolverComposite`, `HandlerMethodReturnValueHandler`, `HandlerMethodReturnValueHandlerComposite`, `InvocableHandlerMethod`, `MethodArgumentResolutionException`
- `org.springframework.messaging.simp`: `SimpAttributes`, `SimpLogging`, `SimpMessageHeaderAccessor`, `SimpMessageMappingInfo`, `SimpMessageSendingOperations`, `SimpMessageType`, `SimpMessageTypeMessageCondition`, `SimpMessagingTemplate`, `SimpSessionScope`
- `org.springframework.messaging.simp.annotation`: `SendToUser`, `SubscribeMapping`
- `org.springframework.messaging.simp.annotation.support`: `MissingSessionUserException`, `PrincipalMethodArgumentResolver`, `SendToMethodReturnValueHandler`, `SimpAnnotationMethodMessageHandler`, `SubscriptionMethodReturnValueHandler`
- `org.springframework.messaging.simp.broker`: `AbstractBrokerMessageHandler`, `AbstractSubscriptionRegistry`, `BrokerAvailabilityEvent`, `DefaultSubscriptionRegistry`, `OrderedMessageChannelDecorator`, `SimpleBrokerMessageHandler`, `SubscriptionRegistry`
- `org.springframework.messaging.simp.config`: `AbstractBrokerRegistration`, `AbstractMessageBrokerConfiguration`, `ChannelRegistration`, `MessageBrokerRegistry`, `SimpleBrokerRegistration`, `StompBrokerRelayRegistration`, `TaskExecutorRegistration`
- `org.springframework.messaging.simp.stomp`: `BufferingStompDecoder`, `ConnectionHandlingStompSession`, `ConnectionLostException`, `DefaultStompSession`, `SplittingStompEncoder`, `StompBrokerRelayMessageHandler`, `StompBrokerRelayMessageHandler.Stats`, `StompClientSupport`, `StompCommand`, `StompConversionException`, `StompDecoder`, `StompEncoder`, `StompFrameHandler`, `StompHeaderAccessor`, `StompHeaders`, `StompSession`, `StompSession.Receiptable`, `StompSession.Subscription`, `StompSessionHandler`, `StompSessionHandlerAdapter`, `StompTcpConnectionHandler`, `StompTcpMessageCodec`
- `org.springframework.messaging.simp.user`: `DefaultUserDestinationResolver`, `DestinationUserNameProvider`, `MultiServerUserRegistry`, `SimpSession`, `SimpSubscription`, `SimpSubscriptionMatcher`, `SimpUser`, `SimpUserRegistry`, `UserDestinationMessageHandler`, `UserDestinationResolver`, `UserDestinationResult`, `UserRegistryMessageHandler`
- `org.springframework.messaging.support`: `AbstractHeaderMapper`, `AbstractMessageChannel`, `AbstractMessageChannel.ChannelInterceptorChain`, `AbstractSubscribableChannel`, `ChannelInterceptor`, `ErrorMessage`, `ExecutorChannelInterceptor`, `ExecutorSubscribableChannel`, `GenericMessage`, `HeaderMapper`, `IdTimestampMessageHeaderInitializer`, `ImmutableMessageChannelInterceptor`, `InterceptableChannel`, `MessageBuilder`, `MessageHandlingRunnable`, `MessageHeaderAccessor`, `MessageHeaderInitializer`, `NativeMessageHeaderAccessor`
- `org.springframework.messaging.tcp`: `FixedIntervalReconnectStrategy`, `ReconnectStrategy`, `TcpConnection`, `TcpConnectionHandler`, `TcpOperations`

### Gap `org.springframework.messaging.simp.SimpAttributesContextHolder`, planned in roadmap/spring_boot_starter_websocket.md: The STOMP session's attributes of the current message (planned with STOMP). (1)

- `org.springframework.messaging.simp`: `SimpAttributesContextHolder`

### Left out

- **differs** (27)
  - `org.springframework.messaging.ReactiveMessageHandler` (1, proposed): Message handling of the reactive stack (RSocket).
  - `org.springframework.messaging.handler.annotation.reactive` (8, proposed): Message handling of the reactive stack (RSocket).
  - `org.springframework.messaging.handler.invocation.ReactiveReturnValueHandler` (1, proposed): Message handling of the reactive stack (RSocket).
  - `org.springframework.messaging.handler.invocation.reactive` (10, proposed): Message handling of the reactive stack (RSocket).
  - `org.springframework.messaging.simp.stomp.ReactorNetty*` (1, proposed): Reactor Netty's TCP client, of the reactive stack.
  - `org.springframework.messaging.simp.stomp.StompReactorNettyCodec` (1, proposed): Codecs of Reactor Netty's TCP client, of the reactive stack.
  - `org.springframework.messaging.tcp.reactor` (5, proposed): Reactor Netty's TCP client, of the reactive stack.
- **jvm** (33)
  - `org.springframework.messaging.converter.Gson*` (1, proposed): Gson, another Java JSON library.
  - `org.springframework.messaging.converter.Jsonb*` (1, proposed): JSON-B, another Java JSON API.
  - `org.springframework.messaging.*KotlinSerialization*` (1, proposed): Kotlin serialization.
  - `org.springframework.messaging.converter.Marshalling*` (1, proposed): XML marshalling (JAXB, XStream).
  - `org.springframework.messaging.handler.annotation.MessageMappingReflectiveProcessor` (1, proposed): Reflection hints of native images.
  - `org.springframework.messaging.rsocket` (26, proposed): RSocket.
  - `org.springframework.messaging.*Kt` (2, proposed): Kotlin extensions; Dart has extension methods of its own.
- **integration** (2)
  - `org.springframework.messaging.converter.Protobuf*` (2, proposed): Protocol Buffers through Google's Java library.

## spring-test

### Gap `org.springframework.test.context.ContextHierarchy`, planned in unplanned: Test contexts in a parent and child hierarchy (@ContextHierarchy). (1)

- `org.springframework.test.context`: `ContextHierarchy`

### Gap `org.springframework.test.context.event.ApplicationEvents*`, planned in unplanned: Recording the events published during a test (@RecordApplicationEvents, ApplicationEvents). (3)

- `org.springframework.test.context.event`: `ApplicationEvents`, `ApplicationEventsHolder`, `ApplicationEventsTestExecutionListener`

### Gap `org.springframework.test.context.event.RecordApplicationEvents`, planned in unplanned: Recording the events published during a test (@RecordApplicationEvents, ApplicationEvents). (1)

- `org.springframework.test.context.event`: `RecordApplicationEvents`

### Gap `org.springframework.test.context.jdbc.*`, planned in unplanned: @Sql, SQL scripts run around a test, with its settings (SqlConfig, the execution phase, merging); tests run scripts through ScriptUtils. (8)

- `org.springframework.test.context.jdbc`: `Sql`, `Sql.ExecutionPhase`, `SqlConfig`, `SqlConfig.ErrorMode`, `SqlConfig.TransactionMode`, `SqlMergeMode`, `SqlMergeMode.MergeMode`, `SqlScriptsTestExecutionListener`

### Gap `org.springframework.test.context.transaction.*Transaction`, planned in unplanned: Methods run before and after a test's transaction (@BeforeTransaction, @AfterTransaction) and TestTransaction to end or flag it. (3)

- `org.springframework.test.context.transaction`: `AfterTransaction`, `BeforeTransaction`, `TestTransaction`

### Gap `org.springframework.test.jdbc`, planned in unplanned: JdbcTestUtils, helpers of database tests (count rows, delete from tables). (1)

- `org.springframework.test.jdbc`: `JdbcTestUtils`

### Gap `org.springframework.test.web.ModelAndViewAssert`, planned in roadmap/spring_boot_starter_web.md: Assertions of a ModelAndView (part of the roadmap's MVC views). (1)

- `org.springframework.test.web`: `ModelAndViewAssert`

### Gap `org.springframework.test.web.servlet.setup.MockMvcBuilders`, planned in unplanned: MockMvc over chosen controllers without the whole application (standaloneSetup). (1)

- `org.springframework.test.web.servlet.setup`: `MockMvcBuilders`

### Gap `org.springframework.test.web.servlet.setup.RouterFunctionMockMvcBuilder`, planned in unplanned: Functional endpoints (RouterFunction) and their MockMvc. (1)

- `org.springframework.test.web.servlet.setup`: `RouterFunctionMockMvcBuilder`

### Gap `org.springframework.test.web.servlet.setup.StandaloneMockMvcBuilder`, planned in unplanned: MockMvc over chosen controllers without the whole application (standaloneSetup). (1)

- `org.springframework.test.web.servlet.setup`: `StandaloneMockMvcBuilder`

### Found types with members missing (16)

- `org.springframework.mock.http.server.reactive.MockServerHttpRequest`, 9 of 12: `delete`, `get`, `getLocalAddress`, `getNativeRequest`, `head`, `options`, `patch`, `post`, `put`
- `org.springframework.mock.http.server.reactive.MockServerHttpResponse`, 10 of 10: `applyCookies`, `applyHeaders`, `applyStatusCode`, `getBody`, `getBodyAsString`, `getNativeResponse`, `setComplete`, `setWriteHandler`, `writeAndFlushWithInternal`, `writeWithInternal`
- `org.springframework.mock.web.MockMultipartFile` (Dart `InMemoryMultipartFile`), 1 of 8: `getInputStream`
- `org.springframework.test.annotation.DirtiesContext`, 3 of 3: `classMode`, `hierarchyMode`, `methodMode`
- `org.springframework.test.context.ActiveProfiles`, 3 of 4: `inheritProfiles`, `resolver`, `value`
- `org.springframework.test.context.TestPropertySource`, 5 of 7: `encoding`, `factory`, `inheritLocations`, `inheritProperties`, `value`
- `org.springframework.test.context.bean.override.BeanOverride`, 1 of 1: `value`
- `org.springframework.test.context.bean.override.BeanOverrideProcessor`, 2 of 2: `createHandler`, `createHandlers`
- `org.springframework.test.context.bean.override.convention.TestBean`, 4 of 5: `contextName`, `enforceOverride`, `methodName`, `value`
- `org.springframework.test.web.client.MockRestServiceServer` (Dart `MockHttpTransport`), 4 of 5: `bindTo`, `createServer`, `expect`, `verify`
- `org.springframework.test.web.client.RequestMatcher`, 1 of 1: `match`
- `org.springframework.test.web.client.ResponseActions` (Dart `MockResponseBuilder`), 2 of 2: `andExpect`, `andRespond`
- `org.springframework.test.web.servlet.MockMvc`, 1 of 2: `getDispatcherServlet`
- `org.springframework.test.web.servlet.MvcResult`, 6 of 8: `getAsyncResult`, `getFlashMap`, `getHandler`, `getInterceptors`, `getModelAndView`, `getResolvedException`
- `org.springframework.test.web.servlet.ResultActions`, 1 of 4: `andExpectAll`
- `org.springframework.test.web.servlet.request.MockMvcRequestBuilders` (Dart `MockRequestBuilder`), 10 of 10: `asyncDispatch`, `delete`, `get`, `head`, `multipart`, `options`, `patch`, `post`, `put`, `request`

### Left out

- **differs** (212)
  - `org.springframework.mock.env.*` (2, proposed): A mock environment for unit tests; a StandardEnvironment with a MapPropertySource, or springBootTest's properties.
  - `org.springframework.mock.http.MockHttpInputMessage` (1, proposed): Mock messages for converter tests; MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.http.MockHttpOutputMessage` (1, proposed): Mock messages for converter tests; MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.http.client.MockClientHttp*` (2, proposed): Mock client requests and responses; MockHttpTransport answers with MockResponseBuilder.
  - `org.springframework.mock.http.client.reactive` (2, proposed): Mocks of the reactive HTTP client.
  - `org.springframework.mock.web.reactive` (2, proposed): Mocks of the reactive stack.
  - `org.springframework.mock.web.server` (3, proposed): Mocks of the reactive stack.
  - `org.springframework.test.annotation.DirtiesContext$*` (3, decided (framework/starters/spring_boot_starter_test/README.md)): The class, method and hierarchy modes of @DirtiesContext; on a class it restarts the context after each of its tests, and there is no classMode or methodMode.
  - `org.springframework.test.context.ActiveProfilesResolver` (1, proposed): Active profiles computed in code; the profiles parameter of springBootTest takes any Dart expression.
  - `org.springframework.test.context.ApplicationContextFailureProcessor` (1, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.Bootstrap*` (3, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.CacheAwareContextLoaderDelegate` (1, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.ContextConfiguration` (1, proposed): The configuration of a test context; the modules passed to springBootTest or the SpringApplication, and ContextInitializer.
  - `org.springframework.test.context.Context*` (7, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.DynamicPropertyRegistrar` (1, decided (framework/starters/spring_boot_starter_test/README.md)): Beans that register dynamic properties; dynamicProperties is a parameter of springBootTest (test classes have @DynamicPropertySource).
  - `org.springframework.test.context.MergedContextConfiguration` (1, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.MethodInvoker` (1, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.NestedTestConfiguration*` (2, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.SmartContextLoader` (1, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.TestConstructor*` (2, proposed): Constructor injection into test classes; test classes get beans through @Autowired late fields.
  - `org.springframework.test.context.TestContext*` (6, proposed): The TestContext framework (bootstrappers, loaders, merged configurations, customizers, the test context itself); springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.TestExecutionListener*` (3, proposed): Listeners of the TestContext framework; package:test's setUp and tearDown, and the test class's @BeforeEach and @AfterEach methods.
  - `org.springframework.test.context.TestPropertySources` (1, proposed): The container of a repeatable annotation; Dart annotations repeat without one.
  - `org.springframework.test.context.bean.override.mockito` (7, decided (framework/starters/spring_boot_starter_test/README.md)): Mockito mocks and spies as beans; BeanOverride takes a ready-made object of any mock library, and there is no automatic reset.
  - `org.springframework.test.context.cache` (6, decided (framework/starters/spring_boot_starter_test/README.md)): The context cache across test classes; each springBootTest starts its own context, shared by the tests of its main or group.
  - `org.springframework.test.context.event` (16, proposed): Events of the TestContext framework's test phases and their listeners; package:test's setUp and tearDown, and the test class's @BeforeEach and @AfterEach methods.
  - `org.springframework.test.context.jdbc.SqlGroup` (1, proposed): The container of a repeatable annotation; Dart annotations repeat without one.
  - `org.springframework.test.context.support` (23, proposed): The TestContext framework's context loaders and listeners; springBootTest and the generated test classes build the context.
  - `org.springframework.test.context.transaction.TransactionalTestExecutionListener` (1, decided (framework/starters/spring_boot_starter_data/README.md)): Runs each test in a rolled-back transaction; runInTestTransaction and @DataTest do it (data README).
  - `org.springframework.test.util.AopTestUtils` (1, proposed): The target behind a proxy; AopUtils and AopTarget.
  - `org.springframework.test.util.AssertionErrors` (1, proposed): Assertion helpers of Spring's own matchers; package:test's expect.
  - `org.springframework.test.util.JsonPathExpectationsHelper` (1, proposed): JsonPath expectations; MockMvc's json expectation with matchers.
  - `org.springframework.test.util.TestSocketUtils` (1, proposed): Finds a free port; server.port=0 (WebEnvironment.randomPort) picks one.
  - `org.springframework.test.web.client.ExpectedCount` (1, proposed): How often a request is expected; MockHttpTransport keeps the requests for checks.
  - `org.springframework.test.web.client.ResponseCreator` (1, proposed): Creates mock responses; MockHttpTransport answers with a MockResponseBuilder.
  - `org.springframework.test.web.client.match` (4, proposed): Request matchers of MockRestServiceServer; MockHttpTransport matches a request by method and path and keeps the requests for checks.
  - `org.springframework.test.web.client.response` (3, proposed): Response creators of MockRestServiceServer; MockHttpTransport answers with a MockResponseBuilder.
  - `org.springframework.test.web.reactive.server` (32, decided (framework/starters/spring_boot_starter_test/README.md)): WebTestClient; tests use a RestClient against localServerPort, or MockMvc.
  - `org.springframework.test.web.servlet.ResultHandler` (1, proposed): Result handlers (print, log); MvcResult gives the response to print.
  - `org.springframework.test.web.servlet.ResultMatcher` (1, decided (framework/starters/spring_boot_starter_test/README.md)): Result matchers; MockMvc takes named expectations (status, json with matchers).
  - `org.springframework.test.web.servlet.assertj` (12, proposed): MockMvcTester's AssertJ assertions; MockMvc takes named expectations (status, json with matchers).
  - `org.springframework.test.web.servlet.client` (30, decided (framework/starters/spring_boot_starter_test/README.md)): RestTestClient and the clients over MockMvc; tests use a RestClient against localServerPort, or MockMvc.
  - `org.springframework.test.web.servlet.result` (15, decided (framework/starters/spring_boot_starter_test/README.md)): Result matchers and handlers; MockMvc takes named expectations (status, json with matchers).
  - `org.springframework.test.web.servlet.setup.*` (6, proposed): Builders and configurers of MockMvc; app.mockMvc or an injected MockMvc runs the whole application, and RequestPostProcessor adapts requests.
- **internal** (32)
  - `org.springframework.mock.http.server.reactive.MockServerHttpRequest$*` (2, proposed): The builders of MockServerHttpRequest; it takes named parameters.
  - `org.springframework.test.context.bean.override.BeanOverrideHandler` (1, proposed): The plumbing of bean overrides; BeanOverride and BeanOverrideProcessor.
  - `org.springframework.test.context.bean.override.BeanOverrideStrategy` (1, proposed): The plumbing of bean overrides; BeanOverride and BeanOverrideProcessor.
  - `org.springframework.test.context.bean.override.BeanOverrideTestExecutionListener` (1, proposed): The plumbing of bean overrides; BeanOverride and BeanOverrideProcessor.
  - `org.springframework.test.context.bean.override.BeanOverrideUtils` (1, proposed): The plumbing of bean overrides; BeanOverride and BeanOverrideProcessor.
  - `org.springframework.test.context.transaction.TestContextTransactionUtils` (1, proposed): Finds the transaction manager of a test; runInTestTransaction takes the context's managers.
  - `org.springframework.test.context.util` (2, proposed): The TestContext framework's helpers.
  - `org.springframework.test.web.client.*RequestExpectationManager*` (5, proposed): The expectation managers of MockRestServiceServer; MockHttpTransport matches a request by method and path and answers.
  - `org.springframework.test.web.client.DefaultRequestExpectation*` (2, proposed): The expectation managers of MockRestServiceServer; MockHttpTransport matches a request by method and path and answers.
  - `org.springframework.test.web.client.MockRestServiceServer$*` (1, proposed): The expectation managers of MockRestServiceServer; MockHttpTransport matches a request by method and path and answers.
  - `org.springframework.test.web.client.RequestExpectation` (1, proposed): The expectation managers of MockRestServiceServer; MockHttpTransport matches a request by method and path and answers.
  - `org.springframework.test.web.servlet.MockMvcBuilder*` (2, proposed): Builders of MockMvc; app.mockMvc or an injected MockMvc runs the whole application.
  - `org.springframework.test.web.servlet.RequestBuilder` (1, proposed): Request builders of MockMvc; MockRequestBuilder.
  - `org.springframework.test.web.servlet.SmartRequestBuilder` (1, proposed): Request builders of MockMvc; MockRequestBuilder.
  - `org.springframework.test.web.servlet.request.Abstract*` (2, proposed): Request builders of MockMvc; MockRequestBuilder and MockMvc.multipart.
  - `org.springframework.test.web.servlet.request.ConfigurableSmartRequestBuilder` (1, proposed): Request builders of MockMvc; MockRequestBuilder and MockMvc.multipart.
  - `org.springframework.test.web.servlet.request.MockMultipartHttpServletRequestBuilder` (1, proposed): Request builders of MockMvc; MockRequestBuilder and MockMvc.multipart.
  - `org.springframework.test.web.support` (6, proposed): Base classes of the AssertJ and client assertions.
- **jvm** (82)
  - `org.springframework.mock.web.Delegating*` (2, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockA*` (1, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockB*` (1, proposed): JSP mocks.
  - `org.springframework.mock.web.MockC*` (1, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockF*` (3, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockHttp*` (4, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockJ*` (1, proposed): JSP mocks.
  - `org.springframework.mock.web.MockMultipartH*` (1, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockPa*` (2, proposed): Servlet and JSP API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockR*` (1, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.MockS*` (3, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.mock.web.PassThrough*` (1, proposed): Servlet API mocks; MockMvc runs requests through MockServerHttpRequest and MockServerHttpResponse.
  - `org.springframework.test.context.junit.jupiter` (9, proposed): JUnit Jupiter's extension and conditions; the generator writes package:test groups.
  - `org.springframework.test.context.testng` (2, proposed): TestNG.
  - `org.springframework.test.context.web` (9, proposed): Servlet web application contexts for tests; springBootTest(webEnvironment:) starts the web starter.
  - `org.springframework.test.http` (2, proposed): AssertJ assertions; package:test matchers and MockMvc's named expectations.
  - `org.springframework.test.json` (11, proposed): AssertJ and JSONassert assertions of JSON; MockMvc's json expectation and package:test matchers.
  - `org.springframework.test.util.ExceptionCollector*` (2, proposed): Soft assertions of AssertJ; package:test's expect.
  - `org.springframework.test.util.MethodAssert` (1, proposed): AssertJ assertions over reflected methods.
  - `org.springframework.test.util.ReflectionTestUtils` (1, proposed): Reflection.
  - `org.springframework.test.util.X*ExpectationsHelper` (2, proposed): XML and XPath expectations through Java's XML APIs.
  - `org.springframework.test.validation` (1, proposed): AssertJ assertions; package:test matchers.
  - `org.springframework.test.web.UriAssert` (1, proposed): AssertJ assertions; package:test matchers.
  - `org.springframework.test.*Kt` (4, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.test.web.servlet.DispatcherServletCustomizer` (1, proposed): The DispatcherServlet of MockMvc.
  - `org.springframework.test.web.servlet.*Dsl` (15, proposed): The Kotlin DSL of MockMvc.
- **generator** (9)
  - `org.springframework.test.context.aot` (9, proposed): Ahead-of-time processing of test contexts; the generator is the port's AOT.
- **integration** (10)
  - `org.springframework.test.web.servlet.htmlunit` (10, proposed): HtmlUnit and Selenium WebDriver over MockMvc.

## spring-tx

### Gap `org.springframework.dao.DataRetrievalFailureException`, planned in unplanned: Classes of the DataAccessException hierarchy the data starter does not have (its IncorrectResultSizeDataAccessException extends NonTransientDataAccessException directly). (1)

- `org.springframework.dao`: `DataRetrievalFailureException`

### Gap `org.springframework.dao.*DataAccessResourceException`, planned in unplanned: Classes of the DataAccessException hierarchy the data starter does not have. (2)

- `org.springframework.dao`: `NonTransientDataAccessResourceException`, `TransientDataAccessResourceException`

### Gap `org.springframework.dao.RecoverableDataAccessException`, planned in unplanned: Classes of the DataAccessException hierarchy the data starter does not have. (1)

- `org.springframework.dao`: `RecoverableDataAccessException`

### Gap `org.springframework.dao.TypeMismatchDataAccessException`, planned in unplanned: Classes of the DataAccessException hierarchy the data starter does not have. (1)

- `org.springframework.dao`: `TypeMismatchDataAccessException`

### Gap `org.springframework.dao.UncategorizedDataAccessException`, planned in unplanned: Classes of the DataAccessException hierarchy the data starter does not have (its UncategorizedSqlException extends DataAccessException directly). (1)

- `org.springframework.dao`: `UncategorizedDataAccessException`

### Gap `org.springframework.transaction.ConfigurableTransactionManager`, planned in unplanned: Listeners of transaction begin, commit and rollback (TransactionExecutionListener, Spring 6.1), added to a transaction manager. (1)

- `org.springframework.transaction`: `ConfigurableTransactionManager`

### Gap `org.springframework.transaction.TransactionExecution*`, planned in unplanned: Listeners of transaction begin, commit and rollback (TransactionExecutionListener, Spring 6.1), added to a transaction manager. (2)

- `org.springframework.transaction`: `TransactionExecution`, `TransactionExecutionListener`

### Gap `org.springframework.transaction.annotation.RestrictedTransactionalEventListenerFactory`, planned in unplanned: @TransactionalEventListener: listeners run at a phase of the publishing transaction. (1)

- `org.springframework.transaction.annotation`: `RestrictedTransactionalEventListenerFactory`

### Gap `org.springframework.transaction.event`, planned in unplanned: @TransactionalEventListener and TransactionalApplicationListener: listeners run at a phase of the publishing transaction (after commit, after rollback). (7)

- `org.springframework.transaction.event`: `TransactionPhase`, `TransactionalApplicationListener`, `TransactionalApplicationListener.SynchronizationCallback`, `TransactionalApplicationListenerAdapter`, `TransactionalApplicationListenerMethodAdapter`, `TransactionalEventListener`, `TransactionalEventListenerFactory`

### Gap `org.springframework.transaction.interceptor.MethodRollbackEvent`, planned in unplanned: Spring 7.1's event published when a transactional method rolls back. (1)

- `org.springframework.transaction.interceptor`: `MethodRollbackEvent`

### Gap `org.springframework.transaction.support.SimpleTransactionScope`, planned in unplanned: The transaction scope, beans that live as long as the current transaction. (1)

- `org.springframework.transaction.support`: `SimpleTransactionScope`

### Found types with members missing (19)

- `org.springframework.dao.IncorrectUpdateSemanticsDataAccessException`, 1 of 1: `wasDataUpdated`
- `org.springframework.transaction.InvalidTimeoutException`, 1 of 1: `getTimeout`
- `org.springframework.transaction.TransactionDefinition`, 16 of 19: `ISOLATION_DEFAULT`, `ISOLATION_READ_COMMITTED`, `ISOLATION_READ_UNCOMMITTED`, `ISOLATION_REPEATABLE_READ`, `ISOLATION_SERIALIZABLE`, `PROPAGATION_MANDATORY`, `PROPAGATION_NESTED`, `PROPAGATION_NEVER`, `PROPAGATION_NOT_SUPPORTED`, `PROPAGATION_REQUIRED`, `PROPAGATION_REQUIRES_NEW`, `PROPAGATION_SUPPORTS`, `TIMEOUT_DEFAULT`, `getIsolationLevel`, `getPropagationBehavior`, `withDefaults`
- `org.springframework.transaction.TransactionStatus`, 1 of 2: `flush`
- `org.springframework.transaction.TransactionSystemException`, 3 of 4: `contains`, `getOriginalException`, `initApplicationException`
- `org.springframework.transaction.annotation.AnnotationTransactionAttributeSource` (Dart `TransactionAnnotationPointcut`), 6 of 6: `addDefaultRollbackRule`, `allowPublicMethodsOnly`, `determineTransactionAttribute`, `findTransactionAttribute`, `isCandidateClass`, `setPublicMethodsOnly`
- `org.springframework.transaction.annotation.Isolation`, 2 of 6: `DEFAULT`, `value`
- `org.springframework.transaction.annotation.Propagation`, 1 of 8: `value`
- `org.springframework.transaction.annotation.Transactional`, 4 of 12: `noRollbackForClassName`, `rollbackForClassName`, `timeoutString`, `value`
- `org.springframework.transaction.interceptor.BeanFactoryTransactionAttributeSourceAdvisor` (Dart `TransactionAnnotationPointcut`), 3 of 3: `getPointcut`, `setClassFilter`, `setTransactionAttributeSource`
- `org.springframework.transaction.interceptor.TransactionAspectSupport$TransactionInfo` (Dart `TransactionInfo`), 6 of 6: `getJoinpointIdentification`, `getTransactionAttribute`, `getTransactionManager`, `getTransactionStatus`, `hasTransaction`, `newTransactionStatus`
- `org.springframework.transaction.interceptor.TransactionInterceptor`, 1 of 2: `setApplicationEventPublisher`
- `org.springframework.transaction.support.AbstractPlatformTransactionManager`, 34 of 44: `SYNCHRONIZATION_ALWAYS`, `SYNCHRONIZATION_NEVER`, `SYNCHRONIZATION_ON_ACTUAL_TRANSACTION`, `determineTimeout`, `doResume`, `doSuspend`, `getDefaultTimeout`, `getTransactionExecutionListeners`, `getTransactionSynchronization`, `invokeAfterCompletion`, `isFailEarlyOnGlobalRollbackOnly`, `isGlobalRollbackOnParticipationFailure`, `isNestedTransactionAllowed`, `isRollbackOnCommitFailure`, `isValidateExistingTransaction`, `logger`, `prepareForCommit`, `prepareSynchronization`, `registerAfterCompletionWithExistingTransaction`, `resume`, `setDefaultTimeout`, `setFailEarlyOnGlobalRollbackOnly`, `setGlobalRollbackOnParticipationFailure`, `setNestedTransactionAllowed`, `setRollbackOnCommitFailure`, `setTransactionExecutionListeners`, `setTransactionSynchronization`, `setTransactionSynchronizationName`, `setValidateExistingTransaction`, `shouldCommitOnGlobalRollbackOnly`, `suspend`, `triggerBeforeCommit`, `triggerBeforeCompletion`, `useSavepointForNestedTransaction`
- `org.springframework.transaction.support.DefaultTransactionDefinition` (Dart `TransactionDefinition`), 11 of 17: `PREFIX_ISOLATION`, `PREFIX_PROPAGATION`, `PREFIX_TIMEOUT`, `READ_ONLY_MARKER`, `getDefinitionDescription`, `getIsolationLevel`, `getPropagationBehavior`, `setIsolationLevel`, `setIsolationLevelName`, `setPropagationBehavior`, `setPropagationBehaviorName`
- `org.springframework.transaction.support.DefaultTransactionStatus`, 8 of 13: `flush`, `getSavepointManager`, `getSuspendedResources`, `getTransaction`, `isDebug`, `isNested`, `isNewSynchronization`, `isTransactionSavepointManager`
- `org.springframework.transaction.support.TransactionOperations` (Dart `TransactionTemplate`), 1 of 3: `withoutTransaction`
- `org.springframework.transaction.support.TransactionSynchronization`, 7 of 13: `STATUS_COMMITTED`, `STATUS_ROLLED_BACK`, `STATUS_UNKNOWN`, `flush`, `getOrder`, `resume`, `suspend`
- `org.springframework.transaction.support.TransactionSynchronizationManager`, 8 of 21: `bindSynchronizedResource`, `clear`, `clearSynchronization`, `getResourceMap`, `getSynchronizations`, `initSynchronization`, `isSynchronizationActive`, `unbindResourceIfPossible`
- `org.springframework.transaction.support.TransactionTemplate`, 4 of 5: `afterPropertiesSet`, `getTransactionManager`, `logger`, `setTransactionManager`

### Left out

- **differs** (28)
  - `org.springframework.dao.annotation.*` (2, proposed): Exception translation by a proxy of @Repository beans; the JDBC layer translates its drivers' errors itself (each SqlDialect, as Spring's error codes).
  - `org.springframework.dao.support.*PersistenceExceptionTranslat*` (3, proposed): Exception translation by a proxy of @Repository beans; the JDBC layer translates its drivers' errors itself (each SqlDialect, as Spring's error codes).
  - `org.springframework.dao.support.DataAccessUtils` (1, proposed): Result-size helpers; JdbcTemplate.queryForObject and JdbcClient's single checks the size.
  - `org.springframework.transaction.Reactive*` (2, proposed): Reactive transactions; the port's transactions are asynchronous already (Future, Zones).
  - `org.springframework.transaction.annotation.EnableTransactionManagement` (1, proposed): The data starter turns transactions on; its auto-configuration pairs TransactionAnnotationPointcut with TransactionInterceptor.
  - `org.springframework.transaction.annotation.RollbackOn` (1, decided (framework/starters/spring_boot_starter_data/README.md)): Every exception rolls back unless listed in noRollbackFor (Dart has no checked exceptions), what Spring's RollbackOn.ALL_EXCEPTIONS sets.
  - `org.springframework.transaction.annotation.TransactionManagementConfigurer` (1, proposed): The default transaction manager is the primary PlatformTransactionManager bean; @Transactional(transactionManager:) names another.
  - `org.springframework.transaction.config` (4, proposed): The tx XML namespace.
  - `org.springframework.transaction.interceptor.TransactionProxyFactoryBean` (1, proposed): A transactional proxy declared as a factory bean; @Transactional on the class or its methods.
  - `org.springframework.transaction.reactive.*` (11, proposed): Reactive transactions; the port's transactions are asynchronous already (Future, Zones).
  - `org.springframework.transaction.support.TransactionCallback` (1, proposed): The callback of TransactionTemplate.execute is a Dart function.
- **jvm** (24)
  - `org.springframework.jca` (8, proposed): The Jakarta Connector Architecture (resource adapters, message endpoints), a Java platform API.
  - `org.springframework.transaction.HeuristicCompletionException` (1, proposed): Heuristic outcomes of JTA transactions.
  - `org.springframework.transaction.annotation.Ejb3TransactionAnnotationParser` (1, proposed): EJB 3's transaction annotations.
  - `org.springframework.transaction.annotation.JtaTransactionAnnotationParser` (1, proposed): JTA's @Transactional.
  - `org.springframework.transaction.interceptor.*Editor` (2, proposed): java.beans property editors.
  - `org.springframework.transaction.jta` (9, proposed): JTA, a Java API.
  - `org.springframework.transaction.*Kt` (1, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.transaction.support.CallbackPreferringPlatformTransactionManager` (1, proposed): A manager that runs the callback itself (WebSphere's UOW); PlatformTransactionManager.
- **internal** (33)
  - `org.springframework.transaction.NoTransactionException` (1, proposed): No current transaction; TransactionSynchronizationManager answers null or false instead.
  - `org.springframework.transaction.TransactionSuspensionNotSupportedException` (1, proposed): A manager that cannot suspend; the starter's managers suspend by the structure of the Zones.
  - `org.springframework.transaction.TransactionUsageException` (1, proposed): An intermediate exception class; IllegalTransactionStateException and the others extend TransactionException.
  - `org.springframework.transaction.annotation.AbstractTransactionManagementConfiguration` (1, proposed): The configuration behind @EnableTransactionManagement; the data auto-configuration.
  - `org.springframework.transaction.annotation.ProxyTransactionManagementConfiguration` (1, proposed): The configuration behind @EnableTransactionManagement; the data auto-configuration.
  - `org.springframework.transaction.annotation.TransactionManagementConfigurationSelector` (1, proposed): The configuration behind @EnableTransactionManagement; the data auto-configuration.
  - `org.springframework.transaction.interceptor.*TransactionAttributeSource` (6, proposed): Sources of transaction attributes (by method name, by map, composite, fallback); TransactionAnnotationPointcut reads @Transactional.
  - `org.springframework.transaction.interceptor.*TransactionAttribute` (4, proposed): The transaction attribute model behind @Transactional; TransactionInterceptor applies @Transactional's settings and rollback rules itself.
  - `org.springframework.transaction.interceptor.*RollbackRuleAttribute` (2, proposed): The rollback rules of a transaction attribute; TransactionInterceptor matches rollbackFor and noRollbackFor itself.
  - `org.springframework.transaction.interceptor.TransactionAspectSupport` (1, proposed): The base of the transaction interceptor; TransactionInterceptor.
  - `org.springframework.transaction.interceptor.TransactionAspectSupport$InvocationCallback` (1, proposed): The base of the transaction interceptor; TransactionInterceptor.
  - `org.springframework.transaction.interceptor.TransactionAttributeSourceAdvisor` (1, proposed): The advisor of the transaction interceptor; the starter pairs TransactionAnnotationPointcut with TransactionInterceptor.
  - `org.springframework.transaction.interceptor.TransactionalProxy` (1, proposed): A marker of transactional proxies; the container knows its generated proxies.
  - `org.springframework.transaction.support.AbstractPlatformTransactionManager$SuspendedResourcesHolder` (1, proposed): The suspended resources of a transaction; the starter suspends by the structure of the Zones.
  - `org.springframework.transaction.support.AbstractTransactionStatus` (1, proposed): The base of transaction statuses; DefaultTransactionStatus.
  - `org.springframework.transaction.support.DelegatingTransactionDefinition` (1, proposed): A wrapper of definitions; TransactionDefinition is a value.
  - `org.springframework.transaction.support.ResourceHolder*` (3, proposed): Resources bound to a transaction; ConnectionHolder and TransactionSynchronizationManager.
  - `org.springframework.transaction.support.ResourceTransaction*` (2, proposed): Managers and definitions of a single resource; DataSourceTransactionManager.
  - `org.springframework.transaction.support.SimpleTransactionStatus` (1, proposed): A status without a transaction object; DefaultTransactionStatus.
  - `org.springframework.transaction.support.SmartTransactionObject` (1, proposed): A transaction object that knows it is rollback-only; DataSourceTransactionObject.
  - `org.springframework.transaction.support.TransactionSynchronizationUtils` (1, proposed): Helpers that call the synchronizations; TransactionSynchronizationManager does it.
- **generator** (2)
  - `org.springframework.transaction.annotation.*TransactionAnnotationParser` (2, proposed): Reading @Transactional by reflection; the generator reads it and TransactionAnnotationPointcut finds it.

## spring-web

### Gap `org.springframework.http.ETag`, planned in unplanned: ETag (Spring 6.1), a parsed entity tag; the web starter writes and compares tags as strings. (1)

- `org.springframework.http`: `ETag`

### Gap `org.springframework.http.client.observation`, planned in unplanned: Observations of HTTP client requests (http.client.requests), with the Observation API the port has. (6)

- `org.springframework.http.client.observation`: `ClientHttpObservationDocumentation`, `ClientHttpObservationDocumentation.HighCardinalityKeyNames`, `ClientHttpObservationDocumentation.LowCardinalityKeyNames`, `ClientRequestObservationContext`, `ClientRequestObservationConvention`, `DefaultClientRequestObservationConvention`

### Gap `org.springframework.http.converter.HttpMessageConverters*`, planned in unplanned: Spring 7's HttpMessageConverters builders, which configure the converters of the server and of the clients. (4)

- `org.springframework.http.converter`: `HttpMessageConverters`, `HttpMessageConverters.Builder`, `HttpMessageConverters.ClientBuilder`, `HttpMessageConverters.ServerBuilder`

### Gap `org.springframework.http.converter.ObjectToStringHttpMessageConverter`, planned in unplanned: A converter that writes and reads objects as text through the ConversionService. (1)

- `org.springframework.http.converter`: `ObjectToStringHttpMessageConverter`

### Gap `org.springframework.http.server.observation`, planned in unplanned: Observations of HTTP server requests (http.server.requests), with the Observation API the port has. (10)

- `org.springframework.http.server.observation`: `DefaultServerRequestObservationConvention`, `OpenTelemetryServerHttpObservationDocumentation`, `OpenTelemetryServerHttpObservationDocumentation.HighCardinalityKeyNames`, `OpenTelemetryServerHttpObservationDocumentation.LowCardinalityKeyNames`, `OpenTelemetryServerRequestObservationConvention`, `ServerHttpObservationDocumentation`, `ServerHttpObservationDocumentation.HighCardinalityKeyNames`, `ServerHttpObservationDocumentation.LowCardinalityKeyNames`, `ServerRequestObservationContext`, `ServerRequestObservationConvention`

### Gap `org.springframework.http.server.reactive.SslInfo`, planned in unplanned: The TLS session and client certificate of a request (the web starter does not hand the certificate to filters, the DPoP code notes). (1)

- `org.springframework.http.server.reactive`: `SslInfo`

### Gap `org.springframework.http.server.reactive.observation`, planned in unplanned: Observations of HTTP server requests (http.server.requests), with the Observation API the port has. (10)

- `org.springframework.http.server.reactive.observation`: `DefaultServerRequestObservationConvention`, `OpenTelemetryServerHttpObservationDocumentation`, `OpenTelemetryServerHttpObservationDocumentation.HighCardinalityKeyNames`, `OpenTelemetryServerHttpObservationDocumentation.LowCardinalityKeyNames`, `OpenTelemetryServerRequestObservationConvention`, `ServerHttpObservationDocumentation`, `ServerHttpObservationDocumentation.HighCardinalityKeyNames`, `ServerHttpObservationDocumentation.LowCardinalityKeyNames`, `ServerRequestObservationContext`, `ServerRequestObservationConvention`

### Gap `org.springframework.web.ErrorResponse$Interceptor`, planned in unplanned: Spring 7's interceptor of every ErrorResponse before it is written. (1)

- `org.springframework.web`: `ErrorResponse.Interceptor`

### Gap `org.springframework.web.accept.*ContentNegotiation*`, planned in unplanned: Configurable content negotiation (a format parameter, a fixed type, path extensions); the web starter reads the Accept header. (7)

- `org.springframework.web.accept`: `AbstractMappingContentNegotiationStrategy`, `ContentNegotiationManager`, `ContentNegotiationManagerFactoryBean`, `ContentNegotiationStrategy`, `FixedContentNegotiationStrategy`, `HeaderContentNegotiationStrategy`, `ParameterContentNegotiationStrategy`

### Gap `org.springframework.web.accept.*MediaTypeFileExtensionResolver`, planned in unplanned: Configurable content negotiation (a format parameter, a fixed type, path extensions); the web starter reads the Accept header. (2)

- `org.springframework.web.accept`: `MappingMediaTypeFileExtensionResolver`, `MediaTypeFileExtensionResolver`

### Gap `org.springframework.web.bind.EscapedErrors`, planned in roadmap/spring_boot_starter_web.md: HTML-escaped errors for server-rendered pages (the roadmap's MVC views). (1)

- `org.springframework.web.bind`: `EscapedErrors`

### Gap `org.springframework.web.bind.MissingMatrixVariableException`, planned in unplanned: @MatrixVariable, values in path segments (;name=value). (1)

- `org.springframework.web.bind`: `MissingMatrixVariableException`

### Gap `org.springframework.web.bind.WebDataBinder`, planned in roadmap/spring_boot_starter_web.md: Binding request parameters to objects, with @InitBinder (the roadmap's form binding, @ModelAttribute). (1)

- `org.springframework.web.bind`: `WebDataBinder`

### Gap `org.springframework.web.bind.annotation.BindParam`, planned in roadmap/spring_boot_starter_web.md: The parameter name of a field bound with @ModelAttribute (the roadmap's form binding). (1)

- `org.springframework.web.bind.annotation`: `BindParam`

### Gap `org.springframework.web.bind.annotation.InitBinder`, planned in roadmap/spring_boot_starter_web.md: Customizing the data binder of a controller (part of the roadmap's form binding). (1)

- `org.springframework.web.bind.annotation`: `InitBinder`

### Gap `org.springframework.web.bind.annotation.MatrixVariable`, planned in unplanned: @MatrixVariable, values in path segments (;name=value). (1)

- `org.springframework.web.bind.annotation`: `MatrixVariable`

### Gap `org.springframework.web.bind.annotation.ModelAttribute`, planned in roadmap/spring_boot_starter_web.md: Binding request parameters to a model object (the roadmap's form binding). (1)

- `org.springframework.web.bind.annotation`: `ModelAttribute`

### Gap `org.springframework.web.bind.support.*`, planned in roadmap/spring_boot_starter_web.md: The data binder factories and initializers of form binding (the roadmap's @ModelAttribute). (6)

- `org.springframework.web.bind.support`: `BindParamNameResolver`, `ConfigurableWebBindingInitializer`, `DefaultDataBinderFactory`, `WebBindingInitializer`, `WebDataBinderFactory`, `WebRequestDataBinder`

### Gap `org.springframework.web.bind.support.*SessionAttributeStore`, planned in roadmap/spring_boot_starter_web.md: Model attributes kept in the session between requests (@SessionAttributes), part of server-rendered views. (2)

- `org.springframework.web.bind.support`: `DefaultSessionAttributeStore`, `SessionAttributeStore`

### Gap `org.springframework.web.bind.support.*SessionStatus`, planned in roadmap/spring_boot_starter_web.md: Model attributes kept in the session between requests (@SessionAttributes), part of server-rendered views. (2)

- `org.springframework.web.bind.support`: `SessionStatus`, `SimpleSessionStatus`

### Gap `org.springframework.web.client.support.NotFoundRestClientAdapterDecorator`, planned in unplanned: Spring 7's decorator of HTTP service clients that turns a 404 into an empty result. (1)

- `org.springframework.web.client.support`: `NotFoundRestClientAdapterDecorator`

### Gap `org.springframework.web.context.annotation.*`, planned in unplanned: Request, session and application scoped beans (@RequestScope, @SessionScope, @ApplicationScope); the port's scopes are singleton and prototype. (3)

- `org.springframework.web.context.annotation`: `ApplicationScope`, `RequestScope`, `SessionScope`

### Gap `org.springframework.web.context.request.AbstractRequestAttributesScope`, planned in unplanned: Request, session and application scoped beans; the port's scopes are singleton and prototype. (1)

- `org.springframework.web.context.request`: `AbstractRequestAttributesScope`

### Gap `org.springframework.web.context.request.*RequestScope`, planned in unplanned: Request, session and application scoped beans; the port's scopes are singleton and prototype. (1)

- `org.springframework.web.context.request`: `RequestScope`

### Gap `org.springframework.web.context.request.*SessionScope`, planned in unplanned: Request, session and application scoped beans; the port's scopes are singleton and prototype. (1)

- `org.springframework.web.context.request`: `SessionScope`

### Gap `org.springframework.web.context.support.*RequestHandledEvent`, planned in unplanned: An event published after each request (RequestHandledEvent). (2)

- `org.springframework.web.context.support`: `RequestHandledEvent`, `ServletRequestHandledEvent`

### Gap `org.springframework.web.filter.*RequestLoggingFilter`, planned in unplanned: Request logging filters with the payload (CommonsRequestLoggingFilter); the dispatcher logs each request at debug, details with spring.mvc.log-request-details. (3)

- `org.springframework.web.filter`: `AbstractRequestLoggingFilter`, `CommonsRequestLoggingFilter`, `ServletContextRequestLoggingFilter`

### Gap `org.springframework.web.filter.FormContentFilter`, planned in roadmap/spring_boot_starter_web.md: Form fields of PUT, PATCH and DELETE bodies as request parameters (the roadmap's url-encoded fields in @RequestParam). (1)

- `org.springframework.web.filter`: `FormContentFilter`

### Gap `org.springframework.web.filter.HiddenHttpMethodFilter`, planned in unplanned: The HTTP method of an HTML form from a _method parameter. (1)

- `org.springframework.web.filter`: `HiddenHttpMethodFilter`

### Gap `org.springframework.web.filter.RelativeRedirectFilter`, planned in unplanned: Relative Location headers on redirects (RelativeRedirectFilter). (1)

- `org.springframework.web.filter`: `RelativeRedirectFilter`

### Gap `org.springframework.web.filter.ServerHttpObservationFilter`, planned in unplanned: Observations of HTTP server requests (http.server.requests), with the Observation API the port has. (1)

- `org.springframework.web.filter`: `ServerHttpObservationFilter`

### Gap `org.springframework.web.filter.ShallowEtagHeaderFilter`, planned in unplanned: An ETag computed from the response body, with 304 answers (ShallowEtagHeaderFilter). (1)

- `org.springframework.web.filter`: `ShallowEtagHeaderFilter`

### Gap `org.springframework.web.filter.UrlHandlerFilter*`, planned in unplanned: Trailing slash handling, a redirect or a rewrite (UrlHandlerFilter, Spring 6.2). (3)

- `org.springframework.web.filter`: `UrlHandlerFilter`, `UrlHandlerFilter.Builder`, `UrlHandlerFilter.Builder.TrailingSlashSpec`

### Gap `org.springframework.web.method.annotation.ErrorsMethodArgumentResolver`, planned in roadmap/spring_boot_starter_web.md: An Errors parameter after a @ModelAttribute (the roadmap's form binding). (1)

- `org.springframework.web.method.annotation`: `ErrorsMethodArgumentResolver`

### Gap `org.springframework.web.method.annotation.HandlerMethodValidat*`, planned in unplanned: The built-in validation of controller method parameters (constraints on @RequestParam, @PathVariable, ...), Spring 6.1's HandlerMethodValidationException. (3)

- `org.springframework.web.method.annotation`: `HandlerMethodValidationException`, `HandlerMethodValidationException.Visitor`, `HandlerMethodValidator`

### Gap `org.springframework.web.method.annotation.InitBinderDataBinderFactory`, planned in roadmap/spring_boot_starter_web.md: @InitBinder methods (part of the roadmap's form binding). (1)

- `org.springframework.web.method.annotation`: `InitBinderDataBinderFactory`

### Gap `org.springframework.web.method.annotation.MapMethodProcessor`, planned in roadmap/spring_boot_starter_web.md: The model of server-rendered views (the roadmap's MVC views, to investigate). (1)

- `org.springframework.web.method.annotation`: `MapMethodProcessor`

### Gap `org.springframework.web.method.annotation.ModelAttributeMethodProcessor`, planned in roadmap/spring_boot_starter_web.md: @ModelAttribute binding (the roadmap's form binding). (1)

- `org.springframework.web.method.annotation`: `ModelAttributeMethodProcessor`

### Gap `org.springframework.web.method.annotation.Model*`, planned in roadmap/spring_boot_starter_web.md: The model of server-rendered views (the roadmap's MVC views, to investigate). (2)

- `org.springframework.web.method.annotation`: `ModelFactory`, `ModelMethodProcessor`

### Gap `org.springframework.web.method.annotation.SessionAttributesHandler`, planned in roadmap/spring_boot_starter_web.md: Model attributes kept in the session between requests (@SessionAttributes), part of server-rendered views. (1)

- `org.springframework.web.method.annotation`: `SessionAttributesHandler`

### Gap `org.springframework.web.method.annotation.SessionStatusMethodArgumentResolver`, planned in roadmap/spring_boot_starter_web.md: Model attributes kept in the session between requests (@SessionAttributes), part of server-rendered views. (1)

- `org.springframework.web.method.annotation`: `SessionStatusMethodArgumentResolver`

### Gap `org.springframework.web.method.support.*HandlerMethodReturnValueHandler*`, planned in unplanned: Custom return value handlers of controller methods (HandlerMethodReturnValueHandler). (3)

- `org.springframework.web.method.support`: `AsyncHandlerMethodReturnValueHandler`, `HandlerMethodReturnValueHandler`, `HandlerMethodReturnValueHandlerComposite`

### Gap `org.springframework.web.method.support.*UriComponentsContributor`, planned in unplanned: Links to controller methods (MvcUriComponentsBuilder) and their contributors. (2)

- `org.springframework.web.method.support`: `CompositeUriComponentsContributor`, `UriComponentsContributor`

### Gap `org.springframework.web.method.support.ModelAndViewContainer`, planned in roadmap/spring_boot_starter_web.md: The model and view of server-rendered pages (the roadmap's MVC views, to investigate). (1)

- `org.springframework.web.method.support`: `ModelAndViewContainer`

### Gap `org.springframework.web.server.session.HeaderWebSessionIdResolver`, planned in unplanned: A session id in a request header instead of a cookie. (1)

- `org.springframework.web.server.session`: `HeaderWebSessionIdResolver`

### Gap `org.springframework.web.util.ContentCaching*`, planned in unplanned: Request and response wrappers that keep the body for logging (ContentCachingRequestWrapper), with the request logging filters. (2)

- `org.springframework.web.util`: `ContentCachingRequestWrapper`, `ContentCachingResponseWrapper`

### Found types with members missing (116)

- `org.springframework.http.CacheControl`, 1 of 15: `mustUnderstand`
- `org.springframework.http.ContentDisposition`, 3 of 13: `builder`, `empty`, `getCharset`
- `org.springframework.http.HttpHeaders`, 129 of 173: `ACCEPT_CHARSET`, `ACCEPT_ENCODING`, `ACCEPT_LANGUAGE`, `ACCEPT_PATCH`, `ACCEPT_QUERY`, `ACCEPT_RANGES`, `ACCESS_CONTROL_ALLOW_CREDENTIALS`, `ACCESS_CONTROL_ALLOW_HEADERS`, `ACCESS_CONTROL_ALLOW_METHODS`, `ACCESS_CONTROL_ALLOW_ORIGIN`, `ACCESS_CONTROL_EXPOSE_HEADERS`, `ACCESS_CONTROL_MAX_AGE`, `ACCESS_CONTROL_REQUEST_HEADERS`, `ACCESS_CONTROL_REQUEST_METHOD`, `AGE`, `ALLOW`, `AUTHORIZATION`, `CACHE_CONTROL`, `CONNECTION`, `CONTENT_ENCODING`, `CONTENT_LANGUAGE`, `CONTENT_LOCATION`, `CONTENT_RANGE`, `COOKIE`, `EXPECT`, `EXPIRES`, `FROM`, `HOST`, `IF_MATCH`, `IF_MODIFIED_SINCE`, `IF_RANGE`, `IF_UNMODIFIED_SINCE`, `LINK`, `MAX_FORWARDS`, `ORIGIN`, `PRAGMA`, `PROXY_AUTHENTICATE`, `PROXY_AUTHORIZATION`, `RANGE`, `REFERER`, `RETRY_AFTER`, `SERVER`, `SET_COOKIE`, `SET_COOKIE2`, `TE`, `TRAILER`, `TRANSFER_ENCODING`, `UPGRADE`, `USER_AGENT`, `VARY`, `VIA`, `WARNING`, `WWW_AUTHENTICATE`, `clearContentHeaders`, `containsHeader`, `copyOf`, `formatHeaders`, `get`, `getAcceptCharset`, `getAcceptLanguage`, `getAcceptLanguageAsLocales`, `getAcceptPatch`, `getAcceptQuery`, `getAccessControlAllowCredentials`, `getAccessControlAllowHeaders`, `getAccessControlAllowMethods`, `getAccessControlAllowOrigin`, `getAccessControlExposeHeaders`, `getAccessControlMaxAge`, `getAccessControlRequestHeaders`, `getAccessControlRequestMethod`, `getAllow`, `getCacheControl`, `getConnection`, `getContentLanguage`, `getETagValuesAsList`, `getExpires`, `getFieldValues`, `getFirst`, `getFirstDate`, `getFirstZonedDateTime`, `getHost`, `getIfMatch`, `getIfModifiedSince`, `getIfUnmodifiedSince`, `getOrDefault`, `getOrEmpty`, `getOrigin`, `getPragma`, `getRange`, `getUpgrade`, `getValuesAsList`, `getVary`, `hasHeaderValues`, `headerNames`, `headerSet`, `put`, `putIfAbsent`, `readOnlyHttpHeaders`, `setAcceptCharset`, `setAcceptLanguage`, `setAcceptLanguageAsLocales`, `setAcceptPatch`, `setAcceptQuery`, `setAccessControlAllowCredentials`, `setAccessControlAllowHeaders`, `setAccessControlAllowMethods`, `setAccessControlAllowOrigin`, `setAccessControlExposeHeaders`, `setAccessControlMaxAge`, `setAccessControlRequestHeaders`, `setAccessControlRequestMethod`, `setAllow`, `setCacheControl`, `setConnection`, `setContentLanguage`, `setExpires`, `setHost`, `setIfMatch`, `setIfModifiedSince`, `setIfUnmodifiedSince`, `setInstant`, `setOrigin`, `setPragma`, `setRange`, `setUpgrade`, `setVary`, `setZonedDateTime`, `toCommaDelimitedString`
- `org.springframework.http.HttpMethod`, 3 of 12: `compareTo`, `matches`, `name`
- `org.springframework.http.HttpRequest`, 1 of 3: `getURI`
- `org.springframework.http.InvalidMediaTypeException`, 1 of 2: `getMessage`
- `org.springframework.http.MediaType`, 37 of 68: `ALL_VALUE`, `APPLICATION_ATOM_XML_VALUE`, `APPLICATION_CBOR_VALUE`, `APPLICATION_FORM_URLENCODED_VALUE`, `APPLICATION_GRAPHQL_RESPONSE_VALUE`, `APPLICATION_JSONL`, `APPLICATION_JSONL_VALUE`, `APPLICATION_JSON_VALUE`, `APPLICATION_NDJSON_VALUE`, `APPLICATION_OCTET_STREAM_VALUE`, `APPLICATION_PDF_VALUE`, `APPLICATION_PROBLEM_JSON_VALUE`, `APPLICATION_PROBLEM_XML_VALUE`, `APPLICATION_PROTOBUF_VALUE`, `APPLICATION_RSS_XML_VALUE`, `APPLICATION_XHTML_XML_VALUE`, `APPLICATION_XML_VALUE`, `APPLICATION_YAML_VALUE`, `IMAGE_GIF_VALUE`, `IMAGE_JPEG_VALUE`, `IMAGE_PNG_VALUE`, `MULTIPART_FORM_DATA_VALUE`, `MULTIPART_MIXED_VALUE`, `MULTIPART_RELATED_VALUE`, `TEXT_EVENT_STREAM_VALUE`, `TEXT_HTML_VALUE`, `TEXT_MARKDOWN_VALUE`, `TEXT_PLAIN_VALUE`, `TEXT_XML_VALUE`, `asMediaType`, `asMediaTypes`, `checkParameters`, `copyQualityValue`, `isLessSpecific`, `isMoreSpecific`, `parseMediaType`, `removeQualityValue`
- `org.springframework.http.MediaTypeFactory`, 1 of 2: `getMediaTypes`
- `org.springframework.http.ProblemDetail`, 1 of 16: `initToStringContent`
- `org.springframework.http.ResponseCookie`, 3 of 10: `from`, `fromClientResponse`, `mutate`
- `org.springframework.http.ResponseEntity` (Dart `CallResponseSpec`), 12 of 12: `accepted`, `badRequest`, `created`, `getStatusCode`, `internalServerError`, `noContent`, `notFound`, `of`, `ofNullable`, `ok`, `status`, `unprocessableContent`
- `org.springframework.http.ResponseEntity$BodyBuilder` (Dart `ResponseEntityBuilder`), 1 of 3: `contentLength`
- `org.springframework.http.ResponseEntity$HeadersBuilder` (Dart `ResponseEntityBuilder`), 3 of 9: `allow`, `cacheControl`, `varyBy`
- `org.springframework.http.StreamingHttpOutputMessage$Body` (Dart `StreamingBody`), 1 of 2: `writeTo`
- `org.springframework.http.client.ClientHttpRequest` (Dart `HttpRequest`), 1 of 1: `execute`
- `org.springframework.http.client.ClientHttpRequestFactory` (Dart `FetchHttpTransport`), 1 of 1: `createRequest`
- `org.springframework.http.client.ClientHttpRequestInterceptor`, 2 of 3: `andThen`, `apply`
- `org.springframework.http.client.ClientHttpResponse` (Dart `HttpResponse`), 2 of 3: `close`, `getStatusText`
- `org.springframework.http.client.JdkClientHttpRequestFactory` (Dart `FetchHttpTransport`), 3 of 3: `createRequest`, `enableCompression`, `setReadTimeout`
- `org.springframework.http.client.MultipartBodyBuilder` (Dart `MultipartBody`), 3 of 3: `asyncPart`, `build`, `part`
- `org.springframework.http.codec.ServerSentEvent`, 2 of 7: `builder`, `format`
- `org.springframework.http.codec.ServerSentEventHttpMessageReader` (Dart `SseDecoder`), 7 of 7: `canRead`, `getDecoder`, `getMaxInMemorySize`, `getReadableMediaTypes`, `read`, `readMono`, `setMaxInMemorySize`
- `org.springframework.http.converter.ByteArrayHttpMessageConverter`, 6 of 6: `canWriteRepeatedly`, `getContentLength`, `readInternal`, `supports`, `supportsRepeatableWrites`, `writeInternal`
- `org.springframework.http.converter.FormHttpMessageConverter` (Dart `StreamingHttpMessageConverter`), 5 of 9: `DEFAULT_CHARSET`, `getFormContentType`, `getSupportedMediaTypes`, `serializeForm`, `setCharset`
- `org.springframework.http.converter.HttpMessageConverter`, 2 of 6: `canWriteRepeatedly`, `getSupportedMediaTypes`
- `org.springframework.http.converter.HttpMessageNotReadableException`, 1 of 1: `getHttpInputMessage`
- `org.springframework.http.converter.ResourceHttpMessageConverter` (Dart `StreamingHttpMessageConverter`), 9 of 9: `addDefaultHeaders`, `canWriteRepeatedly`, `getContentLength`, `getDefaultContentType`, `readInternal`, `supports`, `supportsRepeatableWrites`, `writeContent`, `writeInternal`
- `org.springframework.http.converter.StringHttpMessageConverter`, 10 of 10: `DEFAULT_CHARSET`, `addDefaultHeaders`, `canWriteRepeatedly`, `getAcceptedCharsets`, `getContentLength`, `readInternal`, `setWriteAcceptCharset`, `supports`, `supportsRepeatableWrites`, `writeInternal`
- `org.springframework.http.converter.json.JacksonJsonHttpMessageConverter` (Dart `JsonHttpMessageConverter`), 4 of 4: `getMediaTypesForProblemDetail`, `setJsonPrefix`, `setPrefixJson`, `writePrefix`
- `org.springframework.http.converter.multipart.MultipartHttpMessageConverter`, 12 of 16: `addSupportedMediaTypes`, `getFilename`, `getHttpEntity`, `getPartConverters`, `getSupportedMediaTypes`, `setCharset`, `setMaxDiskUsagePerPart`, `setMaxHeadersSize`, `setMaxInMemorySize`, `setMaxParts`, `setMultipartCharset`, `setSupportedMediaTypes`
- `org.springframework.http.server.RequestPath` (Dart `PathApiVersionResolver`), 4 of 4: `contextPath`, `modifyContextPath`, `parse`, `pathWithinApplication`
- `org.springframework.http.server.ServerHttpRequest`, 2 of 4: `getAsyncRequestControl`, `getLocalAddress`
- `org.springframework.http.server.reactive.ServerHttpRequest`, 5 of 8: `getId`, `getLocalAddress`, `getQueryParams`, `getSslInfo`, `mutate`
- `org.springframework.http.server.reactive.ServerHttpRequestDecorator`, 5 of 14: `getId`, `getLocalAddress`, `getNativeRequest`, `getQueryParams`, `getSslInfo`
- `org.springframework.http.server.reactive.ServerHttpResponse`, 2 of 5: `getCookies`, `setRawStatusCode`
- `org.springframework.http.server.reactive.ServerHttpResponseDecorator`, 8 of 14: `beforeCommit`, `bufferFactory`, `getCookies`, `getNativeResponse`, `setComplete`, `setRawStatusCode`, `writeAndFlushWith`, `writeWith`
- `org.springframework.web.ErrorResponse`, 10 of 13: `builder`, `create`, `getDefaultDetailMessageCode`, `getDefaultTitleMessageCode`, `getDefaultTypeMessageCode`, `getDetailMessageArguments`, `getDetailMessageCode`, `getTitleMessageCode`, `getTypeMessageCode`, `updateAndGetBody`
- `org.springframework.web.ErrorResponseException`, 7 of 10: `getDetailMessageArguments`, `getDetailMessageCode`, `getMessage`, `setDetail`, `setInstance`, `setTitle`, `setType`
- `org.springframework.web.HttpRequestMethodNotSupportedException`, 3 of 7: `getDetailMessageArguments`, `getSupportedHttpMethods`, `getSupportedMethods`
- `org.springframework.web.bind.MethodArgumentNotValidException`, 3 of 5: `getDetailMessageArguments`, `getMessage`, `getParameter`
- `org.springframework.web.bind.MissingRequestValueException`, 1 of 1: `isMissingAfterConversion`
- `org.springframework.web.bind.annotation.ControllerAdvice`, 2 of 6: `basePackageClasses`, `value`
- `org.springframework.web.bind.annotation.CookieValue`, 3 of 4: `defaultValue`, `required`, `value`
- `org.springframework.web.bind.annotation.CrossOrigin`, 1 of 9: `value`
- `org.springframework.web.bind.annotation.DeleteMapping`, 3 of 8: `name`, `params`, `value`
- `org.springframework.web.bind.annotation.ExceptionHandler`, 2 of 3: `exception`, `produces`
- `org.springframework.web.bind.annotation.GetMapping`, 3 of 8: `name`, `params`, `value`
- `org.springframework.web.bind.annotation.PatchMapping`, 3 of 8: `name`, `params`, `value`
- `org.springframework.web.bind.annotation.PathVariable`, 2 of 3: `required`, `value`
- `org.springframework.web.bind.annotation.PostMapping`, 3 of 8: `name`, `params`, `value`
- `org.springframework.web.bind.annotation.PutMapping`, 3 of 8: `name`, `params`, `value`
- `org.springframework.web.bind.annotation.RequestAttribute`, 2 of 3: `required`, `value`
- `org.springframework.web.bind.annotation.RequestBody`, 1 of 1: `required`
- `org.springframework.web.bind.annotation.RequestHeader`, 3 of 4: `defaultValue`, `required`, `value`
- `org.springframework.web.bind.annotation.RequestMapping`, 3 of 9: `name`, `params`, `value`
- `org.springframework.web.bind.annotation.RequestMethod` (Dart `HttpMethod`), 2 of 11: `asHttpMethod`, `resolve`
- `org.springframework.web.bind.annotation.RequestParam`, 3 of 4: `defaultValue`, `required`, `value`
- `org.springframework.web.bind.annotation.RequestPart`, 2 of 3: `required`, `value`
- `org.springframework.web.bind.annotation.ResponseStatus`, 1 of 3: `code`
- `org.springframework.web.bind.annotation.RestController`, 1 of 1: `value`
- `org.springframework.web.bind.annotation.RestControllerAdvice`, 2 of 6: `basePackageClasses`, `value`
- `org.springframework.web.bind.annotation.SessionAttributes`, 3 of 3: `names`, `types`, `value`
- `org.springframework.web.client.ApiVersionFormatter`, 1 of 1: `formatVersion`
- `org.springframework.web.client.ApiVersionInserter`, 1 of 6: `insertVersion`
- `org.springframework.web.client.HttpClientErrorException`, 1 of 1: `create`
- `org.springframework.web.client.HttpServerErrorException`, 1 of 1: `create`
- `org.springframework.web.client.RestClient$Builder` (Dart `HttpMessageConverter`), 22 of 22: `apiVersionInserter`, `apply`, `baseUrl`, `bufferContent`, `build`, `configureMessageConverters`, `defaultApiVersion`, `defaultCookie`, `defaultCookies`, `defaultHeader`, `defaultHeaders`, `defaultRequest`, `defaultStatusHandler`, `defaultUriVariables`, `observationConvention`, `observationRegistry`, `requestFactory`, `requestInitializer`, `requestInitializers`, `requestInterceptor`, `requestInterceptors`, `uriBuilderFactory`
- `org.springframework.web.client.RestClient$RequestBodySpec` (Dart `RequestBodySpec`), 2 of 4: `contentLength`, `hint`
- `org.springframework.web.client.RestClient$RequestHeadersSpec` (Dart `RequestHeadersSpec`), 6 of 15: `acceptCharset`, `cookies`, `exchangeForRequiredValue`, `httpRequest`, `ifModifiedSince`, `ifNoneMatch`
- `org.springframework.web.client.RestClient$RequestHeadersSpec$ExchangeFunction` (Dart `ExchangeFunction`), 1 of 1: `exchange`
- `org.springframework.web.client.RestClient$ResponseSpec` (Dart `ResponseSpec`), 2 of 6: `hint`, `requiredBody`
- `org.springframework.web.client.RestClient$ResponseSpec$ErrorHandler` (Dart `RestClientErrorHandler`), 1 of 1: `handle`
- `org.springframework.web.client.RestClientResponseException`, 5 of 7: `getResponseBodyAs`, `getResponseBodyAsByteArray`, `getResponseBodyAsString`, `getResponseHeaders`, `setBodyConvertFunction`
- `org.springframework.web.context.request.RequestContextHolder`, 4 of 4: `currentRequestAttributes`, `getRequestAttributes`, `resetRequestAttributes`, `setRequestAttributes`
- `org.springframework.web.context.request.ServletWebRequest` (Dart `ResponseWriter`), 18 of 19: `getContextPath`, `getDescription`, `getHeader`, `getHeaderNames`, `getHeaderValues`, `getHttpMethod`, `getLocale`, `getNativeRequest`, `getNativeResponse`, `getParameter`, `getParameterMap`, `getParameterNames`, `getParameterValues`, `getRemoteUser`, `getUserPrincipal`, `isNotModified`, `isSecure`, `isUserInRole`
- `org.springframework.web.context.request.async.DeferredResult` (Dart `AsyncRequestTimeoutException`), 9 of 9: `getResult`, `hasResult`, `isSetOrExpired`, `onCompletion`, `onError`, `onTimeout`, `setErrorResult`, `setResult`, `setResultHandler`
- `org.springframework.web.cors.CorsConfiguration` (Dart `AllowedOrigins`), 24 of 29: `ALL`, `addAllowedHeader`, `addAllowedMethod`, `addAllowedOrigin`, `addAllowedOriginPattern`, `addExposedHeader`, `applyPermitDefaultValues`, `checkHeaders`, `checkHttpMethod`, `combine`, `getAllowCredentials`, `getAllowPrivateNetwork`, `getAllowedHeaders`, `getAllowedMethods`, `getExposedHeaders`, `getMaxAge`, `setAllowCredentials`, `setAllowPrivateNetwork`, `setAllowedHeaders`, `setAllowedMethods`, `setExposedHeaders`, `setMaxAge`, `validateAllowCredentials`, `validateAllowPrivateNetwork`
- `org.springframework.web.cors.UrlBasedCorsConfigurationSource`, 2 of 4: `getCorsConfigurations`, `setCorsConfigurations`
- `org.springframework.web.filter.CorsFilter`, 2 of 2: `doFilterInternal`, `setCorsProcessor`
- `org.springframework.web.filter.ForwardedHeaderFilter` (Dart `ForwardedHeaderNaming`), 9 of 9: `doFilterInternal`, `doFilterNestedErrorDispatch`, `formatRequest`, `setRelativeRedirects`, `setRemoveOnly`, `setUseForwardedPrefix`, `shouldNotFilter`, `shouldNotFilterAsyncDispatch`, `shouldNotFilterErrorDispatch`
- `org.springframework.web.filter.OncePerRequestFilter`, 7 of 10: `ALREADY_FILTERED_SUFFIX`, `doFilterNestedErrorDispatch`, `getAlreadyFilteredAttributeName`, `isAsyncDispatch`, `isAsyncStarted`, `shouldNotFilterAsyncDispatch`, `shouldNotFilterErrorDispatch`
- `org.springframework.web.method.HandlerMethod`, 15 of 15: `assertTargetBean`, `createWithResolvedBean`, `createWithValidateFlags`, `formatInvokeError`, `getBean`, `getBeanType`, `getContainingClass`, `getResolvedFromHandlerMethod`, `getResponseStatus`, `getResponseStatusReason`, `getShortLogMessage`, `getValidationGroups`, `logger`, `shouldValidateArguments`, `shouldValidateReturnValue`
- `org.springframework.web.method.annotation.MethodArgumentTypeMismatchException`, 2 of 3: `getMessage`, `getParameter`
- `org.springframework.web.multipart.MultipartFile`, 2 of 9: `getInputStream`, `getResource`
- `org.springframework.web.multipart.MultipartRequest`, 5 of 6: `getFile`, `getFileMap`, `getFileNames`, `getMultiFileMap`, `getMultipartContentType`
- `org.springframework.web.multipart.MultipartResolver`, 2 of 3: `cleanupMultipart`, `resolveMultipart`
- `org.springframework.web.multipart.support.StandardServletMultipartResolver` (Dart `MultipartParser`), 5 of 5: `cleanupMultipart`, `isMultipart`, `resolveMultipart`, `setResolveLazily`, `setStrictServletCompliance`
- `org.springframework.web.server.MissingRequestValueException`, 2 of 3: `getLabel`, `getType`
- `org.springframework.web.server.ResponseStatusException`, 2 of 4: `getMessage`, `updateAndGetBody`
- `org.springframework.web.server.WebFilter`, 1 of 1: `filter`
- `org.springframework.web.server.WebFilterChain`, 1 of 1: `filter`
- `org.springframework.web.server.WebSession` (Dart `HttpSession`), 11 of 15: `changeSessionId`, `getAttributeOrDefault`, `getAttributes`, `getLastAccessTime`, `getMaxIdleTime`, `getRequiredAttribute`, `isExpired`, `isStarted`, `save`, `setMaxIdleTime`, `start`
- `org.springframework.web.server.session.InMemoryWebSessionStore` (Dart `InMemoryHttpSessionRepository`), 10 of 12: `createWebSession`, `getClock`, `getDefaultMaxIdleTime`, `getSessions`, `removeExpiredSessions`, `removeSession`, `retrieveSession`, `setClock`, `setDefaultMaxIdleTime`, `updateLastAccessTime`
- `org.springframework.web.server.session.WebSessionManager` (Dart `HttpSessionManager`), 1 of 1: `getSession`
- `org.springframework.web.server.session.WebSessionStore` (Dart `HttpSessionRepository`), 4 of 4: `createWebSession`, `removeSession`, `retrieveSession`, `updateLastAccessTime`
- `org.springframework.web.service.annotation.DeleteExchange`, 1 of 6: `value`
- `org.springframework.web.service.annotation.GetExchange`, 1 of 4: `value`
- `org.springframework.web.service.annotation.HttpExchange`, 1 of 7: `value`
- `org.springframework.web.service.annotation.PatchExchange`, 1 of 6: `value`
- `org.springframework.web.service.annotation.PostExchange`, 1 of 6: `value`
- `org.springframework.web.service.annotation.PutExchange`, 1 of 6: `value`
- `org.springframework.web.service.invoker.HttpRequestValues$Processor` (Dart `HttpRequestAttribute`), 1 of 1: `process`
- `org.springframework.web.service.invoker.HttpServiceProxyFactory` (Dart `InterfaceProxy`), 3 of 3: `builder`, `builderFor`, `createClient`
- `org.springframework.web.service.invoker.RequestAttributeArgumentResolver` (Dart `RequestAttribute`), 2 of 2: `addRequestValue`, `createNamedValueInfo`
- `org.springframework.web.service.registry.HttpServiceGroup`, 3 of 4: `DEFAULT_GROUP_NAME`, `clientType`, `httpServiceTypes`
- `org.springframework.web.service.registry.HttpServiceGroupConfigurer` (Dart `RestClientHttpServiceGroupConfigurer`), 1 of 2: `getOrder`
- `org.springframework.web.service.registry.HttpServiceGroupConfigurer$Groups` (Dart `HttpServiceGroupBuilders`), 2 of 5: `forEachGroup`, `forEachProxyFactory`
- `org.springframework.web.service.registry.HttpServiceProxyRegistry` (Dart `HttpServiceGroups`), 2 of 3: `getClient`, `getClientTypesInGroup`
- `org.springframework.web.service.registry.ImportHttpServices`, 2 of 6: `clientType`, `value`
- `org.springframework.web.service.registry.ImportHttpServices$Container` (Dart `Container`), 1 of 1: `value`
- `org.springframework.web.util.DefaultUriBuilderFactory` (Dart `UriBuilder`), 12 of 12: `builder`, `expand`, `getDefaultUriVariables`, `getEncodingMode`, `getParserType`, `hasBaseUri`, `setDefaultUriVariables`, `setEncodingMode`, `setParsePath`, `setParserType`, `shouldParsePath`, `uriString`
- `org.springframework.web.util.UriBuilder`, 5 of 17: `query`, `replaceQuery`, `replaceQueryParams`, `toUriString`, `userInfo`
- `org.springframework.web.util.UriComponentsBuilder` (Dart `UriBuilder`), 16 of 28: `buildAndExpand`, `cloneBuilder`, `encode`, `fromPath`, `fromUri`, `fromUriString`, `newInstance`, `query`, `replaceQuery`, `replaceQueryParams`, `schemeSpecificPart`, `toUriString`, `uri`, `uriComponents`, `uriVariables`, `userInfo`
- `org.springframework.web.util.UriTemplate` (Dart `UriBuilderFactory`), 3 of 4: `getVariableNames`, `match`, `matches`
- `org.springframework.web.util.pattern.PathPattern`, 5 of 9: `SPECIFICITY_COMPARATOR`, `getPatternString`, `hasPatternSyntax`, `matchAndExtract`, `matchStartOfPath`
- `org.springframework.web.util.pattern.PathPattern$PathMatchInfo` (Dart `PathMatch`), 2 of 2: `getMatrixVariables`, `getUriVariables`

### Left out

- **differs** (218)
  - `org.springframework.http.ContentDisposition$Builder` (1, proposed): ContentDisposition takes named constructor parameters.
  - `org.springframework.http.HttpCookie` (1, proposed): A request cookie; @CookieValue parameters and the cookies of ServerHttpRequest, and ResponseCookie for responses.
  - `org.springframework.http.HttpEntity` (1, proposed): A body with headers; a handler takes @RequestBody and HttpHeaders parameters and answers with ResponseEntity.
  - `org.springframework.http.HttpInputMessage` (1, proposed): The message a converter reads; a custom HttpMessageConverter reads and writes the port's own message types.
  - `org.springframework.http.HttpOutputMessage` (1, proposed): The message a converter writes; a custom HttpMessageConverter reads and writes the port's own message types.
  - `org.springframework.http.Reactive*` (2, proposed): Messages of the reactive stack.
  - `org.springframework.http.RequestEntity*` (4, proposed): RestTemplate's request object; there is no RestTemplate, RestClient builds the request (spring_web_dart README).
  - `org.springframework.http.ResponseCookie$ResponseCookieBuilder` (1, proposed): ResponseCookie takes named constructor parameters.
  - `org.springframework.http.ZeroCopyHttpOutputMessage` (1, proposed): Zero-copy file transfer of the reactive stack (Netty).
  - `org.springframework.http.client.ClientHttpRequestInitializer` (1, proposed): Initializes each request; RestClientBuilder.defaultRequest and defaultHeader, or a ClientHttpRequestInterceptor.
  - `org.springframework.http.client.reactive` (13, proposed): The reactive HTTP client connectors of WebClient; RestClient runs on an HttpTransport.
  - `org.springframework.http.client.support.BasicAuthenticationInterceptor` (1, proposed): Adds basic authentication; RestClientBuilder.defaultHeader with an Authorization value, or a ClientHttpRequestInterceptor.
  - `org.springframework.http.client.support.HttpRequestWrapper` (1, proposed): A wrapper of requests for interceptors; an interceptor changes the HttpRequest it gets.
  - `org.springframework.http.codec.AbstractJackson*` (2, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.*CodecConfigurer*` (12, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.DecoderHttpMessageReader` (1, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.EncoderHttpMessageWriter` (1, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.FormHttpMessage*` (2, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.HttpMessage*` (4, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.*CodecSupport` (4, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.ResourceHttpMessage*` (2, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.ServerSentEvent$Builder` (1, proposed): ServerSentEvent takes named constructor parameters.
  - `org.springframework.http.codec.ServerSentEventHttpMessageWriter` (1, proposed): Writes event streams for WebFlux; the web starter writes a Stream or EventStream result as server-sent events.
  - `org.springframework.http.codec.cbor` (4, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.json` (10, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.multipart.Default*` (1, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.multipart.File*` (2, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.multipart.Form*` (2, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.multipart.Multipart*` (6, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.multipart.Part` (1, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.multipart.PartEvent*` (3, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.multipart.PartHttpMessageWriter` (1, proposed): The reactive stack's multipart; the web starter parses multipart into MultipartFile (MultipartParser).
  - `org.springframework.http.codec.protobuf` (6, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.smile` (2, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.support` (1, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.codec.xml` (6, proposed): The reactive stack's codecs; the port reads and writes bodies with HttpMessageConverter.
  - `org.springframework.http.converter.Abstract*` (4, proposed): Base classes of converters; a custom converter implements HttpMessageConverter directly.
  - `org.springframework.http.converter.GenericHttpMessageConverter` (1, proposed): A converter that gets the generic target type; HttpMessageConverter gets the target's TypeInfo.
  - `org.springframework.http.converter.SmartHttpMessageConverter` (1, proposed): A converter that gets the generic target type; HttpMessageConverter gets the target's TypeInfo.
  - `org.springframework.http.server.reactive.AbstractListener*` (4, proposed): The reactive stack's server plumbing (Reactive Streams over servlet I/O).
  - `org.springframework.http.server.reactive.ChannelSendOperator` (1, proposed): The reactive stack's server plumbing (Reactive Streams over servlet I/O).
  - `org.springframework.http.server.reactive.ServerHttpRequest$Builder` (1, proposed): Changes a request; a ServerHttpRequestDecorator wraps it.
  - `org.springframework.web.ErrorResponse$Builder` (1, proposed): ErrorResponseException and ProblemDetail take named parameters.
  - `org.springframework.web.HttpRequestHandler` (1, proposed): A plain request handler bean; a HandlerMapping bean of the application's own serves such handlers, controllers and ResourceHttpRequestHandler are the built-in ones.
  - `org.springframework.web.bind.annotation.ResponseBody` (1, proposed): The results of controller methods are the response body (there are no views yet); @RestController and @RestControllerAdvice say it.
  - `org.springframework.web.bind.annotation.SessionAttribute` (1, proposed): A session attribute as a parameter; a handler reads it from request.getSession().
  - `org.springframework.web.bind.annotation.ValueConstants` (1, decided (framework/core/spring_web_dart/README.md)): The markers of no default value; the Dart parameter's nullability and default say it.
  - `org.springframework.web.bind.support.WebArgumentResolver` (1, proposed): The older SPI of argument resolvers; HandlerMethodArgumentResolver.
  - `org.springframework.web.bind.support.WebExchange*` (2, proposed): Binding of the reactive stack.
  - `org.springframework.web.client.HttpClientErrorException$*` (13, decided (framework/core/spring_web_dart/README.md)): The per-status exception classes; RestClient throws HttpClientErrorException and HttpServerErrorException, and code compares statusCode.
  - `org.springframework.web.client.HttpServerErrorException$*` (5, decided (framework/core/spring_web_dart/README.md)): The per-status exception classes; RestClient throws HttpClientErrorException and HttpServerErrorException, and code compares statusCode.
  - `org.springframework.web.context.request.*RequestAttributes` (2, proposed): The attributes of the current request; RequestContextHolder gives the current ServerHttpRequest (kept in the Zone), with its attributes.
  - `org.springframework.web.context.request.*WebRequestInterceptor` (2, proposed): Interceptors over WebRequest; HandlerInterceptor.
  - `org.springframework.web.context.request.NativeWebRequest` (1, proposed): A request independent of servlets as a handler parameter; a handler takes the ServerHttpRequest.
  - `org.springframework.web.context.request.WebRequest` (1, proposed): A request independent of servlets as a handler parameter; a handler takes the ServerHttpRequest.
  - `org.springframework.web.context.request.async.AsyncRequestNotUsableException` (1, proposed): Servlet async processing (WebAsyncManager, its interceptors, WebAsyncTask); a handler returns a Future or a Stream, and server.request-timeout bounds it.
  - `org.springframework.web.context.request.async.*AsyncWebRequest` (2, proposed): Servlet async processing (WebAsyncManager, its interceptors, WebAsyncTask); a handler returns a Future or a Stream, and server.request-timeout bounds it.
  - `org.springframework.web.context.request.async.*ProcessingInterceptor` (4, proposed): Servlet async processing (WebAsyncManager, its interceptors, WebAsyncTask); a handler returns a Future or a Stream, and server.request-timeout bounds it.
  - `org.springframework.web.context.request.async.WebAsync*` (3, proposed): Servlet async processing (WebAsyncManager, its interceptors, WebAsyncTask); a handler returns a Future or a Stream, and server.request-timeout bounds it.
  - `org.springframework.web.cors.CorsProcessor` (1, proposed): The CORS processor and its helpers; the web starter checks CORS as Spring's DefaultCorsProcessor does, with no processor to replace.
  - `org.springframework.web.cors.CorsUtils` (1, proposed): The CORS processor and its helpers; the web starter checks CORS as Spring's DefaultCorsProcessor does, with no processor to replace.
  - `org.springframework.web.cors.DefaultCorsProcessor` (1, proposed): The CORS processor and its helpers; the web starter checks CORS as Spring's DefaultCorsProcessor does, with no processor to replace.
  - `org.springframework.web.cors.PreFlightRequestHandler` (1, proposed): The CORS processor and its helpers; the web starter checks CORS as Spring's DefaultCorsProcessor does, with no processor to replace.
  - `org.springframework.web.cors.reactive` (8, proposed): CORS of the reactive stack; the web starter checks CORS (CorsConfigurationSource, @CrossOrigin).
  - `org.springframework.web.filter.reactive` (5, proposed): Filters of the reactive stack; the web starter's WebFilter beans.
  - `org.springframework.web.method.HandlerTypePredicate*` (2, decided (framework/starters/spring_boot_starter_web/README.md)): The controllers an advice applies to; @ControllerAdvice.of(basePackages, annotations) with library URI prefixes.
  - `org.springframework.web.server.ContentTooLargeException` (1, proposed): The reactive stack's 413; PayloadTooLargeException.
  - `org.springframework.web.server.MethodNotAllowedException` (1, proposed): WebFlux's response status exceptions; the web starter has Web MVC's (HttpRequestMethodNotSupportedException, HttpMediaTypeNotAcceptableException, ...).
  - `org.springframework.web.server.NotAcceptableStatusException` (1, proposed): WebFlux's response status exceptions; the web starter has Web MVC's (HttpRequestMethodNotSupportedException, HttpMediaTypeNotAcceptableException, ...).
  - `org.springframework.web.server.ServerErrorException` (1, proposed): WebFlux's response status exceptions; the web starter has Web MVC's (HttpRequestMethodNotSupportedException, HttpMediaTypeNotAcceptableException, ...).
  - `org.springframework.web.server.ServerWebExchange*` (3, proposed): WebFlux's exchange; the port's filters and handlers take a ServerHttpRequest and a ServerHttpResponse.
  - `org.springframework.web.server.ServerWebInputException` (1, proposed): WebFlux's response status exceptions; the web starter has Web MVC's (HttpRequestMethodNotSupportedException, HttpMediaTypeNotAcceptableException, ...).
  - `org.springframework.web.server.UnsatisfiedRequestParameterException` (1, proposed): WebFlux's response status exceptions; the web starter has Web MVC's (HttpRequestMethodNotSupportedException, HttpMediaTypeNotAcceptableException, ...).
  - `org.springframework.web.server.UnsupportedMediaTypeStatusException` (1, proposed): WebFlux's response status exceptions; the web starter has Web MVC's (HttpRequestMethodNotSupportedException, HttpMediaTypeNotAcceptableException, ...).
  - `org.springframework.web.server.WebExceptionHandler` (1, proposed): WebFlux's exception handler; @ExceptionHandler methods and HandlerExceptionResolver beans.
  - `org.springframework.web.server.WebHandler` (1, proposed): WebFlux's handler; the web starter's dispatcher (DispatcherHandler).
  - `org.springframework.web.server.adapter` (6, proposed): The reactive stack's server adapters; the web starter's dispatcher.
  - `org.springframework.web.server.handler` (5, proposed): The reactive stack's handler chain; the web starter's dispatcher.
  - `org.springframework.web.server.i18n` (3, proposed): Locale resolution of the reactive stack.
  - `org.springframework.web.service.invoker.HttpServiceArgumentResolver` (1, proposed): Custom arguments of HTTP service methods; an annotation implementing HttpRequestAttribute adds a parameter to the request (written at build time).
  - `org.springframework.web.service.invoker.Reactive*` (2, proposed): Requests of the reactive HTTP service clients (WebClient).
  - `org.springframework.web.service.invoker.Reactor*` (2, proposed): Adapters of the reactive HTTP service clients (WebClient).
  - `org.springframework.web.service.registry.HttpServiceGroup$ClientType` (1, proposed): The client of a group (RestClient or WebClient); RestClient is the one client.
  - `org.springframework.web.service.registry.HttpServiceGroupConfigurer$*Callback` (4, proposed): The callbacks of a group configurer; RestClientHttpServiceGroupConfigurer.of takes Dart functions.
  - `org.springframework.web.util.DefaultUriBuilderFactory$EncodingMode` (1, decided (framework/core/spring_web_dart/README.md)): UriBuilderFactory is one class (a base URL and default variables), with the TEMPLATE_AND_VALUES encoding.
  - `org.springframework.web.util.HtmlUtils` (1, proposed): HTML escaping; dart:convert's HtmlEscape.
  - `org.springframework.web.util.JavaScriptUtils` (1, proposed): JavaScript escaping; dart:convert's jsonEncode.
  - `org.springframework.web.util.UriComponents` (1, proposed): A built URI; UriBuilder builds a Dart Uri, which has its parts.
  - `org.springframework.web.util.UriUtils` (1, proposed): URI encoding; Dart's Uri.encodeComponent and Uri.decodeComponent.
- **internal** (83)
  - `org.springframework.http.HttpLogging` (1, proposed): The logger of the HTTP classes; SpringLog.
  - `org.springframework.http.HttpMessage` (1, proposed): The base of HTTP messages; HttpRequest, HttpResponse, ServerHttpRequest and ServerHttpResponse have their headers.
  - `org.springframework.http.HttpRange` (1, proposed): A parsed Range header; the web starter parses one range itself.
  - `org.springframework.http.ResponseCookie$Parser` (1, proposed): Parses Set-Cookie headers; the port's clients read cookies themselves.
  - `org.springframework.http.client.Abstract*` (4, proposed): Base classes of client requests and request factories; the port's transports implement HttpTransport.
  - `org.springframework.http.client.BufferingClientHttpRequestFactory` (1, proposed): Buffers response bodies to read them twice; an HttpResponse holds its body (StreamedHttpResponse streams it).
  - `org.springframework.http.client.InterceptingClientHttpRequestFactory` (1, proposed): Runs the interceptors; RestClient runs its ClientHttpRequestInterceptors itself.
  - `org.springframework.http.client.MultipartBodyBuilder$PartBuilder` (1, proposed): The builder of one part; MultipartBody takes its parts with named parameters.
  - `org.springframework.http.converter.HttpMessageConversionException` (1, proposed): The base of conversion failures; HttpMessageNotReadableException.
  - `org.springframework.http.converter.HttpMessageNotWritableException` (1, proposed): A body no converter could write; the client and the web starter fail with their own errors.
  - `org.springframework.http.converter.ResourceRegionHttpMessageConverter` (1, proposed): Writes byte ranges of a resource; the web starter serves one range itself.
  - `org.springframework.http.converter.json.AbstractJsonHttpMessageConverter` (1, proposed): The base of JSON converters; JsonHttpMessageConverter.
  - `org.springframework.http.converter.json.ProblemDetailJackson*` (2, proposed): Jackson mixins of ProblemDetail; ProblemDetail writes its own JSON.
  - `org.springframework.http.converter.multipart.FilePart` (1, proposed): Parts of a multipart body read by the client; MultipartPart and MultipartFile.
  - `org.springframework.http.converter.multipart.FormFieldPart` (1, proposed): Parts of a multipart body read by the client; MultipartPart and MultipartFile.
  - `org.springframework.http.converter.multipart.Part` (1, proposed): Parts of a multipart body read by the client; MultipartPart and MultipartFile.
  - `org.springframework.http.server.DelegatingServerHttpResponse` (1, proposed): A wrapper of responses; ServerHttpResponseDecorator.
  - `org.springframework.http.server.PathContainer*` (5, proposed): A parsed path for PathPattern; PathPattern matches the path text.
  - `org.springframework.http.server.reactive.AbstractServerHttp*` (2, proposed): Base classes of server requests and responses; the web starter's request and response over dart:io.
  - `org.springframework.http.server.reactive.ContextPathCompositeHandler` (1, proposed): Handlers per context path; server.context-path.
  - `org.springframework.http.server.reactive.HttpHandlerDecoratorFactory` (1, proposed): Decorates the HttpHandler; WebFilter beans wrap the handling.
  - `org.springframework.http.server.reactive.HttpHeadResponseDecorator` (1, proposed): Answers HEAD without a body; the web starter answers HEAD itself.
  - `org.springframework.web.HttpMediaTypeException` (1, proposed): The base of the media type exceptions; HttpMediaTypeNotAcceptableException and HttpMediaTypeNotSupportedException.
  - `org.springframework.web.HttpSessionRequiredException` (1, proposed): A handler that needs a session; request.getSession() creates or finds one.
  - `org.springframework.web.accept.ApiVersionHolder` (1, proposed): The version of the current request, kept as a request attribute; the version routing keeps it with the request.
  - `org.springframework.web.bind.MissingPathVariableException` (1, proposed): Missing request values; MissingRequestValueException names the missing path variable, cookie, header or parameter.
  - `org.springframework.web.bind.MissingRequestCookieException` (1, proposed): Missing request values; MissingRequestValueException names the missing path variable, cookie, header or parameter.
  - `org.springframework.web.bind.MissingRequestHeaderException` (1, proposed): Missing request values; MissingRequestValueException names the missing path variable, cookie, header or parameter.
  - `org.springframework.web.bind.MissingServletRequestParameterException` (1, proposed): Missing request values; MissingRequestValueException names the missing path variable, cookie, header or parameter.
  - `org.springframework.web.bind.ServletRequestBindingException` (1, proposed): The base of request binding exceptions; MissingRequestValueException.
  - `org.springframework.web.bind.UnsatisfiedServletRequestParameterException` (1, proposed): A params condition that does not match; the mapping does not apply and the request ends in 404 or 400.
  - `org.springframework.web.bind.support.SpringWebConstraintValidatorFactory` (1, proposed): Creates constraint validators of the web context as beans; the port's constraints validate themselves.
  - `org.springframework.web.client.RestClient$RequestHeadersSpec$RequiredValueExchangeFunction` (1, proposed): The exchange function of exchangeForRequiredValue; exchange takes a Dart function.
  - `org.springframework.web.client.UnknownContentTypeException` (1, proposed): A response of a content type no converter reads; RestClientException carries the failure.
  - `org.springframework.web.client.support.RestClientHttpServiceGroupAdapter` (1, proposed): Adapts RestClient to the HTTP service groups; the restclient starter configures the groups' RestClients.
  - `org.springframework.web.context.request.async.DeferredResult$DeferredResultHandler` (1, proposed): The handler of a DeferredResult's value; the web starter awaits it.
  - `org.springframework.web.filter.PreFlightRequestFilter` (1, proposed): Answers CORS pre-flights; the web starter's router answers them.
  - `org.springframework.web.filter.RequestContextFilter` (1, proposed): Exposes the current request; the dispatcher sets RequestContextHolder for each request.
  - `org.springframework.web.method.ControllerAdviceBean` (1, proposed): An advice bean with its selection; the web starter keeps the @ControllerAdvice beans in @Order.
  - `org.springframework.web.method.annotation.*MethodArgumentResolver` (7, proposed): The argument resolvers of the mapping annotations; the generator and RequestMappingHandlerMapping bind the parameters.
  - `org.springframework.web.method.annotation.*MethodArgumentResolver$*` (1, proposed): The argument resolvers of the mapping annotations; the generator and RequestMappingHandlerMapping bind the parameters.
  - `org.springframework.web.method.annotation.AbstractWebArgumentResolverAdapter` (1, proposed): The argument resolvers of the mapping annotations; the generator and RequestMappingHandlerMapping bind the parameters.
  - `org.springframework.web.method.annotation.ExceptionHandler*` (2, proposed): Finds @ExceptionHandler methods; the generator lists them and the web starter matches them.
  - `org.springframework.web.method.annotation.MethodArgumentConversionNotSupportedException` (1, proposed): A parameter no converter fills; the startup checks report it and MethodArgumentTypeMismatchException covers a bad value.
  - `org.springframework.web.method.annotation.ProblemDetailExceptionHandler` (1, proposed): Answers exceptions with ProblemDetail; the web starter's errors are ProblemDetail.
  - `org.springframework.web.method.support.HandlerMethodArgumentResolverComposite` (1, proposed): The invocation of controller methods and the argument resolver chain; the generated invoker and RequestMappingHandlerMapping.
  - `org.springframework.web.method.support.InvocableHandlerMethod` (1, proposed): The invocation of controller methods and the argument resolver chain; the generated invoker and RequestMappingHandlerMapping.
  - `org.springframework.web.multipart.support.MissingServletRequestPartException` (1, proposed): A missing part; MissingRequestValueException with a 400.
  - `org.springframework.web.multipart.support.MultipartResolutionDelegate` (1, proposed): Resolves multipart parameters; the generator and the web starter bind MultipartFile parameters.
  - `org.springframework.web.server.session.*WebSessionIdResolver` (2, proposed): The session id travels in the session cookie (server.session.cookie.*).
  - `org.springframework.web.server.session.DefaultWebSessionManager` (1, proposed): The implementation of the session manager; HttpSessionManager.
  - `org.springframework.web.service.registry.HttpServiceGroupAdapter` (1, proposed): Adapts a client type to the groups; RestClient is the one client.
  - `org.springframework.web.util.BindErrorUtils` (1, proposed): Error messages of binding results for views and exceptions.
  - `org.springframework.web.util.DisconnectedClientHelper` (1, proposed): Recognises a client that went away; the web starter does.
  - `org.springframework.web.util.ForwardedHeaderUtils*` (2, proposed): Reads the forwarded headers; ForwardedHeaderFilter.
  - `org.springframework.web.util.InvalidUrlException` (1, proposed): A URL the parser refuses; Uri.parse throws a FormatException.
  - `org.springframework.web.util.SseUtils` (1, proposed): Helpers of server-sent events; SseDecoder and the web starter's event writer.
  - `org.springframework.web.util.UriComponents$UriTemplateVariables` (1, proposed): The variables of a URI template; UriTemplate takes a list, a map or a value.
  - `org.springframework.web.util.UriComponentsBuilder$ParserType` (1, proposed): The URI parser kind (RFC or WhatWG); Dart's Uri.parse.
  - `org.springframework.web.util.UriTemplateHandler` (1, proposed): Expands URI templates for clients; UriBuilderFactory.
  - `org.springframework.web.util.pattern.PathPattern$PathRemainingMatchInfo` (1, proposed): The rest of a path after a pattern prefix; PathPattern matches whole paths.
  - `org.springframework.web.util.pattern.PathPatternParser` (1, proposed): The parser of path patterns; PathPattern parses its text.
  - `org.springframework.web.util.pattern.PathPatternRouteMatcher` (1, proposed): Destination matching of the messaging handlers (STOMP, RSocket).
  - `org.springframework.web.util.pattern.PatternParseException*` (2, proposed): A malformed path pattern; the startup checks report it.
- **jvm** (139)
  - `org.springframework.http.MediaTypeEditor` (1, proposed): A java.beans property editor.
  - `org.springframework.http.client.HttpComponentsClientHttpRequestFactory` (1, proposed): Apache HttpComponents, a Java HTTP client; the port's transports are IoHttpTransport and FetchHttpTransport.
  - `org.springframework.http.client.JettyClientHttpRequestFactory` (1, proposed): Jetty's HTTP client; the port's transports are IoHttpTransport and FetchHttpTransport.
  - `org.springframework.http.client.OutputStreamPublisher$*` (2, proposed): A reactive publisher over a java.io.OutputStream.
  - `org.springframework.http.client.Reactor*` (2, proposed): Reactor Netty's HTTP client; the port's transports are IoHttpTransport and FetchHttpTransport.
  - `org.springframework.http.client.SimpleClientHttpRequestFactory` (1, proposed): java.net.HttpURLConnection; the port's transports are IoHttpTransport and FetchHttpTransport.
  - `org.springframework.http.client.support.ProxyFactoryBean` (1, proposed): A java.net.Proxy.
  - `org.springframework.http.*KotlinSerialization*` (17, proposed): Kotlin serialization.
  - `org.springframework.http.converter.BufferedImageHttpMessageConverter` (1, proposed): java.awt images.
  - `org.springframework.http.converter.cbor` (2, proposed): Jackson's CBOR format and Kotlin serialization, Java libraries.
  - `org.springframework.http.converter.feed` (3, proposed): ROME, a Java library of RSS and Atom feeds.
  - `org.springframework.http.converter.json.Gson*` (3, proposed): Gson, another Java JSON library.
  - `org.springframework.http.converter.json.JsonbHttpMessageConverter` (1, proposed): JSON-B, another Java JSON API.
  - `org.springframework.http.converter.smile` (2, proposed): Jackson's Smile format, a Java library.
  - `org.springframework.http.converter.xml` (8, proposed): XML through JAXB, Jackson XML and javax.xml.transform, Java libraries.
  - `org.springframework.http.converter.yaml` (2, proposed): Jackson's YAML format, a Java library.
  - `org.springframework.http.server.ServerHttpAsyncRequestControl` (1, proposed): Servlet async processing; handlers return a Future or a Stream.
  - `org.springframework.http.server.Servlet*` (3, proposed): Requests and responses over the servlet API; the port's server is dart:io.
  - `org.springframework.http.server.reactive.*HttpHandlerAdapter` (4, proposed): Adapters of Reactor Netty, Jetty, Tomcat and servlet containers; the port serves with dart:io (IoWebServer).
  - `org.springframework.http.support` (4, proposed): Header adapters of Java HTTP libraries (HttpComponents, Jetty, Netty) and Jackson's handler instantiator.
  - `org.springframework.web.SpringServletContainerInitializer` (1, proposed): Servlet container bootstrap.
  - `org.springframework.web.WebApplicationInitializer` (1, proposed): Servlet container bootstrap.
  - `org.springframework.web.bind.ServletRequest*` (4, proposed): Binding and helpers over a servlet request.
  - `org.springframework.web.*Kt` (4, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.web.context.A*` (1, proposed): Web application contexts bound to a ServletContext; the port's server is dart:io, not a servlet container.
  - `org.springframework.web.context.C*` (5, proposed): Web application contexts bound to a ServletContext; the port's server is dart:io, not a servlet container.
  - `org.springframework.web.context.S*` (2, proposed): Web application contexts bound to a ServletContext; the port's server is dart:io, not a servlet container.
  - `org.springframework.web.context.W*` (1, proposed): Web application contexts bound to a ServletContext; the port's server is dart:io, not a servlet container.
  - `org.springframework.web.context.request.DestructionCallbackBindingListener` (1, proposed): A servlet session binding listener.
  - `org.springframework.web.context.request.Faces*` (2, proposed): JavaServer Faces.
  - `org.springframework.web.context.request.RequestAttributesThreadLocalAccessor` (1, proposed): Micrometer context propagation of thread-locals.
  - `org.springframework.web.context.request.RequestContextListener` (1, proposed): A servlet listener.
  - `org.springframework.web.context.request.ServletRequestAttributes` (1, proposed): Request attributes over the servlet API.
  - `org.springframework.web.context.support` (22, proposed): Servlet web application contexts and their resources, scopes and property sources; the port's server is dart:io.
  - `org.springframework.web.filter.CharacterEncodingFilter` (1, proposed): The servlet request's character encoding; a body is read as the charset of its Content-Type, UTF-8 by default.
  - `org.springframework.web.filter.CompositeFilter` (1, proposed): Servlet filters and their bean wrappers; WebFilter beans run in @Order.
  - `org.springframework.web.filter.DelegatingFilterProxy` (1, proposed): Servlet filters and their bean wrappers; WebFilter beans run in @Order.
  - `org.springframework.web.filter.GenericFilterBean` (1, proposed): Servlet filters and their bean wrappers; WebFilter beans run in @Order.
  - `org.springframework.web.filter.ServletRequestPathFilter` (1, proposed): The parsed path of a servlet request.
  - `org.springframework.web.jsf` (6, proposed): JavaServer Faces.
  - `org.springframework.web.multipart.MultipartHttpServletRequest` (1, proposed): A servlet multipart request; MultipartRequest and MultipartFile.
  - `org.springframework.web.multipart.support.*MultipartHttpServletRequest` (3, proposed): Multipart over the servlet API (Part, servlet requests, filters and editors); the web starter parses multipart itself.
  - `org.springframework.web.multipart.support.*MultipartFileEditor` (2, proposed): Multipart over the servlet API (Part, servlet requests, filters and editors); the web starter parses multipart itself.
  - `org.springframework.web.multipart.support.MultipartFilter` (1, proposed): Multipart over the servlet API (Part, servlet requests, filters and editors); the web starter parses multipart itself.
  - `org.springframework.web.multipart.support.RequestPartServletServerHttpRequest` (1, proposed): Multipart over the servlet API (Part, servlet requests, filters and editors); the web starter parses multipart itself.
  - `org.springframework.web.multipart.support.StandardServletPartUtils` (1, proposed): Multipart over the servlet API (Part, servlet requests, filters and editors); the web starter parses multipart itself.
  - `org.springframework.web.server.CoWeb*` (4, proposed): Kotlin coroutines.
  - `org.springframework.web.util.HttpSessionMutexListener` (1, proposed): Servlet listeners and helpers.
  - `org.springframework.web.util.IntrospectorCleanupListener` (1, proposed): Servlet listeners and helpers.
  - `org.springframework.web.util.ServletContextPropertyUtils` (1, proposed): Servlet listeners and helpers.
  - `org.springframework.web.util.ServletRequestPathUtils` (1, proposed): Servlet listeners and helpers.
  - `org.springframework.web.util.TagUtils` (1, proposed): JSP tag helpers.
  - `org.springframework.web.util.UrlPathHelper` (1, proposed): The lookup path of a servlet request.
  - `org.springframework.web.util.WebAppRootListener` (1, proposed): Servlet listeners and helpers.
  - `org.springframework.web.util.WebUtils` (1, proposed): Servlet listeners and helpers.
- **integration** (3)
  - `org.springframework.http.converter.protobuf` (3, proposed): Protocol Buffers through Google's Java library; the port has no protobuf converter.
- **generator** (24)
  - `org.springframework.web.client.support.RestClientAdapter` (1, proposed): Adapts RestClient to the runtime HTTP service proxies; the generated clients call RestClient.
  - `org.springframework.web.service.invoker.AbstractNamedValueArgumentResolver*` (2, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.AbstractReactorHttpExchangeAdapter` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.CookieValueArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.HttpExchangeAdapter*` (2, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.HttpMethodArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.HttpRequestValues` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.HttpRequestValues$Builder` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.HttpRequestValues$Metadata` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.HttpServiceProxyFactory$*` (2, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.PathVariableArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.RequestBodyArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.RequestHeaderArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.RequestParamArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.RequestPartArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.UriBuilderFactoryArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.invoker.UrlArgumentResolver` (1, proposed): The runtime proxies of HTTP service interfaces and their argument resolvers; the generator writes the clients at build time over RestClient.
  - `org.springframework.web.service.registry.AbstractHttpServiceRegistrar*` (3, proposed): Registers HTTP service groups at run time; the generator reads @ImportHttpServices at build time.
  - `org.springframework.web.service.registry.HttpServiceProxyRegistryFactoryBean` (1, proposed): Creates the HTTP service proxies at run time; the generator writes the clients at build time.

## spring-webmvc

### Gap `org.springframework.web.servlet.ErrorResponseViewResolver`, planned in roadmap/spring_boot_starter_web.md: Views, models and flash attributes of server-rendered pages (the roadmap's MVC views, to investigate). (1)

- `org.springframework.web.servlet`: `ErrorResponseViewResolver`

### Gap `org.springframework.web.servlet.FlashMap*`, planned in roadmap/spring_boot_starter_web.md: Views, models and flash attributes of server-rendered pages (the roadmap's MVC views, to investigate). (2)

- `org.springframework.web.servlet`: `FlashMap`, `FlashMapManager`

### Gap `org.springframework.web.servlet.Locale*Resolver`, planned in unplanned: Locale resolvers (Accept-Language, a cookie, the session), with the per-request locale. (2)

- `org.springframework.web.servlet`: `LocaleContextResolver`, `LocaleResolver`

### Gap `org.springframework.web.servlet.ModelAndView*`, planned in roadmap/spring_boot_starter_web.md: Views, models and flash attributes of server-rendered pages (the roadmap's MVC views, to investigate). (2)

- `org.springframework.web.servlet`: `ModelAndView`, `ModelAndViewDefiningException`

### Gap `org.springframework.web.servlet.RequestToViewNameTranslator`, planned in roadmap/spring_boot_starter_web.md: Views, models and flash attributes of server-rendered pages (the roadmap's MVC views, to investigate). (1)

- `org.springframework.web.servlet`: `RequestToViewNameTranslator`

### Gap `org.springframework.web.servlet.SmartView`, planned in roadmap/spring_boot_starter_web.md: Views, models and flash attributes of server-rendered pages (the roadmap's MVC views, to investigate). (1)

- `org.springframework.web.servlet`: `SmartView`

### Gap `org.springframework.web.servlet.View*`, planned in roadmap/spring_boot_starter_web.md: Views, models and flash attributes of server-rendered pages (the roadmap's MVC views, to investigate). (2)

- `org.springframework.web.servlet`: `View`, `ViewResolver`

### Gap `org.springframework.web.servlet.config.annotation.ContentNegotiationConfigurer`, planned in unplanned: Configurable content negotiation (a format parameter, a fixed type, path extensions); the web starter reads the Accept header. (1)

- `org.springframework.web.servlet.config.annotation`: `ContentNegotiationConfigurer`

### Gap `org.springframework.web.servlet.config.annotation.PathMatchConfigurer`, planned in unplanned: Path matching options of WebMvcConfigurer (path prefixes per controller type, the pattern parser). (1)

- `org.springframework.web.servlet.config.annotation`: `PathMatchConfigurer`

### Gap `org.springframework.web.servlet.config.annotation.*`, planned in roadmap/spring_boot_starter_web.md: View controllers and view resolvers of server-rendered pages (the roadmap's MVC views, to investigate). (5)

- `org.springframework.web.servlet.config.annotation`: `RedirectViewControllerRegistration`, `UrlBasedViewResolverRegistration`, `ViewControllerRegistration`, `ViewControllerRegistry`, `ViewResolverRegistry`

### Gap `org.springframework.web.servlet.config.annotation.ResourceChainRegistration`, planned in unplanned: The resource chain (resolvers, transformers, version strategies, webjars); the web README says the static resources do not support it. (1)

- `org.springframework.web.servlet.config.annotation`: `ResourceChainRegistration`

### Gap `org.springframework.web.servlet.function`, planned in unplanned: Functional endpoints (RouterFunction, HandlerFunction, ServerRequest, ServerResponse, RequestPredicates). (26)

- `org.springframework.web.servlet.function`: `AsyncServerResponse`, `ChangePathPatternParserVisitor.Target`, `EntityResponse`, `EntityResponse.Builder`, `HandlerFilterFunction`, `HandlerFunction`, `RenderingResponse`, `RenderingResponse.Builder`, `RequestPredicate`, `RequestPredicates`, `RequestPredicates.RequestModifyingPredicate.Result`, `RequestPredicates.Visitor`, `RouterFunction`, `RouterFunctions`, `RouterFunctions.Builder`, `RouterFunctions.Visitor`, `ServerRequest`, `ServerRequest.Builder`, `ServerRequest.Headers`, `ServerResponse`, `ServerResponse.BodyBuilder`, `ServerResponse.Context`, `ServerResponse.HeadersBuilder`, `ServerResponse.HeadersBuilder.WriteFunction`, `ServerResponse.SseBuilder`, `ServerResponse.StreamBuilder`

### Gap `org.springframework.web.servlet.function.support.*`, planned in unplanned: Functional endpoints (RouterFunction, HandlerFunction, ServerRequest, ServerResponse, RequestPredicates). (2)

- `org.springframework.web.servlet.function.support`: `HandlerFunctionAdapter`, `RouterFunctionMapping`

### Gap `org.springframework.web.servlet.handler.ConversionServiceExposingInterceptor`, planned in roadmap/spring_boot_starter_web.md: Exposes the ConversionService to views (the roadmap's MVC views). (1)

- `org.springframework.web.servlet.handler`: `ConversionServiceExposingInterceptor`

### Gap `org.springframework.web.servlet.handler.HandlerMethodMappingNamingStrategy`, planned in unplanned: Links to controller methods (MvcUriComponentsBuilder) and their mapping names. (1)

- `org.springframework.web.servlet.handler`: `HandlerMethodMappingNamingStrategy`

### Gap `org.springframework.web.servlet.handler.SimpleMappingExceptionResolver`, planned in roadmap/spring_boot_starter_web.md: Exceptions mapped to error views (part of the roadmap's MVC views). (1)

- `org.springframework.web.servlet.handler`: `SimpleMappingExceptionResolver`

### Gap `org.springframework.web.servlet.i18n`, planned in unplanned: Locale resolvers and the locale change interceptor (Accept-Language, a cookie, the session), with the per-request locale. (7)

- `org.springframework.web.servlet.i18n`: `AbstractLocaleContextResolver`, `AbstractLocaleResolver`, `AcceptHeaderLocaleResolver`, `CookieLocaleResolver`, `FixedLocaleResolver`, `LocaleChangeInterceptor`, `SessionLocaleResolver`

### Gap `org.springframework.web.servlet.mvc.*ViewController`, planned in roadmap/spring_boot_starter_web.md: Controllers that render a view (the roadmap's MVC views, to investigate). (3)

- `org.springframework.web.servlet.mvc`: `AbstractUrlViewController`, `ParameterizableViewController`, `UrlFilenameViewController`

### Gap `org.springframework.web.servlet.mvc.WebContentInterceptor`, planned in unplanned: Cache-Control headers per path pattern for controllers (WebContentInterceptor). (1)

- `org.springframework.web.servlet.mvc`: `WebContentInterceptor`

### Gap `org.springframework.web.servlet.mvc.annotation.ModelAndViewResolver`, planned in roadmap/spring_boot_starter_web.md: Resolves results into a model and view (part of the roadmap's MVC views). (1)

- `org.springframework.web.servlet.mvc.annotation`: `ModelAndViewResolver`

### Gap `org.springframework.web.servlet.mvc.method.annotation.*BodyAdvice*`, planned in unplanned: Advice around reading request bodies and writing response bodies (RequestBodyAdvice, ResponseBodyAdvice, @JsonView). (7)

- `org.springframework.web.servlet.mvc.method.annotation`: `AbstractMappingJacksonResponseBodyAdvice`, `ContextClassRequestBodyAdvice`, `JsonViewRequestBodyAdvice`, `JsonViewResponseBodyAdvice`, `RequestBodyAdvice`, `RequestBodyAdviceAdapter`, `ResponseBodyAdvice`

### Gap `org.springframework.web.servlet.mvc.method.annotation.Matrix*`, planned in unplanned: @MatrixVariable, values in path segments (;name=value). (2)

- `org.springframework.web.servlet.mvc.method.annotation`: `MatrixVariableMapMethodArgumentResolver`, `MatrixVariableMethodArgumentResolver`

### Gap `org.springframework.web.servlet.mvc.method.annotation.ModelAndView*`, planned in roadmap/spring_boot_starter_web.md: ModelAndView results (the roadmap's MVC views). (2)

- `org.springframework.web.servlet.mvc.method.annotation`: `ModelAndViewMethodReturnValueHandler`, `ModelAndViewResolverMethodReturnValueHandler`

### Gap `org.springframework.web.servlet.mvc.method.annotation.MvcUriComponentsBuilder*`, planned in unplanned: Links to controller methods (MvcUriComponentsBuilder). (3)

- `org.springframework.web.servlet.mvc.method.annotation`: `MvcUriComponentsBuilder`, `MvcUriComponentsBuilder.MethodArgumentBuilder`, `MvcUriComponentsBuilder.MethodInvocationInfo`

### Gap `org.springframework.web.servlet.mvc.method.annotation.RedirectAttributes*`, planned in roadmap/spring_boot_starter_web.md: Redirect and flash attributes of server-rendered pages (the roadmap's MVC views). (1)

- `org.springframework.web.servlet.mvc.method.annotation`: `RedirectAttributesMethodArgumentResolver`

### Gap `org.springframework.web.servlet.mvc.method.annotation.ResponseBodyEmitter*`, planned in roadmap/spring_boot_starter_web.md: ResponseBodyEmitter, streamed results of other formats (the roadmap's Streaming section). (3)

- `org.springframework.web.servlet.mvc.method.annotation`: `ResponseBodyEmitter`, `ResponseBodyEmitter.DataWithMediaType`, `ResponseBodyEmitterReturnValueHandler`

### Gap `org.springframework.web.servlet.mvc.method.annotation.*ModelAttribute*`, planned in roadmap/spring_boot_starter_web.md: @ModelAttribute binding (the roadmap's form binding). (1)

- `org.springframework.web.servlet.mvc.method.annotation`: `ServletModelAttributeMethodProcessor`

### Gap `org.springframework.web.servlet.mvc.method.annotation.*DataBinderFactory`, planned in roadmap/spring_boot_starter_web.md: The data binder of form binding (the roadmap's @ModelAttribute). (1)

- `org.springframework.web.servlet.mvc.method.annotation`: `ServletRequestDataBinderFactory`

### Gap `org.springframework.web.servlet.mvc.method.annotation.View*`, planned in roadmap/spring_boot_starter_web.md: View results (the roadmap's MVC views). (2)

- `org.springframework.web.servlet.mvc.method.annotation`: `ViewMethodReturnValueHandler`, `ViewNameMethodReturnValueHandler`

### Gap `org.springframework.web.servlet.mvc.support.*`, planned in roadmap/spring_boot_starter_web.md: Redirect and flash attributes of server-rendered pages (the roadmap's MVC views). (2)

- `org.springframework.web.servlet.mvc.support`: `RedirectAttributes`, `RedirectAttributesModelMap`

### Gap `org.springframework.web.servlet.resource`, planned in unplanned: The resource chain (resolvers, transformers, version strategies, webjars); the web README says the static resources do not support it. (23)

- `org.springframework.web.servlet.resource`: `AbstractResourceResolver`, `AbstractVersionStrategy`, `AbstractVersionStrategy.FileNameVersionPathStrategy`, `AbstractVersionStrategy.PrefixVersionPathStrategy`, `CachingResourceResolver`, `CachingResourceTransformer`, `ContentVersionStrategy`, `CssLinkResourceTransformer`, `FixedVersionStrategy`, `HttpResource`, `LiteWebJarsResourceResolver`, `ResourceResolver`, `ResourceResolverChain`, `ResourceTransformer`, `ResourceTransformerChain`, `ResourceTransformerSupport`, `ResourceUrlEncodingFilter`, `ResourceUrlProvider`, `ResourceUrlProviderExposingInterceptor`, `TransformedResource`, `VersionPathStrategy`, `VersionResourceResolver`, `VersionStrategy`

### Gap `org.springframework.web.servlet.support.*`, planned in roadmap/spring_boot_starter_web.md: Request context, flash maps and binding status for server-rendered pages (the roadmap's MVC views). (6)

- `org.springframework.web.servlet.support`: `AbstractFlashMapManager`, `BindStatus`, `RequestContext`, `RequestContextUtils`, `RequestDataValueProcessor`, `SessionFlashMapManager`

### Gap `org.springframework.web.servlet.support.ServletUriComponentsBuilder`, planned in unplanned: URIs built from the current request (fromCurrentRequest, fromCurrentContextPath). (1)

- `org.springframework.web.servlet.support`: `ServletUriComponentsBuilder`

### Gap `org.springframework.web.servlet.view`, planned in roadmap/spring_boot_starter_web.md: Views and view resolvers of server-rendered pages (the roadmap's MVC views, to investigate). (16)

- `org.springframework.web.servlet.view`: `AbstractCachingViewResolver`, `AbstractCachingViewResolver.CacheFilter`, `AbstractJacksonView`, `AbstractTemplateView`, `AbstractTemplateViewResolver`, `AbstractUrlBasedView`, `AbstractView`, `BeanNameViewResolver`, `ContentNegotiatingViewResolver`, `DefaultRequestToViewNameTranslator`, `FragmentsRendering`, `FragmentsRendering.Builder`, `RedirectView`, `UrlBasedViewResolver`, `ViewResolverComposite`
- `org.springframework.web.servlet.view.json`: `JacksonJsonView`

### Found types with members missing (20)

- `org.springframework.web.servlet.DispatcherServlet` (Dart `HttpSecrets`), 40 of 40: `EXCEPTION_ATTRIBUTE`, `FLASH_MAP_MANAGER_ATTRIBUTE`, `FLASH_MAP_MANAGER_BEAN_NAME`, `HANDLER_ADAPTER_BEAN_NAME`, `HANDLER_EXCEPTION_RESOLVER_BEAN_NAME`, `HANDLER_MAPPING_BEAN_NAME`, `INPUT_FLASH_MAP_ATTRIBUTE`, `LOCALE_RESOLVER_ATTRIBUTE`, `LOCALE_RESOLVER_BEAN_NAME`, `MULTIPART_RESOLVER_BEAN_NAME`, `OUTPUT_FLASH_MAP_ATTRIBUTE`, `PAGE_NOT_FOUND_LOG_CATEGORY`, `REQUEST_TO_VIEW_NAME_TRANSLATOR_BEAN_NAME`, `VIEW_RESOLVER_BEAN_NAME`, `WEB_APPLICATION_CONTEXT_ATTRIBUTE`, `buildLocaleContext`, `checkMultipart`, `cleanupMultipart`, `createDefaultStrategy`, `doDispatch`, `doService`, `getDefaultStrategies`, `getDefaultStrategy`, `getDefaultViewName`, `getHandler`, `getHandlerAdapter`, `getHandlerMappings`, `getMultipartResolver`, `initStrategies`, `noHandlerFound`, `onRefresh`, `pageNotFoundLogger`, `processHandlerException`, `render`, `resolveViewName`, `setCleanupAfterInclude`, `setDetectAllHandlerAdapters`, `setDetectAllHandlerExceptionResolvers`, `setDetectAllHandlerMappings`, `setDetectAllViewResolvers`
- `org.springframework.web.servlet.HandlerMapping`, 10 of 11: `API_VERSION_ATTRIBUTE`, `BEST_MATCHING_HANDLER_ATTRIBUTE`, `BEST_MATCHING_PATH_PATTERN_ATTRIBUTE`, `BEST_MATCHING_PATTERN_ATTRIBUTE`, `INTROSPECT_TYPE_LEVEL_MAPPING`, `MATRIX_VARIABLES_ATTRIBUTE`, `PATH_WITHIN_HANDLER_MAPPING_ATTRIBUTE`, `PRODUCIBLE_MEDIA_TYPES_ATTRIBUTE`, `URI_TEMPLATE_VARIABLES_ATTRIBUTE`, `usesPathPatterns`
- `org.springframework.web.servlet.NoHandlerFoundException`, 3 of 6: `getHttpMethod`, `getRequestHeaders`, `getRequestURL`
- `org.springframework.web.servlet.config.annotation.ApiVersionConfigurer`, 1 of 13: `getApiVersionStrategy`
- `org.springframework.web.servlet.config.annotation.CorsRegistration`, 3 of 11: `combine`, `getCorsConfiguration`, `getPathPattern`
- `org.springframework.web.servlet.config.annotation.CorsRegistry`, 1 of 2: `getCorsConfigurations`
- `org.springframework.web.servlet.config.annotation.InterceptorRegistration`, 4 of 7: `excludeHttpMethods`, `getOrder`, `includeHttpMethods`, `order`
- `org.springframework.web.servlet.config.annotation.InterceptorRegistry`, 2 of 3: `addWebRequestInterceptor`, `getInterceptors`
- `org.springframework.web.servlet.config.annotation.ResourceHandlerRegistration`, 3 of 9: `resourceChain`, `setEtagGenerator`, `setOptimizeLocations`
- `org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry` (Dart `ResourceHandlerMapping`), 3 of 4: `addResourceHandler`, `getHandlerMapping`, `hasMappingForPattern`
- `org.springframework.web.servlet.config.annotation.WebMvcConfigurer` (Dart `StaticResourceLocations`), 20 of 20: `addArgumentResolvers`, `addCorsMappings`, `addErrorResponseInterceptors`, `addFormatters`, `addInterceptors`, `addResourceHandlers`, `addReturnValueHandlers`, `addViewControllers`, `configureApiVersioning`, `configureAsyncSupport`, `configureContentNegotiation`, `configureDefaultServletHandling`, `configureHandlerExceptionResolvers`, `configureMessageConverters`, `configurePathMatch`, `configureProblemDetails`, `configureViewResolvers`, `extendHandlerExceptionResolvers`, `getMessageCodesResolver`, `getValidator`
- `org.springframework.web.servlet.handler.AbstractHandlerMapping` (Dart `RequestMappingHandlerMapping`), 23 of 32: `adaptInterceptor`, `detectMappedInterceptors`, `extendInterceptors`, `formatMappingName`, `getAdaptedInterceptors`, `getCorsConfiguration`, `getCorsHandlerExecutionChain`, `getCorsProcessor`, `getDefaultHandler`, `getHandlerExecutionChain`, `getHandlerInternal`, `getMappedInterceptors`, `getPatternParser`, `initApplicationContext`, `initInterceptors`, `initLookupPath`, `mappingsLogger`, `setBeanName`, `setCorsConfigurations`, `setCorsProcessor`, `setDefaultHandler`, `setPatternParser`, `usesPathPatterns`
- `org.springframework.web.servlet.handler.SimpleUrlHandlerMapping` (Dart `ResourceHandlerMapping`), 4 of 5: `getUrlMap`, `initApplicationContext`, `registerHandlers`, `setUrlMap`
- `org.springframework.web.servlet.mvc.condition.VersionRequestCondition` (Dart `RequestMappingHandlerMapping`), 5 of 5: `combine`, `compareTo`, `getMatchingCondition`, `getVersion`, `handleMatch`
- `org.springframework.web.servlet.mvc.method.RequestMappingInfo` (Dart `RequestMappingHandlerMapping`), 19 of 19: `addCustomCondition`, `combine`, `compareTo`, `getActivePatternsCondition`, `getConsumesCondition`, `getCustomCondition`, `getDirectPaths`, `getHeadersCondition`, `getMatchingCondition`, `getMethodsCondition`, `getName`, `getParamsCondition`, `getPathPatternsCondition`, `getPatternValues`, `getProducesCondition`, `getVersionCondition`, `isEmptyMapping`, `mutate`, `paths`
- `org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping`, 15 of 16: `createRequestMappingInfo`, `getBuilderConfiguration`, `getContentNegotiationManager`, `getCustomMethodCondition`, `getCustomTypeCondition`, `getMappingForMethod`, `getPathPrefixes`, `initCorsConfiguration`, `isHandler`, `registerHandlerMethod`, `registerMapping`, `resolveEmbeddedValuesInPatterns`, `setContentNegotiationManager`, `setEmbeddedValueResolver`, `setPathPrefixes`
- `org.springframework.web.servlet.mvc.method.annotation.SseEmitter`, 2 of 3: `event`, `extendResponse`
- `org.springframework.web.servlet.resource.EncodedResourceResolver` (Dart `ResourceHttpRequestHandler`), 8 of 8: `DEFAULT_CODINGS`, `getContentCodings`, `getExtensions`, `registerExtension`, `resolveResourceInternal`, `resolveUrlPathInternal`, `setContentCodings`, `setExtensions`
- `org.springframework.web.servlet.resource.PathResourceResolver` (Dart `ResourceHttpRequestHandler`), 7 of 8: `checkResource`, `getAllowedLocations`, `getLocationCharsets`, `resolveResourceInternal`, `resolveUrlPathInternal`, `setAllowedLocations`, `setLocationCharsets`
- `org.springframework.web.servlet.resource.ResourceHttpRequestHandler`, 24 of 30: `afterPropertiesSet`, `getCorsConfiguration`, `getEtagGenerator`, `getMediaTypes`, `getResourceHttpMessageConverter`, `getResourceRegionHttpMessageConverter`, `getResourceResolvers`, `getResourceTransformers`, `handleRequest`, `initAllowedLocations`, `isInvalidPath`, `isOptimizeLocations`, `processPath`, `setCorsConfiguration`, `setEmbeddedValueResolver`, `setEtagGenerator`, `setHeaders`, `setLocationValues`, `setMediaTypes`, `setOptimizeLocations`, `setResourceHttpMessageConverter`, `setResourceRegionHttpMessageConverter`, `setResourceResolvers`, `setResourceTransformers`

### Left out

- **differs** (21)
  - `org.springframework.web.servlet.AsyncHandlerInterceptor` (1, proposed): Interceptors of servlet async processing; handlers are asynchronous and HandlerInterceptor.afterCompletion runs when they end.
  - `org.springframework.web.servlet.config` (7, proposed): The mvc XML namespace.
  - `org.springframework.web.servlet.config.annotation.AsyncSupportConfigurer` (1, proposed): The timeout of asynchronous requests is spring.mvc.async.request-timeout; there is no executor to set (Dart has no threads).
  - `org.springframework.web.servlet.config.annotation.EnableWebMvc` (1, proposed): Adding the web starter maps the controllers and starts the server; there is no switch (the web README).
  - `org.springframework.web.servlet.config.annotation.ProblemDetailsConfigurer` (1, decided (framework/starters/spring_boot_starter_web/README.md)): Switches ProblemDetail answers on; the web starter's errors are always ProblemDetail.
  - `org.springframework.web.servlet.handler.Abstract*ExceptionResolver` (2, decided (framework/starters/spring_boot_starter_web/README.md)): Base classes of exception resolvers; a HandlerExceptionResolver returns an ErrorResponse (or null) instead of writing the response.
  - `org.springframework.web.servlet.handler.BeanNameUrlHandlerMapping` (1, proposed): Handlers mapped by bean name; controllers, ResourceHandlerMapping and HandlerMapping beans.
  - `org.springframework.web.servlet.handler.MappedInterceptor` (1, proposed): An interceptor bean with path patterns; InterceptorRegistration.addPathPatterns.
  - `org.springframework.web.servlet.handler.UserRoleAuthorizationInterceptor` (1, proposed): Checks the servlet request's user roles; the security starter authorizes requests.
  - `org.springframework.web.servlet.mvc.AbstractController` (1, proposed): Handlers of the Controller interface; handlers are @Controller methods.
  - `org.springframework.web.servlet.mvc.Controller` (1, proposed): Handlers of the Controller interface; handlers are @Controller methods.
  - `org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler` (1, proposed): A base advice that answers Spring MVC's exceptions; the web starter answers them with ProblemDetail itself.
  - `org.springframework.web.servlet.mvc.method.annotation.SseEmitter$SseEventBuilder` (1, proposed): SseEmitter.send takes a ServerSentEvent with named parameters.
  - `org.springframework.web.servlet.resource.NoResourceFoundException` (1, decided (framework/starters/spring_boot_starter_web/README.md)): A static path without a file; the dispatcher answers 404 (the web README).
- **jvm** (88)
  - `org.springframework.web.servlet.FrameworkServlet` (1, proposed): Servlets.
  - `org.springframework.web.servlet.HttpServletBean` (1, proposed): Servlets.
  - `org.springframework.web.servlet.config.annotation.DefaultServletHandlerConfigurer` (1, proposed): The servlet container's default servlet.
  - `org.springframework.web.servlet.function.RouterFunctionDsl*` (1, proposed): The Kotlin DSL of functional endpoints.
  - `org.springframework.web.*Kt` (3, proposed): Kotlin extensions; Dart has extension methods of its own.
  - `org.springframework.web.servlet.handler.DispatcherServletWebRequest` (1, proposed): A WebRequest over the servlet request.
  - `org.springframework.web.servlet.handler.SimpleServlet*` (2, proposed): Servlets as handlers.
  - `org.springframework.web.servlet.mvc.Servlet*` (2, proposed): Servlets as handlers.
  - `org.springframework.web.servlet.mvc.method.annotation.ContinuationHandlerMethodArgumentResolver` (1, proposed): Kotlin coroutines.
  - `org.springframework.web.servlet.mvc.method.annotation.Kotlin*` (2, proposed): Kotlin serialization.
  - `org.springframework.web.servlet.mvc.method.annotation.Servlet*` (5, proposed): Argument resolvers and invocation over the servlet API; the generator and RequestMappingHandlerMapping bind the parameters.
  - `org.springframework.web.servlet.resource.DefaultServletHttpRequestHandler` (1, proposed): The servlet container's default servlet.
  - `org.springframework.web.servlet.support.Abstract*DispatcherServletInitializer` (2, proposed): Servlet container bootstrap.
  - `org.springframework.web.servlet.support.ExtendedServletRequestDataBinder` (1, proposed): Binding over the servlet request.
  - `org.springframework.web.servlet.support.Jsp*` (1, proposed): JSP.
  - `org.springframework.web.servlet.support.JstlUtils` (1, proposed): JSP.
  - `org.springframework.web.servlet.tags` (41, proposed): JSP tag libraries.
  - `org.springframework.web.servlet.view.InternalResource*` (2, proposed): JSP views through the servlet container.
  - `org.springframework.web.servlet.view.JstlView` (1, proposed): JSP views through the servlet container.
  - `org.springframework.web.servlet.view.freemarker` (4, proposed): FreeMarker, a Java template engine.
  - `org.springframework.web.servlet.view.groovy` (4, proposed): Groovy markup templates.
  - `org.springframework.web.servlet.view.script` (5, proposed): Script templates run by a JSR-223 script engine of the JVM.
  - `org.springframework.web.servlet.view.xml` (3, proposed): XML views through JAXB and Jackson XML.
  - `org.springframework.web.servlet.view.xslt` (2, proposed): XSLT views (javax.xml.transform).
- **internal** (54)
  - `org.springframework.web.servlet.HandlerAdapter` (1, proposed): Calls a handler for the dispatcher; the web starter calls the generated invoker of each controller method.
  - `org.springframework.web.servlet.HandlerExecutionChain` (1, proposed): A handler with its interceptors; the dispatcher keeps them.
  - `org.springframework.web.servlet.config.annotation.DelegatingWebMvcConfiguration` (1, proposed): The MVC configuration that collects WebMvcConfigurer beans; the web auto-configuration.
  - `org.springframework.web.servlet.config.annotation.WebMvcConfigurationSupport` (1, proposed): The MVC configuration; the web auto-configuration.
  - `org.springframework.web.servlet.handler.Abstract*UrlHandlerMapping` (2, proposed): Handler mappings by URL and bean name; controllers, ResourceHandlerMapping and HandlerMapping beans.
  - `org.springframework.web.servlet.handler.AbstractHandlerMethodMapping` (1, proposed): The base of the method mappings; RequestMappingHandlerMapping.
  - `org.springframework.web.servlet.handler.DefaultPreFlightRequestHandler` (1, proposed): Answers CORS pre-flights; the web starter's router answers them.
  - `org.springframework.web.servlet.handler.HandlerExceptionResolverComposite` (1, proposed): The chain of exception resolvers; the web starter asks the HandlerExceptionResolver beans in order.
  - `org.springframework.web.servlet.handler.WebRequestHandlerInterceptorAdapter` (1, proposed): Adapts WebRequestInterceptor; HandlerInterceptor.
  - `org.springframework.web.servlet.mvc.HttpRequestHandlerAdapter` (1, proposed): Adapters of Controller and HttpRequestHandler handlers; the web starter calls controller methods.
  - `org.springframework.web.servlet.mvc.SimpleControllerHandlerAdapter` (1, proposed): Adapters of Controller and HttpRequestHandler handlers; the web starter calls controller methods.
  - `org.springframework.web.servlet.mvc.annotation.ResponseStatusExceptionResolver` (1, proposed): Answers a ResponseStatusException or an @ResponseStatus; the web starter does.
  - `org.springframework.web.servlet.mvc.condition.Abstract*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.Composite*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.Consumes*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.Headers*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.MediaTypeExpression` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.NameValueExpression` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.Params*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.PathPatterns*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.Produces*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.RequestCondition*` (2, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.condition.RequestMethods*` (1, proposed): The request conditions of a mapping; RequestMappingHandlerMapping matches the mapping annotations' paths, methods, consumes, produces, headers and versions.
  - `org.springframework.web.servlet.mvc.method.AbstractHandlerMethodAdapter` (1, proposed): The mapping and invocation plumbing of @RequestMapping methods; the generator and RequestMappingHandlerMapping.
  - `org.springframework.web.servlet.mvc.method.RequestMappingInfo$*` (2, proposed): The mapping and invocation plumbing of @RequestMapping methods; the generator and RequestMappingHandlerMapping.
  - `org.springframework.web.servlet.mvc.method.RequestMappingInfoHandler*` (2, proposed): The mapping and invocation plumbing of @RequestMapping methods; the generator and RequestMappingHandlerMapping.
  - `org.springframework.web.servlet.mvc.method.annotation.*MethodArgumentResolver` (9, proposed): The argument resolvers and return value handlers of controller methods; the generator and RequestMappingHandlerMapping bind the parameters and write the results.
  - `org.springframework.web.servlet.mvc.method.annotation.*MethodArgumentResolver$*` (1, proposed): The argument resolvers and return value handlers of controller methods; the generator and RequestMappingHandlerMapping bind the parameters and write the results.
  - `org.springframework.web.servlet.mvc.method.annotation.*MethodProcessor` (3, proposed): The argument resolvers and return value handlers of controller methods; the generator and RequestMappingHandlerMapping bind the parameters and write the results.
  - `org.springframework.web.servlet.mvc.method.annotation.*ReturnValueHandler` (6, proposed): The argument resolvers and return value handlers of controller methods; the generator and RequestMappingHandlerMapping bind the parameters and write the results.
  - `org.springframework.web.servlet.mvc.method.annotation.ExceptionHandlerExceptionResolver` (1, proposed): The argument resolvers and return value handlers of controller methods; the generator and RequestMappingHandlerMapping bind the parameters and write the results.
  - `org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerAdapter` (1, proposed): The argument resolvers and return value handlers of controller methods; the generator and RequestMappingHandlerMapping bind the parameters and write the results.
  - `org.springframework.web.servlet.mvc.support.DefaultHandlerExceptionResolver` (1, proposed): Answers Spring MVC's exceptions; the web starter maps them to ProblemDetail.
  - `org.springframework.web.servlet.resource.ResourceHandlerUtils` (1, proposed): Helpers of the resource handler; ResourceHttpRequestHandler.
  - `org.springframework.web.servlet.support.WebContentGenerator` (1, proposed): The base of handlers that write cache headers; ResourceHttpRequestHandler writes them.

## spring-websocket

### Gap `org.springframework.web.socket.PingMessage`, planned in roadmap/spring_boot_starter_websocket.md: Ping and pong messages (the roadmap's ping and idle timeouts). (1)

- `org.springframework.web.socket`: `PingMessage`

### Gap `org.springframework.web.socket.PongMessage`, planned in roadmap/spring_boot_starter_websocket.md: Ping and pong messages (the roadmap's ping and idle timeouts). (1)

- `org.springframework.web.socket`: `PongMessage`

### Gap `org.springframework.web.socket.WebSocketExtension`, planned in unplanned: WebSocket extensions in the handshake (permessage-deflate is not offered, the web README says). (1)

- `org.springframework.web.socket`: `WebSocketExtension`

### Gap `org.springframework.web.socket.config.WebSocketMessageBrokerStats`, planned in roadmap/spring_boot_starter_websocket.md: STOMP over WebSocket, planned for both sides. (1)

- `org.springframework.web.socket.config`: `WebSocketMessageBrokerStats`

### Gap `org.springframework.web.socket.config.annotation.*`, planned in roadmap/spring_boot_starter_websocket.md: The configuration of STOMP over WebSocket (message broker, endpoints, transport, the websocket scope), planned for both sides. (10)

- `org.springframework.web.socket.config.annotation`: `DelegatingWebSocketMessageBrokerConfiguration`, `EnableWebSocketMessageBroker`, `StompEndpointRegistry`, `StompWebSocketEndpointRegistration`, `WebMvcStompEndpointRegistry`, `WebMvcStompWebSocketEndpointRegistration`, `WebSocketMessageBrokerConfigurationSupport`, `WebSocketMessageBrokerConfigurer`, `WebSocketScope`, `WebSocketTransportRegistration`

### Gap `org.springframework.web.socket.config.annotation.SockJsServiceRegistration`, planned in unplanned: SockJS, the fallback transports for clients without WebSocket (the configuration reference lists it as not supported). (1)

- `org.springframework.web.socket.config.annotation`: `SockJsServiceRegistration`

### Gap `org.springframework.web.socket.handler.BeanCreatingHandlerProvider`, planned in unplanned: A handler instance per connection (PerConnectionWebSocketHandler) and its bean provider. (1)

- `org.springframework.web.socket.handler`: `BeanCreatingHandlerProvider`

### Gap `org.springframework.web.socket.handler.BinaryWebSocketHandler`, planned in unplanned: The handler base of binary messages (TextWebSocketHandler's counterpart). (1)

- `org.springframework.web.socket.handler`: `BinaryWebSocketHandler`

### Gap `org.springframework.web.socket.handler.PerConnectionWebSocketHandler`, planned in unplanned: A handler instance per connection (PerConnectionWebSocketHandler). (1)

- `org.springframework.web.socket.handler`: `PerConnectionWebSocketHandler`

### Gap `org.springframework.web.socket.handler.*Decorator*`, planned in unplanned: Decorators of handlers and sessions (WebSocketHandlerDecorator, WebSocketSessionDecorator and their factory). (3)

- `org.springframework.web.socket.handler`: `WebSocketHandlerDecorator`, `WebSocketHandlerDecoratorFactory`, `WebSocketSessionDecorator`

### Gap `org.springframework.web.socket.messaging`, planned in roadmap/spring_boot_starter_websocket.md: STOMP over WebSocket (sub-protocol handling, session events, the STOMP client), planned for both sides. (16)

- `org.springframework.web.socket.messaging`: `AbstractSubProtocolEvent`, `DefaultSimpUserRegistry`, `SessionConnectEvent`, `SessionConnectedEvent`, `SessionDisconnectEvent`, `SessionSubscribeEvent`, `SessionUnsubscribeEvent`, `StompSubProtocolErrorHandler`, `StompSubProtocolHandler`, `StompSubProtocolHandler.Stats`, `SubProtocolErrorHandler`, `SubProtocolHandler`, `SubProtocolWebSocketHandler`, `SubProtocolWebSocketHandler.Stats`, `WebSocketAnnotationMethodMessageHandler`, `WebSocketStompClient`

### Gap `org.springframework.web.socket.server.support.HttpSessionHandshakeInterceptor`, planned in unplanned: Copies the HTTP session's attributes into the WebSocket session at the handshake. (1)

- `org.springframework.web.socket.server.support`: `HttpSessionHandshakeInterceptor`

### Gap `org.springframework.web.socket.sockjs`, planned in unplanned: SockJS, the fallback transports for clients without WebSocket (the configuration reference lists it as not supported). (48)

- `org.springframework.web.socket.sockjs`: `SockJsException`, `SockJsMessageDeliveryException`, `SockJsService`, `SockJsTransportFailureException`
- `org.springframework.web.socket.sockjs.client`: `AbstractClientSockJsSession`, `AbstractXhrTransport`, `InfoReceiver`, `JettyXhrTransport`, `RestClientXhrTransport`, `SockJsClient`, `SockJsUrlInfo`, `Transport`, `TransportRequest`, `WebSocketClientSockJsSession`, `WebSocketTransport`, `XhrClientSockJsSession`, `XhrTransport`
- `org.springframework.web.socket.sockjs.frame`: `AbstractSockJsMessageCodec`, `DefaultSockJsFrameFormat`, `JacksonJsonSockJsMessageCodec`, `SockJsFrame`, `SockJsFrameFormat`, `SockJsFrameType`, `SockJsMessageCodec`
- `org.springframework.web.socket.sockjs.support`: `AbstractSockJsService`, `SockJsHttpRequestHandler`
- `org.springframework.web.socket.sockjs.transport`: `SockJsServiceConfig`, `SockJsSession`, `SockJsSessionFactory`, `TransportHandler`, `TransportHandlingSockJsService`, `TransportType`
- `org.springframework.web.socket.sockjs.transport.handler`: `AbstractHttpReceivingTransportHandler`, `AbstractHttpSendingTransportHandler`, `AbstractTransportHandler`, `DefaultSockJsService`, `EventSourceTransportHandler`, `HtmlFileTransportHandler`, `SockJsWebSocketHandler`, `WebSocketTransportHandler`, `XhrPollingTransportHandler`, `XhrReceivingTransportHandler`, `XhrStreamingTransportHandler`
- `org.springframework.web.socket.sockjs.transport.session`: `AbstractHttpSockJsSession`, `AbstractSockJsSession`, `PollingSockJsSession`, `StreamingSockJsSession`, `WebSocketServerSockJsSession`

### Found types with members missing (10)

- `org.springframework.web.socket.WebSocketHandler` (Dart `WebSocketSession`), 5 of 5: `afterConnectionClosed`, `afterConnectionEstablished`, `handleMessage`, `handleTransportError`, `supportsPartialMessages`
- `org.springframework.web.socket.WebSocketHttpHeaders` (Dart `WebSocketHandshakeInterceptor`), 15 of 15: `SEC_WEBSOCKET_ACCEPT`, `SEC_WEBSOCKET_EXTENSIONS`, `SEC_WEBSOCKET_KEY`, `SEC_WEBSOCKET_PROTOCOL`, `SEC_WEBSOCKET_VERSION`, `getSecWebSocketAccept`, `getSecWebSocketExtensions`, `getSecWebSocketKey`, `getSecWebSocketProtocol`, `getSecWebSocketVersion`, `setSecWebSocketAccept`, `setSecWebSocketExtensions`, `setSecWebSocketKey`, `setSecWebSocketProtocol`, `setSecWebSocketVersion`
- `org.springframework.web.socket.WebSocketSession`, 11 of 16: `getAttributes`, `getBinaryMessageSizeLimit`, `getExtensions`, `getHandshakeHeaders`, `getId`, `getLocalAddress`, `getPrincipal`, `getRemoteAddress`, `getTextMessageSizeLimit`, `setBinaryMessageSizeLimit`, `setTextMessageSizeLimit`
- `org.springframework.web.socket.client.WebSocketClient` (Dart `WebSocketTransport`), 1 of 1: `execute`
- `org.springframework.web.socket.client.WebSocketConnectionManager`, 11 of 12: `closeConnection`, `decorateWebSocketHandler`, `getHeaders`, `getOrigin`, `getSubProtocols`, `openConnection`, `setHeaders`, `setOrigin`, `setSubProtocols`, `startInternal`, `stopInternal`
- `org.springframework.web.socket.client.standard.StandardWebSocketClient` (Dart `IoWebSocketTransport`), 7 of 7: `executeInternal`, `getSslContext`, `getTaskExecutor`, `getUserProperties`, `setSslContext`, `setTaskExecutor`, `setUserProperties`
- `org.springframework.web.socket.config.annotation.WebSocketConfigurer` (Dart `WebSocketEndpoint`), 1 of 1: `registerWebSocketHandlers`
- `org.springframework.web.socket.config.annotation.WebSocketHandlerRegistration`, 3 of 6: `addHandler`, `setHandshakeHandler`, `withSockJS`
- `org.springframework.web.socket.handler.AbstractWebSocketHandler`, 2 of 8: `handlePongMessage`, `supportsPartialMessages`
- `org.springframework.web.socket.server.support.WebSocketHandlerMapping`, 8 of 8: `getHandlerInternal`, `getPhase`, `initServletContext`, `isRunning`, `setPhase`, `setWebSocketUpgradeMatch`, `start`, `stop`

### Left out

- **differs** (10)
  - `org.springframework.web.socket.AbstractWebSocketMessage` (1, decided (framework/core/spring_web_dart/README.md)): Message objects; sendMessage takes a String (text) or a List<int> (binary) and the session hands out a Stream.
  - `org.springframework.web.socket.BinaryMessage` (1, decided (framework/core/spring_web_dart/README.md)): Message objects; sendMessage takes a String (text) or a List<int> (binary) and the session hands out a Stream.
  - `org.springframework.web.socket.SubProtocolCapable` (1, proposed): A handler that lists its sub-protocols; @WebSocketEndpoint(protocols:) and the registration's protocols.
  - `org.springframework.web.socket.TextMessage` (1, decided (framework/core/spring_web_dart/README.md)): Message objects; sendMessage takes a String (text) or a List<int> (binary) and the session hands out a Stream.
  - `org.springframework.web.socket.WebSocketMessage` (1, decided (framework/core/spring_web_dart/README.md)): Message objects; sendMessage takes a String (text) or a List<int> (binary) and the session hands out a Stream.
  - `org.springframework.web.socket.config.WebSocketNamespaceHandler` (1, proposed): The websocket XML namespace.
  - `org.springframework.web.socket.config.annotation.EnableWebSocket` (1, decided (framework/starters/spring_boot_starter_websocket/README.md)): No switch is needed; WebSocketConfigurer beans and @WebSocketEndpoint beans are served.
  - `org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator*` (2, decided (framework/starters/spring_boot_starter_web/README.md)): Every session has the send limits of ConcurrentWebSocketSessionDecorator (server.websocket.send-buffer-size-limit and send-time-limit, past them the connection is dropped).
  - `org.springframework.web.socket.server.support.OriginHandshakeInterceptor` (1, proposed): Allowed origins are checked on the handshake as Spring's are (allowedOrigins and allowedOriginPatterns of the endpoint or registration).
- **internal** (18)
  - `org.springframework.web.socket.adapter.AbstractWebSocketSession` (1, proposed): Base classes of sessions over a native session; IoWebSocketSession.
  - `org.springframework.web.socket.adapter.NativeWebSocketSession` (1, proposed): Base classes of sessions over a native session; IoWebSocketSession.
  - `org.springframework.web.socket.client.AbstractWebSocketClient` (1, proposed): Base classes of clients and connection managers; WebSocketTransport and WebSocketConnectionManager.
  - `org.springframework.web.socket.client.ConnectionManagerSupport` (1, proposed): Base classes of clients and connection managers; WebSocketTransport and WebSocketConnectionManager.
  - `org.springframework.web.socket.config.annotation.AbstractWebSocketHandlerRegistration` (1, proposed): The base of handler registrations; WebSocketHandlerRegistration.
  - `org.springframework.web.socket.config.annotation.DelegatingWebSocketConfiguration` (1, proposed): The configuration that collects WebSocketConfigurer beans; the web starter's WebSocket handler mapping.
  - `org.springframework.web.socket.config.annotation.ServletWebSocketHandlerRegistr*` (2, proposed): Handler registrations over the servlet stack; WebSocketHandlerRegistry and WebSocketHandlerRegistration.
  - `org.springframework.web.socket.config.annotation.WebSocketConfigurationSupport` (1, proposed): The configuration that collects WebSocketConfigurer beans; the web starter's WebSocket handler mapping.
  - `org.springframework.web.socket.handler.ExceptionWebSocketHandlerDecorator` (1, proposed): Closes the session when a handler throws; the web starter does.
  - `org.springframework.web.socket.handler.LoggingWebSocketHandlerDecorator` (1, proposed): Logs the handler's events; the web starter logs them.
  - `org.springframework.web.socket.handler.SessionLimitExceededException` (1, proposed): A session past its send limits; the connection is dropped with 4500.
  - `org.springframework.web.socket.server.HandshakeFailureException` (1, proposed): A failed handshake; the web starter answers it.
  - `org.springframework.web.socket.server.HandshakeHandler` (1, proposed): Performs the handshake; the web starter's WebSocket handler mapping over dart:io.
  - `org.springframework.web.socket.server.support.AbstractHandshakeHandler` (1, proposed): The handshake plumbing; the web starter's WebSocket handler mapping over dart:io.
  - `org.springframework.web.socket.server.support.DefaultHandshakeHandler` (1, proposed): The handshake plumbing; the web starter's WebSocket handler mapping over dart:io.
  - `org.springframework.web.socket.server.support.HandshakeInterceptorChain` (1, proposed): The handshake plumbing; the web starter's WebSocket handler mapping over dart:io.
  - `org.springframework.web.socket.server.support.WebSocketHttpRequestHandler` (1, proposed): The handshake plumbing; the web starter's WebSocket handler mapping over dart:io.
- **jvm** (22)
  - `org.springframework.web.socket.adapter.jetty` (3, proposed): Jetty's WebSocket API.
  - `org.springframework.web.socket.adapter.standard` (9, proposed): The Jakarta WebSocket API (JSR-356); the port's sessions run on dart:io and the browser.
  - `org.springframework.web.socket.client.standard.AnnotatedEndpointConnectionManager` (1, proposed): Clients over the Jakarta WebSocket API (JSR-356); IoWebSocketTransport and BrowserWebSocketTransport connect.
  - `org.springframework.web.socket.client.standard.EndpointConnectionManager` (1, proposed): Clients over the Jakarta WebSocket API (JSR-356); IoWebSocketTransport and BrowserWebSocketTransport connect.
  - `org.springframework.web.socket.client.standard.WebSocketContainerFactoryBean` (1, proposed): Clients over the Jakarta WebSocket API (JSR-356); IoWebSocketTransport and BrowserWebSocketTransport connect.
  - `org.springframework.web.socket.server.RequestUpgradeStrategy` (1, proposed): Upgrades of servlet containers and servers (Tomcat, Jetty, Undertow); dart:io upgrades the request.
  - `org.springframework.web.socket.server.jetty` (1, proposed): Jetty's WebSocket upgrade.
  - `org.springframework.web.socket.server.standard` (5, proposed): Jakarta WebSocket (JSR-356) server endpoints and container settings; the web starter's server serves WebSocket on dart:io.
