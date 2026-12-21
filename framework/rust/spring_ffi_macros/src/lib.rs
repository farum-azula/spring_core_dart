//! `#[spring_ffi::module]`, re-exported by `spring_ffi`: the exports of the
//! ABI of `spring_ffi_core`, written from the `pub fn`s of a module.

use proc_macro::TokenStream;
use proc_macro2::TokenStream as TokenStream2;
use quote::quote;
use syn::spanned::Spanned;
use syn::{
    Error, FnArg, GenericArgument, Item, ItemFn, ItemMod, LitStr, Pat, PathArguments, ReturnType,
    Type, TypeParamBound, Visibility,
};

/// Makes a module's `pub fn`s the functions of a WebAssembly module that a
/// Spring for Dart application calls by name.
///
/// - A function is called by its own name, or by the name of its
///   `#[function("…")]` (any text).
/// - A parameter of type `Bytes` is the call's binary part of the
///   parameter's name; any other one is the JSON argument of that name,
///   read with serde. Parameters are owned values.
/// - A result of `Bytes` goes back as the binary part `result`, `()` as
///   nothing, any other value as JSON. `Result<T, E>` (with `E: Display`)
///   makes an `Err` the call's error. `impl Iterator<Item = T>` (or
///   `Item = Result<T, E>`) is a stream the host pulls one element at a
///   time; an `Err` element ends it.
///
/// The module gets the exports `spring_abi_version`, `spring_alloc`,
/// `spring_free`, `spring_call`, `spring_next` and `spring_close`, so a
/// crate has one such module.
#[proc_macro_attribute]
pub fn module(attribute: TokenStream, item: TokenStream) -> TokenStream {
    let attribute = TokenStream2::from(attribute);
    let module = syn::parse_macro_input!(item as ItemMod);
    match expand(attribute, module) {
        Ok(tokens) => tokens.into(),
        Err(error) => error.to_compile_error().into(),
    }
}

const RESERVED: &[&str] = &[
    "spring_abi_version",
    "spring_alloc",
    "spring_free",
    "spring_call",
    "spring_next",
    "spring_close",
    "__spring_ffi_dispatch",
];

fn expand(attribute: TokenStream2, mut module: ItemMod) -> syn::Result<TokenStream2> {
    if !attribute.is_empty() {
        return Err(Error::new_spanned(
            attribute,
            "#[spring_ffi::module] takes no arguments; name a function with #[function(\"…\")]",
        ));
    }
    let module_span = module.span();
    let Some((_, items)) = module.content.as_mut() else {
        return Err(Error::new(
            module_span,
            "#[spring_ffi::module] needs the module's body in place: `mod name { … }`",
        ));
    };
    let mut errors = Errors::default();
    let mut functions: Vec<Function> = Vec::new();
    for item in items.iter_mut() {
        let Item::Fn(function) = item else {
            continue;
        };
        let name = match take_name(function) {
            Ok(name) => name,
            Err(error) => {
                errors.add(error);
                continue;
            }
        };
        let ident = function.sig.ident.to_string();
        if RESERVED.contains(&ident.as_str()) {
            errors.add(Error::new_spanned(
                &function.sig.ident,
                format!("`{ident}` is a name #[spring_ffi::module] writes; rename the function"),
            ));
            continue;
        }
        if !matches!(function.vis, Visibility::Public(_)) {
            if let Some(name) = name {
                errors.add(Error::new_spanned(
                    name,
                    "#[function] names a function the host calls, which is a `pub fn`",
                ));
            }
            continue;
        }
        match Function::read(function, name) {
            Ok(function) => {
                if let Some(first) = functions.iter().find(|other| other.name == function.name) {
                    errors.add(Error::new(
                        function.span,
                        format!(
                            "two functions are called \"{}\": `{}` and `{}`; give one another \
                             name with #[function(\"…\")]",
                            function.name, first.ident, function.ident
                        ),
                    ));
                } else {
                    functions.push(function);
                }
            }
            Err(error) => errors.add(error),
        }
    }
    errors.finish()?;
    if functions.is_empty() {
        return Err(Error::new(
            module_span,
            "the module has no `pub fn` for the host to call",
        ));
    }
    let arms = functions.iter().map(Function::arm);
    let generated: Vec<Item> = vec![
        syn::parse_quote! {
            #[doc(hidden)]
            #[unsafe(no_mangle)]
            pub extern "C" fn spring_abi_version() -> i32 {
                ::spring_ffi::__private::abi_version()
            }
        },
        syn::parse_quote! {
            #[doc(hidden)]
            #[unsafe(no_mangle)]
            pub unsafe extern "C" fn spring_alloc(length: usize) -> *mut u8 {
                unsafe { ::spring_ffi::__private::alloc(length) }
            }
        },
        syn::parse_quote! {
            #[doc(hidden)]
            #[unsafe(no_mangle)]
            pub unsafe extern "C" fn spring_free(pointer: *mut u8, length: usize) {
                unsafe { ::spring_ffi::__private::free(pointer, length) }
            }
        },
        syn::parse_quote! {
            #[doc(hidden)]
            #[unsafe(no_mangle)]
            pub unsafe extern "C" fn spring_call(pointer: *const u8, length: usize) -> *mut u8 {
                unsafe { ::spring_ffi::__private::call(pointer, length, __spring_ffi_dispatch) }
            }
        },
        syn::parse_quote! {
            #[doc(hidden)]
            #[unsafe(no_mangle)]
            pub extern "C" fn spring_next(handle: u32) -> *mut u8 {
                ::spring_ffi::__private::next(handle)
            }
        },
        syn::parse_quote! {
            #[doc(hidden)]
            #[unsafe(no_mangle)]
            pub extern "C" fn spring_close(handle: u32) {
                ::spring_ffi::__private::close(handle)
            }
        },
        syn::parse_quote! {
            fn __spring_ffi_dispatch(
                request: &mut ::spring_ffi::__private::Request,
            ) -> ::spring_ffi::__private::Reply {
                let function = ::std::mem::take(&mut request.function);
                match function.as_str() {
                    #(#arms)*
                    _ => ::spring_ffi::__private::Reply::unknown(&function),
                }
            }
        },
    ];
    items.extend(generated);
    Ok(quote!(#module))
}

// The name of `#[function("…")]` on [function], taken off it.
fn take_name(function: &mut ItemFn) -> syn::Result<Option<LitStr>> {
    let mut name = None;
    let mut error = None;
    function.attrs.retain(|attribute| {
        if !attribute.path().is_ident("function") {
            return true;
        }
        match attribute.parse_args::<LitStr>() {
            Ok(literal) if literal.value().is_empty() => {
                error = Some(Error::new_spanned(literal, "a function's name is not empty"));
            }
            Ok(literal) if name.is_some() => {
                error = Some(Error::new_spanned(literal, "a function has one #[function] name"));
            }
            Ok(literal) => name = Some(literal),
            Err(_) => {
                error = Some(Error::new_spanned(
                    attribute,
                    "write the name as text: #[function(\"name\")]",
                ));
            }
        }
        false
    });
    match error {
        Some(error) => Err(error),
        None => Ok(name),
    }
}

#[derive(Default)]
struct Errors(Option<Error>);

impl Errors {
    fn add(&mut self, error: Error) {
        match &mut self.0 {
            Some(errors) => errors.combine(error),
            None => self.0 = Some(error),
        }
    }

    fn finish(self) -> syn::Result<()> {
        match self.0 {
            Some(error) => Err(error),
            None => Ok(()),
        }
    }
}

// How a value crosses: a binary part, JSON, or nothing.
#[derive(Clone, Copy)]
enum Value {
    Bytes,
    Json,
    Empty,
}

enum Output {
    Value(Value),
    Stream { item: Value, fallible: bool },
}

struct Parameter {
    ident: syn::Ident,
    name: String,
    ty: Type,
    value: Value,
}

struct Function {
    ident: syn::Ident,
    name: String,
    span: proc_macro2::Span,
    parameters: Vec<Parameter>,
    fallible: bool,
    output: Output,
}

impl Function {
    fn read(function: &ItemFn, name: Option<LitStr>) -> syn::Result<Function> {
        let signature = &function.sig;
        let mut errors = Errors::default();
        if let Some(asyncness) = &signature.asyncness {
            errors.add(Error::new_spanned(
                asyncness,
                "the host calls a plain function; remove `async`",
            ));
        }
        if let Some(unsafety) = &signature.unsafety {
            errors.add(Error::new_spanned(
                unsafety,
                "the host calls the function as a safe one; remove `unsafe`",
            ));
        }
        if !signature.generics.params.is_empty() {
            errors.add(Error::new_spanned(
                &signature.generics,
                "the host calls one function, without type parameters",
            ));
        }
        if let Some(variadic) = &signature.variadic {
            errors.add(Error::new_spanned(variadic, "the host passes named arguments"));
        }
        let mut parameters = Vec::new();
        for input in &signature.inputs {
            match input {
                FnArg::Receiver(receiver) => errors.add(Error::new_spanned(
                    receiver,
                    "the host calls a free function, without `self`",
                )),
                FnArg::Typed(typed) => {
                    let Pat::Ident(pattern) = typed.pat.as_ref() else {
                        errors.add(Error::new_spanned(
                            &typed.pat,
                            "name the parameter: the host passes its argument by name",
                        ));
                        continue;
                    };
                    match typed.ty.as_ref() {
                        Type::Reference(reference) => errors.add(Error::new_spanned(
                            reference,
                            "take an owned value (`String`, `Vec<T>`, `Bytes`): the call's \
                             arguments are read into it",
                        )),
                        Type::ImplTrait(implementation) => errors.add(Error::new_spanned(
                            implementation,
                            "a parameter has a type serde reads, or `Bytes`",
                        )),
                        ty => parameters.push(Parameter {
                            ident: pattern.ident.clone(),
                            name: pattern.ident.unraw(),
                            ty: ty.clone(),
                            value: if is_named(ty, "Bytes") {
                                Value::Bytes
                            } else {
                                Value::Json
                            },
                        }),
                    }
                }
            }
        }
        let (fallible, output) = match &signature.output {
            ReturnType::Default => (false, Output::Value(Value::Empty)),
            ReturnType::Type(_, ty) => match result_of(ty) {
                Some(inner) => (true, output_of(inner)),
                None => (false, output_of(ty)),
            },
        };
        errors.finish()?;
        let ident = signature.ident.clone();
        Ok(Function {
            name: name
                .as_ref()
                .map(LitStr::value)
                .unwrap_or_else(|| ident.unraw()),
            span: name
                .as_ref()
                .map(LitStr::span)
                .unwrap_or_else(|| ident.span()),
            ident,
            parameters,
            fallible,
            output,
        })
    }

    fn arm(&self) -> TokenStream2 {
        let name = &self.name;
        let ident = &self.ident;
        let reads = self.parameters.iter().map(|parameter| {
            let variable = &parameter.ident;
            let ty = &parameter.ty;
            let key = &parameter.name;
            let read = match parameter.value {
                Value::Bytes => quote!(request.part(#key)),
                _ => quote!(request.json::<#ty>(#key)),
            };
            quote! {
                let #variable: #ty = match #read {
                    ::std::result::Result::Ok(value) => value,
                    ::std::result::Result::Err(message) => {
                        return ::spring_ffi::__private::Reply::error(message);
                    }
                };
            }
        });
        let arguments = self.parameters.iter().map(|parameter| &parameter.ident);
        let unwrap = if self.fallible {
            quote! {
                let value = match value {
                    ::std::result::Result::Ok(value) => value,
                    ::std::result::Result::Err(error) => {
                        return ::spring_ffi::__private::Reply::error(
                            ::std::string::ToString::to_string(&error),
                        );
                    }
                };
            }
        } else {
            quote!()
        };
        let reply = match &self.output {
            Output::Value(value) => reply_of(*value, quote!(value)),
            Output::Stream { item, fallible } => {
                let element = reply_of(*item, quote!(item));
                let element = if *fallible {
                    quote! {
                        match item {
                            ::std::result::Result::Ok(item) => #element,
                            ::std::result::Result::Err(error) => {
                                ::spring_ffi::__private::Reply::error(
                                    ::std::string::ToString::to_string(&error),
                                )
                            }
                        }
                    }
                } else {
                    element
                };
                quote! {
                    ::spring_ffi::__private::stream(
                        ::std::iter::Iterator::map(value, |item| #element),
                    )
                }
            }
        };
        quote! {
            #name => {
                #(#reads)*
                let value = self::#ident(#(#arguments),*);
                #unwrap
                #reply
            }
        }
    }
}

fn reply_of(value: Value, expression: TokenStream2) -> TokenStream2 {
    match value {
        Value::Bytes => quote!(::spring_ffi::__private::Reply::bytes(#expression)),
        Value::Json => quote!(::spring_ffi::__private::Reply::json(&#expression)),
        Value::Empty => quote!({
            let _ = #expression;
            ::spring_ffi::__private::Reply::empty()
        }),
    }
}

fn output_of(ty: &Type) -> Output {
    if let Some(item) = iterator_item(ty) {
        return match result_of(item) {
            Some(inner) => Output::Stream {
                item: value_of(inner),
                fallible: true,
            },
            None => Output::Stream {
                item: value_of(item),
                fallible: false,
            },
        };
    }
    Output::Value(value_of(ty))
}

fn value_of(ty: &Type) -> Value {
    match ty {
        Type::Tuple(tuple) if tuple.elems.is_empty() => Value::Empty,
        ty if is_named(ty, "Bytes") => Value::Bytes,
        _ => Value::Json,
    }
}

// `T` of `Result<T, E>`.
fn result_of(ty: &Type) -> Option<&Type> {
    let Type::Path(path) = ty else {
        return None;
    };
    let last = path.path.segments.last()?;
    if last.ident != "Result" {
        return None;
    }
    let PathArguments::AngleBracketed(arguments) = &last.arguments else {
        return None;
    };
    match arguments.args.first()? {
        GenericArgument::Type(inner) => Some(inner),
        _ => None,
    }
}

// `T` of `impl Iterator<Item = T>`.
fn iterator_item(ty: &Type) -> Option<&Type> {
    let Type::ImplTrait(implementation) = ty else {
        return None;
    };
    implementation.bounds.iter().find_map(|bound| {
        let TypeParamBound::Trait(bound) = bound else {
            return None;
        };
        let last = bound.path.segments.last()?;
        if last.ident != "Iterator" {
            return None;
        }
        let PathArguments::AngleBracketed(arguments) = &last.arguments else {
            return None;
        };
        arguments.args.iter().find_map(|argument| match argument {
            GenericArgument::AssocType(associated) if associated.ident == "Item" => {
                Some(&associated.ty)
            }
            _ => None,
        })
    })
}

fn is_named(ty: &Type, name: &str) -> bool {
    match ty {
        Type::Path(path) => path
            .path
            .segments
            .last()
            .is_some_and(|last| last.ident == name && last.arguments.is_empty()),
        Type::Group(group) => is_named(&group.elem, name),
        Type::Paren(paren) => is_named(&paren.elem, name),
        _ => false,
    }
}

trait Unraw {
    fn unraw(&self) -> String;
}

impl Unraw for syn::Ident {
    fn unraw(&self) -> String {
        let text = self.to_string();
        text.strip_prefix("r#").map(str::to_string).unwrap_or(text)
    }
}
