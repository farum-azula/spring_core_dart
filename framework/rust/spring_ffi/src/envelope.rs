use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::{Map, Value};

use crate::Bytes;

/// The status byte of a reply.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Status {
    /// The call's result.
    Ok = 0,
    /// The call's error, or a stream's: `{"message": "…"}`.
    Error = 1,
    /// A stream was opened; its handle is in the reply.
    Stream = 2,
    /// One element of a stream.
    Item = 3,
    /// The stream has no more elements.
    End = 4,
    /// The module has no function of the call's name.
    Unknown = 5,
}

/// A call the host sent: the function's name, its JSON arguments by
/// parameter name and its binary parts by name.
#[derive(Debug)]
pub struct Request {
    pub function: String,
    arguments: Map<String, Value>,
    parts: Vec<(String, Vec<u8>)>,
}

impl Request {
    /// Reads the envelope of a call (see `docs/abi.md`): the name, the JSON
    /// and the parts, each length a little-endian `u32`.
    pub fn decode(bytes: &[u8]) -> Result<Request, String> {
        let mut reader = Reader { bytes, offset: 0 };
        let function = String::from_utf8(reader.chunk()?.to_vec())
            .map_err(|_| "the function's name is not UTF-8".to_string())?;
        let json = reader.chunk()?;
        let arguments = if json.is_empty() {
            Map::new()
        } else {
            match serde_json::from_slice::<Value>(json) {
                Ok(Value::Object(map)) => map,
                Ok(_) => return Err("the arguments are not a JSON object".to_string()),
                Err(error) => return Err(format!("the arguments are not JSON: {error}")),
            }
        };
        let count = reader.u32()?;
        let mut parts = Vec::new();
        for _ in 0..count {
            let name = String::from_utf8(reader.chunk()?.to_vec())
                .map_err(|_| "a part's name is not UTF-8".to_string())?;
            let data = reader.chunk()?.to_vec();
            parts.push((name, data));
        }
        if reader.offset != bytes.len() {
            return Err("the call has bytes after its last part".to_string());
        }
        Ok(Request {
            function,
            arguments,
            parts,
        })
    }

    /// The binary part [name], taken out of the call.
    pub fn part(&mut self, name: &str) -> Result<Bytes, String> {
        match self.parts.iter().position(|(part, _)| part == name) {
            Some(index) => Ok(Bytes(self.parts.swap_remove(index).1)),
            None => Err(format!("the call has no binary part `{name}`")),
        }
    }

    /// The JSON argument [name], read as a `T`; a missing argument is
    /// `null` (so an `Option` is `None`).
    pub fn json<T: DeserializeOwned>(&mut self, name: &str) -> Result<T, String> {
        let value = self.arguments.remove(name).unwrap_or(Value::Null);
        serde_json::from_value(value).map_err(|error| format!("argument `{name}`: {error}"))
    }
}

struct Reader<'a> {
    bytes: &'a [u8],
    offset: usize,
}

impl<'a> Reader<'a> {
    fn u32(&mut self) -> Result<usize, String> {
        let end = self.offset + 4;
        if end > self.bytes.len() {
            return Err("the call ends inside a length".to_string());
        }
        let mut word = [0u8; 4];
        word.copy_from_slice(&self.bytes[self.offset..end]);
        self.offset = end;
        Ok(u32::from_le_bytes(word) as usize)
    }

    fn chunk(&mut self) -> Result<&'a [u8], String> {
        let length = self.u32()?;
        let end = self
            .offset
            .checked_add(length)
            .filter(|end| *end <= self.bytes.len())
            .ok_or_else(|| "the call ends inside a value".to_string())?;
        let chunk = &self.bytes[self.offset..end];
        self.offset = end;
        Ok(chunk)
    }
}

/// What goes back to the host: a status, a stream's handle, JSON and
/// binary parts.
#[derive(Debug)]
pub struct Reply {
    pub status: Status,
    pub handle: u32,
    pub json: Vec<u8>,
    pub parts: Vec<(String, Vec<u8>)>,
}

impl Reply {
    /// A result with nothing in it (a function returning `()`).
    pub fn empty() -> Reply {
        Reply {
            status: Status::Ok,
            handle: 0,
            json: Vec::new(),
            parts: Vec::new(),
        }
    }

    /// A result of bytes: the part `result`.
    pub fn bytes(bytes: Bytes) -> Reply {
        Reply {
            parts: vec![("result".to_string(), bytes.0)],
            ..Reply::empty()
        }
    }

    /// A result as JSON; a value serde cannot write is an error.
    pub fn json<T: Serialize + ?Sized>(value: &T) -> Reply {
        match serde_json::to_vec(value) {
            Ok(json) => Reply {
                json,
                ..Reply::empty()
            },
            Err(error) => Reply::error(format!("the result is not JSON: {error}")),
        }
    }

    /// The call's error, with its text.
    pub fn error(message: impl Into<String>) -> Reply {
        Reply::message(Status::Error, message.into())
    }

    /// The answer to a call of a function the module does not have.
    pub fn unknown(function: &str) -> Reply {
        Reply::message(
            Status::Unknown,
            format!("the module has no function `{function}`"),
        )
    }

    /// A stream opened under [handle].
    pub fn stream(handle: u32) -> Reply {
        Reply {
            status: Status::Stream,
            handle,
            ..Reply::empty()
        }
    }

    /// The end of a stream.
    pub fn end() -> Reply {
        Reply {
            status: Status::End,
            ..Reply::empty()
        }
    }

    fn message(status: Status, message: String) -> Reply {
        let json = serde_json::to_vec(&serde_json::json!({ "message": message }))
            .unwrap_or_else(|_| b"{}".to_vec());
        Reply {
            status,
            handle: 0,
            json,
            parts: Vec::new(),
        }
    }

    /// The reply's bytes (see `docs/abi.md`): its whole length first, so
    /// the host knows what to read and to free.
    pub fn encode(&self) -> Vec<u8> {
        let mut length = 4 + 1 + 4 + 4 + self.json.len() + 4;
        for (name, data) in &self.parts {
            length += 4 + name.len() + 4 + data.len();
        }
        let mut bytes = Vec::with_capacity(length);
        bytes.extend_from_slice(&(length as u32).to_le_bytes());
        bytes.push(self.status as u8);
        bytes.extend_from_slice(&self.handle.to_le_bytes());
        bytes.extend_from_slice(&(self.json.len() as u32).to_le_bytes());
        bytes.extend_from_slice(&self.json);
        bytes.extend_from_slice(&(self.parts.len() as u32).to_le_bytes());
        for (name, data) in &self.parts {
            bytes.extend_from_slice(&(name.len() as u32).to_le_bytes());
            bytes.extend_from_slice(name.as_bytes());
            bytes.extend_from_slice(&(data.len() as u32).to_le_bytes());
            bytes.extend_from_slice(data);
        }
        bytes
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn envelope(name: &str, json: &str, parts: &[(&str, &[u8])]) -> Vec<u8> {
        let mut bytes = Vec::new();
        for chunk in [name.as_bytes(), json.as_bytes()] {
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

    #[test]
    fn a_call_is_read_with_its_arguments_and_parts() {
        let bytes = envelope("blur", r#"{"sigma":1.5}"#, &[("picture", &[1, 2, 3])]);
        let mut request = Request::decode(&bytes).unwrap();
        assert_eq!(request.function, "blur");
        assert_eq!(request.json::<f32>("sigma").unwrap(), 1.5);
        assert_eq!(request.part("picture").unwrap().0, vec![1, 2, 3]);
        assert!(request.part("picture").is_err());
    }

    #[test]
    fn a_missing_argument_is_null() {
        let mut request = Request::decode(&envelope("f", "", &[])).unwrap();
        assert_eq!(request.json::<Option<i32>>("limit").unwrap(), None);
        assert!(request.json::<i32>("limit").is_err());
    }

    #[test]
    fn a_cut_envelope_is_refused() {
        let bytes = envelope("blur", "{}", &[("picture", &[1, 2, 3])]);
        for end in 0..bytes.len() {
            assert!(Request::decode(&bytes[..end]).is_err(), "cut at {end}");
        }
        let mut longer = bytes.clone();
        longer.push(0);
        assert!(Request::decode(&longer).is_err());
    }

    #[test]
    fn arguments_that_are_no_object_are_refused() {
        assert!(Request::decode(&envelope("f", "[1]", &[])).is_err());
        assert!(Request::decode(&envelope("f", "{", &[])).is_err());
    }

    #[test]
    fn a_reply_starts_with_its_length() {
        let reply = Reply::bytes(Bytes(vec![7, 8]));
        let bytes = reply.encode();
        assert_eq!(u32::from_le_bytes(bytes[0..4].try_into().unwrap()) as usize, bytes.len());
        assert_eq!(bytes[4], Status::Ok as u8);
        assert_eq!(&bytes[bytes.len() - 2..], &[7, 8]);
    }

    #[test]
    fn an_error_carries_its_message_as_json() {
        let reply = Reply::error("no picture");
        assert_eq!(reply.status, Status::Error);
        assert_eq!(
            String::from_utf8(reply.json).unwrap(),
            r#"{"message":"no picture"}"#
        );
    }
}
