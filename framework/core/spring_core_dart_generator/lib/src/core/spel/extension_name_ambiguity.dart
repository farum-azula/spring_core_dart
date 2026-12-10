// The words of the build's error for a bare name more than one
// EvaluationContextExtension gives: the compiler and the language server
// write it from what each knows of the extensions.

/// The problem of the bare name [name] of an expression (a function's,
/// called, when [method]) that the extensions of the ids [ids] and the
/// beans [beans] give, each of [beans] as a sentence begins to name it
/// (`The bean 'tenants' (Tenants)`): `null` when fewer than two give it.
/// The run time refuses such a name, whatever the order of the beans.
///
/// ```dart
/// extensionNameAmbiguity(
///   'principal',
///   ids: ['security'],
///   beans: ["The bean 'tenantExtension' (TenantExtension)"],
/// ); // 'principal' is given by more than one EvaluationContextExtension:
///    // the extension 'security' and the bean 'tenantExtension'
///    // (TenantExtension). Name the one the expression means by its id
///    // (security.principal or <id>.principal, the bean's id listed in
///    // the names of its @SpelContributes)
/// ```
String? extensionNameAmbiguity(
  String name, {
  List<String> ids = const [],
  List<String> beans = const [],
  bool method = false,
}) {
  final givers = [
    for (final id in ids) "the extension '$id'",
    // Each names a bean as a sentence begins: "The bean 'tenants' ...".
    for (final bean in beans)
      if (bean.isEmpty)
        bean
      else
        '${bean[0].toLowerCase()}${bean.substring(1)}',
  ];
  if (givers.length < 2) {
    return null;
  }
  final call = method ? '(...)' : '';
  final beanId =
      "<id>.$name$call, the bean's id listed in the names of its "
      '@SpelContributes';
  final qualified = [
    for (final id in ids)
      if (id != name) '$id.$name$call',
    if (beans.isNotEmpty) beanId,
  ];
  final renamed = ids.contains(name)
      ? ", or give the extension '$name' another id"
      : '';
  return "'$name' is given by more than one EvaluationContextExtension: "
      '${givers.sublist(0, givers.length - 1).join(', ')} and '
      '${givers.last}. Name the one the expression means by its id '
      '(${qualified.join(' or ')})$renamed';
}
