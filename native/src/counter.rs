use std::sync::atomic::{AtomicI64, Ordering};

/// Счётчик живёт в Rust, пока работает приложение.
static COUNTER: AtomicI64 = AtomicI64::new(0);

/// Прибавляет `delta` и возвращает новое значение.
#[unsafe(no_mangle)]
pub extern "C" fn counter_add_renamed(delta: i64) -> i64 {
    COUNTER.fetch_add(delta, Ordering::SeqCst) + delta
}

/// Сбрасывает счётчик в 0 и возвращает 0.
#[unsafe(no_mangle)]
pub extern "C" fn counter_reset() -> i64 {
    COUNTER.store(0, Ordering::SeqCst);
    0
}

/// Текущее значение.
#[unsafe(no_mangle)]
pub extern "C" fn counter_value() -> i64 {
    COUNTER.load(Ordering::SeqCst)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn add_and_reset() {
        counter_reset();
        assert_eq!(counter_add_renamed(5), 5);
        assert_eq!(counter_add_renamed(-2), 3);
        assert_eq!(counter_value(), 3);
        assert_eq!(counter_reset(), 0);
    }
}