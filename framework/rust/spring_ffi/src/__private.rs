//! What the exports written by `#[spring_ffi::module]` call. Not an API:
//! it changes with the macro.

use std::alloc::Layout;
use std::cell::RefCell;
use std::collections::HashMap;
use std::ptr::NonNull;
use std::sync::Once;

pub use crate::envelope::{Reply, Request, Status};

/// `spring_abi_version`: the ABI the module speaks.
pub fn abi_version() -> i32 {
    crate::ABI_VERSION
}

/// `spring_alloc`: room for [length] bytes the host writes a call into.
///
/// # Safety
///
/// The host frees it with [free] and the same length.
pub unsafe fn alloc(length: usize) -> *mut u8 {
    if length == 0 {
        return NonNull::dangling().as_ptr();
    }
    let layout = Layout::from_size_align(length, 1).expect("a length the memory can hold");
    let pointer = unsafe { std::alloc::alloc(layout) };
    if pointer.is_null() {
        std::alloc::handle_alloc_error(layout);
    }
    pointer
}

/// `spring_free`: gives back what [alloc] gave or a reply the host has
/// read.
///
/// # Safety
///
/// [pointer] and [length] are those of one allocation, freed once.
pub unsafe fn free(pointer: *mut u8, length: usize) {
    if length == 0 || pointer.is_null() {
        return;
    }
    unsafe { std::alloc::dealloc(pointer, Layout::from_size_align_unchecked(length, 1)) }
}

/// `spring_call`: reads the call at [pointer], runs [dispatch] on it and
/// returns the reply's address.
///
/// # Safety
///
/// [pointer] holds [length] bytes the host wrote.
pub unsafe fn call(
    pointer: *const u8,
    length: usize,
    dispatch: fn(&mut Request) -> Reply,
) -> *mut u8 {
    install_panic_hook();
    let bytes = if length == 0 {
        &[][..]
    } else {
        unsafe { std::slice::from_raw_parts(pointer, length) }
    };
    let reply = match Request::decode(bytes) {
        Ok(mut request) => dispatch(&mut request),
        Err(message) => Reply::error(message),
    };
    send(reply)
}

type Elements = Box<dyn Iterator<Item = Reply>>;

struct Streams {
    next: u32,
    open: HashMap<u32, Elements>,
}

thread_local! {
    static STREAMS: RefCell<Streams> = RefCell::new(Streams {
        next: 1,
        open: HashMap::new(),
    });
}

/// Opens a stream of [elements] (each an ok or an error reply) and returns
/// the reply that hands its handle to the host. Nothing is computed until
/// the host pulls.
pub fn stream<I>(elements: I) -> Reply
where
    I: Iterator<Item = Reply> + 'static,
{
    STREAMS.with(|streams| {
        let mut streams = streams.borrow_mut();
        let handle = streams.next;
        streams.next = streams.next.checked_add(1).unwrap_or(1);
        streams.open.insert(handle, Box::new(elements));
        Reply::stream(handle)
    })
}

/// `spring_next`: computes the next element of the stream [handle]. The
/// end and an error close the stream.
pub fn next(handle: u32) -> *mut u8 {
    install_panic_hook();
    let elements = STREAMS.with(|streams| streams.borrow_mut().open.remove(&handle));
    let Some(mut elements) = elements else {
        return send(Reply::error(format!("the module has no open stream {handle}")));
    };
    let reply = match elements.next() {
        None => Reply::end(),
        Some(reply) if reply.status == Status::Ok => {
            STREAMS.with(|streams| streams.borrow_mut().open.insert(handle, elements));
            Reply {
                status: Status::Item,
                ..reply
            }
        }
        Some(reply) => reply,
    };
    send(reply)
}

/// `spring_close`: drops the stream [handle], so its other elements are
/// never computed.
pub fn close(handle: u32) {
    STREAMS.with(|streams| streams.borrow_mut().open.remove(&handle));
}

fn send(reply: Reply) -> *mut u8 {
    Box::into_raw(reply.encode().into_boxed_slice()) as *mut u8
}

fn install_panic_hook() {
    static INSTALLED: Once = Once::new();
    INSTALLED.call_once(|| {
        std::panic::set_hook(Box::new(|info| report_panic(&info.to_string())));
    });
}

#[cfg(target_family = "wasm")]
fn report_panic(text: &str) {
    #[link(wasm_import_module = "spring_ffi")]
    unsafe extern "C" {
        #[link_name = "panic"]
        fn host_panic(pointer: *const u8, length: usize);
    }
    unsafe { host_panic(text.as_ptr(), text.len()) }
}

#[cfg(not(target_family = "wasm"))]
fn report_panic(text: &str) {
    eprintln!("{text}");
}
