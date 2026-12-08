use std::ffi::{CStr, CString, c_char};

/// Складывает два числа.
#[unsafe(no_mangle)]
pub extern "C" fn native_add(a: i64, b: i64) -> i64 {
    a + b
}

/// Возвращает "Привет, <name>!". Строку освободить через `native_free_string`.
///
/// # Safety
/// `name` — валидная C-строка в UTF-8.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn native_greet(name: *const c_char) -> *mut c_char {
    let name = unsafe { CStr::from_ptr(name) }.to_string_lossy();
    CString::new(format!("Привет, {name}!")).unwrap().into_raw()
}

/// Освобождает строку из `native_greet`.
///
/// # Safety
/// `s` получена из `native_greet` и ещё не освобождена.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn native_free_string(s: *mut c_char) {
    if !s.is_null() {
        drop(unsafe { CString::from_raw(s) });
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn add_works() {
        assert_eq!(super::native_add(2, 40), 42);
    }
}