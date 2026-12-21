//! The module the tests of `spring_ffi_core` load: one function for each
//! kind of argument, result, error, stream and trap of the ABI, built for
//! `wasm32-wasip1` so that the host's WASI shim is called too.
//!
//! ```sh
//! cargo build --release --target wasm32-wasip1 -p spring_ffi_test_module
//! ```

use std::sync::atomic::{AtomicU64, Ordering};

use serde::{Deserialize, Serialize};
use spring_ffi::Bytes;

/// A person to greet.
#[derive(Deserialize)]
pub struct Person {
    pub name: String,
    pub age: u32,
}

/// The greeting of a person.
#[derive(Serialize)]
pub struct Greeting {
    pub text: String,
    pub adult: bool,
}

static CALLS: AtomicU64 = AtomicU64::new(0);

#[spring_ffi::module]
pub mod test_module {
    use super::*;

    pub fn add(a: i64, b: i64) -> i64 {
        a + b
    }

    pub fn echo(text: String) -> String {
        text
    }

    pub fn greet(person: Person) -> Greeting {
        Greeting {
            text: format!("Hello, {}!", person.name),
            adult: person.age >= 18,
        }
    }

    pub fn reverse(data: Bytes) -> Bytes {
        let mut data = data;
        data.reverse();
        data
    }

    pub fn checksum(data: Bytes, seed: u32) -> u32 {
        data.iter()
            .fold(seed, |sum, byte| sum.wrapping_mul(31).wrapping_add(*byte as u32))
    }

    pub fn nothing() {}

    pub fn optional(limit: Option<u32>) -> u32 {
        limit.unwrap_or(10)
    }

    pub fn divide(a: i64, b: i64) -> Result<i64, String> {
        if b == 0 {
            return Err("division by zero".to_string());
        }
        Ok(a / b)
    }

    pub fn crash(message: String) -> String {
        panic!("{message}")
    }

    #[function("count-to")]
    pub fn count(limit: u32) -> impl Iterator<Item = u32> {
        1..=limit
    }

    pub fn chunks(
        data: Bytes,
        size: u32,
    ) -> Result<impl Iterator<Item = Result<Bytes, String>>, String> {
        if size == 0 {
            return Err("the size is zero".to_string());
        }
        let chunks: Vec<Bytes> = data
            .chunks(size as usize)
            .map(|chunk| Bytes(chunk.to_vec()))
            .collect();
        Ok(chunks.into_iter().map(Ok))
    }

    pub fn countdown(from: u32, fail_at: u32) -> impl Iterator<Item = Result<u32, String>> {
        (0..=from).rev().map(move |value| {
            if value == fail_at {
                Err(format!("failed at {value}"))
            } else {
                Ok(value)
            }
        })
    }

    pub fn crash_at(from: u32, crash_at: u32) -> impl Iterator<Item = u32> {
        (0..=from).rev().inspect(move |value| {
            if *value == crash_at {
                panic!("crashed at {value}");
            }
        })
    }

    pub fn calls() -> u64 {
        CALLS.fetch_add(1, Ordering::SeqCst) + 1
    }

    pub fn allocate(megabytes: u32) -> u64 {
        let bytes = vec![1u8; megabytes as usize * 1024 * 1024];
        std::hint::black_box(&bytes);
        bytes.len() as u64
    }

    pub fn print(text: String) {
        println!("{text}");
        eprintln!("warning: {text}");
    }

    pub fn random() -> Vec<u32> {
        use std::hash::BuildHasher;
        (0..2)
            .map(|_| std::collections::hash_map::RandomState::new().hash_one(1) as u32)
            .collect()
    }

    pub fn now() -> u64 {
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|duration| duration.as_millis() as u64)
            .unwrap_or(0)
    }

    pub fn read_file(path: String) -> Result<String, String> {
        std::fs::read_to_string(path).map_err(|error| error.to_string())
    }

    pub fn environment() -> Vec<String> {
        std::env::vars().map(|(name, _)| name).collect()
    }

    pub fn exit(code: i32) {
        std::process::exit(code)
    }

    pub fn deep(depth: u64) -> u64 {
        if depth == 0 {
            return 0;
        }
        let inner = deep(std::hint::black_box(depth - 1));
        std::hint::black_box(inner) + 1
    }

    #[function("фыв-фыв")]
    pub fn custom() -> String {
        "a name of its own".to_string()
    }
}

#[cfg(test)]
mod tests {
    use super::test_module;
    use serde_json::{Value, json};

    struct Reply {
        status: u8,
        handle: u32,
        json: Vec<u8>,
        parts: Vec<(String, Vec<u8>)>,
    }

    fn envelope(name: &str, arguments: Value, parts: &[(&str, &[u8])]) -> Vec<u8> {
        let json = serde_json::to_vec(&arguments).unwrap();
        let mut bytes = Vec::new();
        for chunk in [name.as_bytes(), &json[..]] {
            bytes.extend_from_slice(&(chunk.len() as u32).to_le_bytes());
            bytes.extend_from_slice(chunk);
        }
        bytes.extend_from_slice(&(parts.len() as u32).to_le_bytes());
        for (name, data) in parts {
            bytes.extend_from_slice(&(name.len() as u32).to_le_bytes());
            bytes.extend_from_slice(name.as_bytes());
            bytes.extend_from_slice(&(data.len() as u32).to_le_bytes());
            bytes.extend_from_slice(data);
        }
        bytes
    }

    fn read(pointer: *mut u8) -> Reply {
        let length = unsafe { u32::from_le_bytes(*(pointer as *const [u8; 4])) } as usize;
        let bytes = unsafe { std::slice::from_raw_parts(pointer, length) }.to_vec();
        unsafe { test_module::spring_free(pointer, length) };
        let word = |at: usize| u32::from_le_bytes(bytes[at..at + 4].try_into().unwrap()) as usize;
        let status = bytes[4];
        let handle = word(5) as u32;
        let json_length = word(9);
        let json = bytes[13..13 + json_length].to_vec();
        let mut at = 13 + json_length;
        let count = word(at);
        at += 4;
        let mut parts = Vec::new();
        for _ in 0..count {
            let name_length = word(at);
            let name = String::from_utf8(bytes[at + 4..at + 4 + name_length].to_vec()).unwrap();
            at += 4 + name_length;
            let data_length = word(at);
            parts.push((name, bytes[at + 4..at + 4 + data_length].to_vec()));
            at += 4 + data_length;
        }
        assert_eq!(at, length);
        Reply {
            status,
            handle,
            json,
            parts,
        }
    }

    fn call(name: &str, arguments: Value, parts: &[(&str, &[u8])]) -> Reply {
        let bytes = envelope(name, arguments, parts);
        let pointer = unsafe { test_module::spring_alloc(bytes.len()) };
        unsafe { std::ptr::copy_nonoverlapping(bytes.as_ptr(), pointer, bytes.len()) };
        let reply = read(unsafe { test_module::spring_call(pointer, bytes.len()) });
        unsafe { test_module::spring_free(pointer, bytes.len()) };
        reply
    }

    fn json(reply: &Reply) -> Value {
        serde_json::from_slice(&reply.json).unwrap()
    }

    #[test]
    fn arguments_are_read_by_name_and_results_written_as_json() {
        let reply = call("add", json!({"b": 2, "a": 40}), &[]);
        assert_eq!(reply.status, 0);
        assert_eq!(json(&reply), json!(42));
        let reply = call("greet", json!({"person": {"name": "Ada", "age": 36}}), &[]);
        assert_eq!(json(&reply), json!({"text": "Hello, Ada!", "adult": true}));
    }

    #[test]
    fn bytes_travel_as_parts() {
        let reply = call("reverse", json!({}), &[("data", &[1, 2, 3])]);
        assert_eq!(reply.parts, vec![("result".to_string(), vec![3, 2, 1])]);
        let reply = call("checksum", json!({"seed": 7}), &[("data", &[1, 2])]);
        assert_eq!(json(&reply), json!(((7u32 * 31) + 1) * 31 + 2));
    }

    #[test]
    fn nothing_returns_an_empty_reply() {
        let reply = call("nothing", json!({}), &[]);
        assert_eq!(reply.status, 0);
        assert!(reply.json.is_empty());
        assert!(reply.parts.is_empty());
    }

    #[test]
    fn a_missing_optional_argument_is_none() {
        assert_eq!(json(&call("optional", json!({}), &[])), json!(10));
        assert_eq!(json(&call("optional", json!({"limit": 3}), &[])), json!(3));
    }

    #[test]
    fn an_err_is_the_calls_error() {
        let reply = call("divide", json!({"a": 1, "b": 0}), &[]);
        assert_eq!(reply.status, 1);
        assert_eq!(json(&reply), json!({"message": "division by zero"}));
    }

    #[test]
    fn a_wrong_argument_is_an_error_naming_it() {
        let reply = call("add", json!({"a": "one", "b": 2}), &[]);
        assert_eq!(reply.status, 1);
        assert!(json(&reply)["message"].as_str().unwrap().starts_with("argument `a`"));
        let reply = call("reverse", json!({}), &[]);
        assert_eq!(
            json(&reply),
            json!({"message": "the call has no binary part `data`"})
        );
    }

    #[test]
    fn an_unknown_function_has_its_own_status() {
        let reply = call("missing", json!({}), &[]);
        assert_eq!(reply.status, 5);
        assert_eq!(
            json(&reply),
            json!({"message": "the module has no function `missing`"})
        );
    }

    #[test]
    fn a_function_answers_to_its_own_name() {
        assert_eq!(json(&call("фыв-фыв", json!({}), &[])), json!("a name of its own"));
        assert_eq!(call("custom", json!({}), &[]).status, 5);
        assert_eq!(call("count", json!({}), &[]).status, 5);
    }

    #[test]
    fn a_stream_is_pulled_one_element_at_a_time() {
        let reply = call("count-to", json!({"limit": 2}), &[]);
        assert_eq!(reply.status, 2);
        let handle = reply.handle;
        let first = read(test_module::spring_next(handle));
        assert_eq!((first.status, json(&first)), (3, json!(1)));
        let second = read(test_module::spring_next(handle));
        assert_eq!((second.status, json(&second)), (3, json!(2)));
        assert_eq!(read(test_module::spring_next(handle)).status, 4);
        assert_eq!(read(test_module::spring_next(handle)).status, 1);
    }

    #[test]
    fn an_err_element_ends_the_stream() {
        let handle = call("countdown", json!({"from": 3, "fail_at": 2}), &[]).handle;
        assert_eq!(json(&read(test_module::spring_next(handle))), json!(3));
        let error = read(test_module::spring_next(handle));
        assert_eq!((error.status, json(&error)), (1, json!({"message": "failed at 2"})));
        assert_eq!(read(test_module::spring_next(handle)).status, 1);
    }

    #[test]
    fn a_closed_stream_computes_nothing_more() {
        let handle = call("count-to", json!({"limit": 5}), &[]).handle;
        assert_eq!(read(test_module::spring_next(handle)).status, 3);
        test_module::spring_close(handle);
        assert_eq!(read(test_module::spring_next(handle)).status, 1);
    }

    #[test]
    fn a_stream_of_bytes_sends_parts() {
        let handle = call("chunks", json!({"size": 2}), &[("data", &[1, 2, 3])]).handle;
        let first = read(test_module::spring_next(handle));
        assert_eq!(first.parts, vec![("result".to_string(), vec![1, 2])]);
        let second = read(test_module::spring_next(handle));
        assert_eq!(second.parts, vec![("result".to_string(), vec![3])]);
        assert_eq!(read(test_module::spring_next(handle)).status, 4);
        assert_eq!(call("chunks", json!({"size": 0}), &[("data", &[1])]).status, 1);
    }

    #[test]
    fn a_broken_envelope_is_an_error() {
        let pointer = unsafe { test_module::spring_alloc(3) };
        unsafe { std::ptr::write_bytes(pointer, 0, 3) };
        let reply = read(unsafe { test_module::spring_call(pointer, 3) });
        unsafe { test_module::spring_free(pointer, 3) };
        assert_eq!(reply.status, 1);
    }

    #[test]
    fn the_module_says_its_abi() {
        assert_eq!(test_module::spring_abi_version(), spring_ffi::ABI_VERSION);
    }
}
