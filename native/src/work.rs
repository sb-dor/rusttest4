//! Долгая работа: обычная функция и функция со своим потоком и callback.
use std::{thread, time::Duration};

/// Считает сумму 1..=n и ждёт `ms` миллисекунд, будто считает долго.
/// Блокирует поток, из которого её вызвали.
#[unsafe(no_mangle)]
pub extern "C" fn work_sum(n: i64, ms: i64) -> i64 {
    thread::sleep(Duration::from_millis(ms as u64));
    (1..=n).sum()
}

/// Callback для `work_sum_start`: прогресс в процентах и результат.
/// Результат имеет смысл, только когда `progress == 100`.
pub type WorkCallback = extern "C" fn(progress: i64, result: i64);

/// Запускает подсчёт в новом потоке Rust и сразу возвращается.
/// `callback` вызывается из этого потока: 0, 25, 50, 75 и 100 с результатом.
#[unsafe(no_mangle)]
pub extern "C" fn work_sum_start(n: i64, ms: i64, callback: WorkCallback) {
    thread::spawn(move || {
        for progress in [0, 25, 50, 75] {
            callback(progress, 0);
            thread::sleep(Duration::from_millis(ms as u64 / 4));
        }
        callback(100, (1..=n).sum());
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sum() {
        assert_eq!(work_sum(100, 0), 5050);
    }
}