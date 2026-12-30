//! What lib/services/desktop_dictation.dart calls: the TinyASR engine and the microphone.
//! Strings going out are UTF-8 JSON and are freed with `nl_string_free`.

use std::ffi::{CStr, CString, c_char, c_float, c_int, c_void};
use std::ptr::{null, null_mut};

// Brings the C API of the engine into this library.
use tinyasr as _;

unsafe extern "C" {
    fn tinyasr_load_file(asr: *const c_char, vad: *const c_char, err: *mut c_char, len: usize) -> *mut c_void;
    fn tinyasr_free(m: *mut c_void);
    fn tinyasr_set_threads(m: *mut c_void, n: u32);
    #[rustfmt::skip]
    fn tinyasr_session_new(m: *const c_void, lang: *const c_char, clock: *const c_void, beam: u32, low_cpu: c_int, err: *mut c_char, len: usize) -> *mut c_void;
    fn tinyasr_session_push(s: *mut c_void, pcm: *const c_float, n: usize) -> *const c_char;
    fn tinyasr_session_free(s: *mut c_void);
    fn tinyasr_file_new(m: *const c_void, lang: *const c_char, beam: u32, err: *mut c_char, len: usize) -> *mut c_void;
    fn tinyasr_file_push(f: *mut c_void, pcm: *const c_float, n: usize);
    fn tinyasr_file_finish(f: *mut c_void);
    fn tinyasr_file_next(f: *mut c_void) -> *const c_char;
    fn tinyasr_file_alternatives(f: *mut c_void) -> *const c_char;
    fn tinyasr_file_free(f: *mut c_void);

    fn mic_open() -> *mut c_void;
    fn mic_read(m: *mut c_void, out: *mut c_float, max: c_int) -> c_int;
    fn mic_close(m: *mut c_void);
}

fn text(s: *const c_char) -> String {
    if s.is_null() { String::new() } else { unsafe { CStr::from_ptr(s) }.to_string_lossy().into_owned() }
}

fn out(s: String) -> *mut c_char {
    CString::new(s).map_or(null_mut(), CString::into_raw)
}

/// The models, or null if the files can't be read.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_load(asr: *const c_char, vad: *const c_char) -> *mut c_void {
    let mut err = [0 as c_char; 512];
    let m = unsafe { tinyasr_load_file(asr, vad, err.as_mut_ptr(), err.len()) };
    if !m.is_null() {
        let cores = std::thread::available_parallelism().map_or(1, |n| n.get());
        unsafe { tinyasr_set_threads(m, (cores / 2).clamp(1, 4) as u32) };
    }
    m
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_free(m: *mut c_void) {
    unsafe { tinyasr_free(m) }
}

/// Live words; null if it can't start.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_session(m: *const c_void, lang: *const c_char) -> *mut c_void {
    let mut err = [0 as c_char; 512];
    unsafe { tinyasr_session_new(m, lang, null(), 0, 0, err.as_mut_ptr(), err.len()) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_push(s: *mut c_void, pcm: *const c_float, n: c_int) -> *mut c_char {
    out(text(unsafe { tinyasr_session_push(s, pcm, n as usize) }))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_session_free(s: *mut c_void) {
    unsafe { tinyasr_session_free(s) }
}

/// The full pass over a recording: [{"words":[...],"alts":[...]}, ...], or null.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_transcribe(m: *const c_void, lang: *const c_char, pcm: *const c_float, n: c_int) -> *mut c_char {
    let mut err = [0 as c_char; 512];
    unsafe {
        let f = tinyasr_file_new(m, lang, 0, err.as_mut_ptr(), err.len());
        if f.is_null() {
            return null_mut();
        }
        tinyasr_file_push(f, pcm, n as usize);
        tinyasr_file_finish(f);
        let mut pieces = Vec::new();
        loop {
            let words = tinyasr_file_next(f);
            if words.is_null() {
                break;
            }
            let words = text(words);
            pieces.push(format!("{{\"words\":{words},\"alts\":{}}}", text(tinyasr_file_alternatives(f))));
        }
        tinyasr_file_free(f);
        out(format!("[{}]", pieces.join(",")))
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_string_free(s: *mut c_char) {
    if !s.is_null() {
        drop(unsafe { CString::from_raw(s) });
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn nl_mic_open() -> *mut c_void {
    unsafe { mic_open() }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_mic_read(m: *mut c_void, pcm: *mut c_float, max: c_int) -> c_int {
    unsafe { mic_read(m, pcm, max) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nl_mic_close(m: *mut c_void) {
    unsafe { mic_close(m) }
}
