#ifndef NATIVE_H
#define NATIVE_H

#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

/**
 * Callback для `work_sum_start`: прогресс в процентах и результат.
 * Результат имеет смысл, только когда `progress == 100`.
 */
typedef void (*WorkCallback)(int64_t progress, int64_t result);

/**
 * Складывает два числа.
 */
int64_t native_add(int64_t a, int64_t b);

/**
 * Возвращает "Привет, <name>!". Строку освободить через `native_free_string`.
 *
 * # Safety
 * `name` — валидная C-строка в UTF-8.
 */
char *native_greet(const char *name);

/**
 * Освобождает строку из `native_greet`.
 *
 * # Safety
 * `s` получена из `native_greet` и ещё не освобождена.
 */
void native_free_string(char *s);

/**
 * Прибавляет `delta` и возвращает новое значение.
 */
int64_t counter_add_renamed(int64_t delta);

/**
 * Сбрасывает счётчик в 0 и возвращает 0.
 */
int64_t counter_reset(void);

/**
 * Текущее значение.
 */
int64_t counter_value(void);

/**
 * Считает сумму 1..=n и ждёт `ms` миллисекунд, будто считает долго.
 * Блокирует поток, из которого её вызвали.
 */
int64_t work_sum(int64_t n,
                 int64_t ms);

/**
 * Запускает подсчёт в новом потоке Rust и сразу возвращается.
 * `callback` вызывается из этого потока: 0, 25, 50, 75 и 100 с результатом.
 */
void work_sum_start(int64_t n,
                    int64_t ms,
                    WorkCallback callback);

#endif  /* NATIVE_H */
