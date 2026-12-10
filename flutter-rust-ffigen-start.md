# Flutter + Rust через cbindgen + ffigen: приложение с нуля

> 🇷🇺 Русский · 🇬🇧 [English version](flutter-rust-ffigen-start.en.md)

Это пошаговая инструкция: от пустой папки до Flutter-приложения, в котором кнопка вызывает Rust-функцию. Rust пишете вы, а C-заголовок и Dart-привязки генерируются автоматически.

> **Проверено 7 декабря 2026** на macOS (Apple Silicon): Flutter 3.50.2, Dart 3.14.2, cargo 1.100, cbindgen 0.29.4, ffigen 23.0.0, hooks / code_assets 2.2.0.
> Прошли `cargo test`, `flutter test` (2 теста), `flutter analyze`, `flutter build macos --debug`, `flutter build ios --simulator --debug` (x86_64 + arm64) и `flutter build ios --debug --no-codesign`.
> **Android** проверен на эмуляторе arm64 (Android 13). `flutter build apk --debug` кладёт в APK `libnative.so` под arm64-v8a, armeabi-v7a и x86_64. На `flutter run` нажатия на кнопки вызывают Rust, ошибок в логах нет.
> **Не проверено:** Windows, Linux и реальное Android-устройство. Код для них есть, но я его не запускал.

---

## Установка: вручную или через mise

Что нужно проекту:
- Flutter;
- Rust (через `rustup`) с таргетами под ваши платформы;
- cbindgen.

Системные вещи ставятся отдельно, по таблице «Перед запуском» ниже: Xcode (macOS/iOS), Android Studio с NDK (Android), Visual Studio с C++ (Windows), libclang (Linux, для ffigen).

Есть два способа:
- **вручную** — команды в шаге 1;
- **через [mise](https://mise.jdx.dev)**, описано ниже. Версии записаны в `mise.toml` в корне проекта, и каждый, кто клонирует проект, ставит всё одной командой `mise install`.

### Через mise

1. Установите mise (один раз на компьютер):
   ```bash
   brew install mise
   ```
   Без Homebrew (Linux): `curl https://mise.run | sh`. Затем подключите mise к shell, чтобы инструменты из `mise.toml` были в `PATH`:
   ```bash
   echo 'eval "$(mise activate zsh)"' >> ~/.zshrc
   ```
2. Положите `mise.toml` в корень проекта, рядом с `pubspec.yaml`:
   ```toml
   # Всё, что нужно проекту: mise trust && mise install
   # https://mise.jdx.dev

   [tools]
   flutter = "3.50.2"
   # Rust ставится через rustup; targets — платформы, под которые собираем.
   rust = { version = "stable", targets = [
     "aarch64-apple-darwin", "x86_64-apple-darwin",                  # macOS
     "aarch64-apple-ios", "aarch64-apple-ios-sim", "x86_64-apple-ios", # iOS
     "aarch64-linux-android", "armv7-linux-androideabi", "x86_64-linux-android", # Android
   ] }
   "cargo:cbindgen" = "0.29.4"

   [tasks.gen]
   description = "cbindgen + ffigen: обновить native.h и native_bindings.g.dart"
   run = "dart run tool/ffigen.dart"

   [tasks.test]
   description = "Тесты Rust и Flutter"
   run = ["cargo test --manifest-path native/Cargo.toml", "flutter test"]

   [tasks.check]
   description = "analyze + тесты"
   depends = ["test"]
   run = "flutter analyze"
   ```
3. Разрешите mise читать этот файл и поставьте всё:
   ```bash
   mise trust
   ```
   ```bash
   mise install
   ```
4. Работайте как обычно. Задачи из `mise.toml`:
   ```bash
   mise run gen
   ```
   ```bash
   mise run check
   ```
   В shell с подключённым mise `flutter run -d macos` работает как обычно. Без подключения: `mise exec -- flutter run -d macos`.

**Что делает каждая строка `[tools]`:**
- **`flutter = "3.50.2"`** скачивает Flutter SDK в `~/.local/share/mise/installs/flutter/3.50.2/`. В проверке скачивалось 2,1 ГБ, на диске это 4 ГБ.
- **`rust = { version = "stable", targets = [...] }`.** mise вызывает `rustup`, а если его нет, сначала ставит сам. rustup ставит toolchain `stable` и все перечисленные таргеты в обычный `~/.rustup`. Оставьте в `targets` только нужные платформы. Для Windows и Linux добавьте их таргеты из таблицы «Перед запуском».
- **`"cargo:cbindgen" = "0.29.4"`** собирает cbindgen через `cargo install` в каталог mise. В проверке это заняло 18 с.

**Подводные камни (проверено):**
- **Первая установка долгая.** Rust с 8 таргетами ставился около 11 минут, почти всё время ушло на скачивание. Дальше `mise install` срабатывает мгновенно.
- **`mise exec` и `mise run` сами доустанавливают недостающее.** В проверке `mise exec` скачал Flutter из `mise.toml`, хотя глобальный Flutter уже был. Если Flutter у вас уже стоит и второй не нужен, уберите строку `flutter` из `mise.toml`. Удалить лишний: `mise uninstall flutter@3.50.2`.
- **Почему `stable`, а не точная версия Rust.** mise задаёт `RUSTUP_TOOLCHAIN`, а hook запускает cargo в окружении, в котором запущен Flutter. Вне mise, например из IDE без подключения mise, rustup берёт toolchain по умолчанию (`rustup default`, обычно `stable`). С `stable` это тот же toolchain, и таргеты, поставленные через mise, видны и без mise. Проверено: `rustup target list --installed` вне mise показывает их все. Если же зафиксировать, например, `"1.100.0"`, то вне mise hook возьмёт другой toolchain без таргетов и упадёт с `can't find crate for std`.
- **IDE про mise не знает.** В Android Studio или VS Code укажите путь к Flutter SDK из этой команды:
  ```bash
  mise where flutter
  ```
- **Старый глобальный cbindgen перекрывает версию из mise.** Если cbindgen уже стоял через `cargo install`, он лежит в `~/.cargo/bin`, а эта папка в `PATH` раньше папки mise. Проверено: `mise exec -- which cbindgen` показал `~/.cargo/bin/cbindgen`. Чтобы работала версия из `mise.toml`, удалите старый:
  ```bash
  cargo uninstall cbindgen
  ```
- **Xcode, Android Studio, NDK и Visual Studio mise не ставит.** Их по-прежнему ставите сами.

> **Проверено** на копии проекта (mise 2026.11.16, macOS Apple Silicon):
> - `mise install` поставил Flutter 3.50.2, Rust stable с 8 таргетами и cbindgen 0.29.4;
> - `mise run gen` сгенерировал привязки;
> - `mise run check`: `cargo test` (2 теста), `flutter test`, `flutter analyze` без замечаний;
> - `mise exec -- flutter build macos --release` собрал `native.framework` под x86_64 и arm64.
>
> **Не проверено:** mise на Linux и Windows, запуск из IDE.

---

## Перед запуском: что нужно под каждую платформу

**Rust собирается отдельно под каждую платформу, куда вы запускаете приложение.** Для каждой нужен свой Rust-таргет: заранее собранная стандартная библиотека Rust (`std`) под эту платформу. `rustup` ставит её только для вашего компьютера, остальные таргеты вы добавляете сами через `rustup target add`. Если нужного таргета нет, сборка падает с ошибкой `can't find crate for std ... target may not be installed` (подробный разбор — в разделе 9).

Поэтому перед `flutter run` под новую платформу установите то, что нужно **именно ей**:

| Куда запускаете | Где можно собирать | Rust-таргеты (`rustup target add ...`) | Что ещё нужно | Команда |
| --- | --- | --- | --- | --- |
| macOS | только на Mac | `aarch64-apple-darwin` (на Apple Silicon уже стоит); для release ещё `x86_64-apple-darwin` | Xcode | `flutter run -d macos` |
| iPhone | только на Mac | `aarch64-apple-ios` | Xcode, подпись (Apple ID) | `flutter run -d <iPhone>` |
| iOS-симулятор | только на Mac | `aarch64-apple-ios-sim` **и** `x86_64-apple-ios` (нужны оба) | Xcode | `flutter run -d <симулятор>` |
| Android (устройство или эмулятор) | на любой ОС | `aarch64-linux-android armv7-linux-androideabi x86_64-linux-android` (ставьте все три) | NDK: Android Studio → SDK Manager → SDK Tools → NDK | `flutter run -d <android>`, `flutter build apk` |
| Windows | только на Windows | `x86_64-pc-windows-msvc` (на Windows x64 уже стоит); для ARM-ноутбуков `aarch64-pc-windows-msvc` | Visual Studio с «Desktop development with C++» | `flutter run -d windows` |
| Linux | только на Linux | `x86_64-unknown-linux-gnu` (на Linux x64 уже стоит) | то, что Flutter требует для Linux (`clang cmake ninja-build pkg-config libgtk-3-dev`); для ffigen ещё `libclang-dev` | `flutter run -d linux` |
| Web | — | — | **не работает** через FFI (раздел 10) | — |

Проверено для macOS, iOS и Android (эмулятор). Windows и Linux я не запускал.

Какие таргеты уже стоят:

```bash
rustup target list --installed
```

Какие устройства видит Flutter (имя из колонки `-d`):

```bash
flutter devices
```

### Android: порядок запуска (проверено)

Проверено на `rusttest3`, сделанном по этой инструкции: эмулятор arm64, Android 13.

1. Rust-таргеты, один раз:
   ```bash
   rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
   ```
2. NDK. Проверить, что он есть (macOS):
   ```bash
   ls ~/Library/Android/sdk/ndk
   ```
   Если папки нет, поставьте NDK через Android Studio → SDK Manager → SDK Tools → NDK (Side by side).
3. Эмулятор. Посмотреть список и запустить нужный:
   ```bash
   flutter emulators
   ```
   ```bash
   flutter emulators --launch <id>
   ```
   Если пишет `The Android emulator exited with code 1`, сначала проверьте `adb devices`. Часто эмулятор уже запущен, а второй экземпляр того же AVD не стартует (так было в проверке, текст ошибки: `Running multiple emulators with the same AVD`). Тогда просто запускайте приложение на уже работающем.
4. Запуск. Имя устройства берётся из `flutter devices`, например `emulator-5554`:
   ```bash
   flutter run -d emulator-5554
   ```
   Первая Android-сборка долгая: Gradle плюс cargo. `flutter build apk --debug` в проверке занял около 1 мин 45 с.
5. Проверить, что Rust попал в APK:
   ```bash
   unzip -l build/app/outputs/flutter-apk/app-debug.apk | grep libnative
   ```
   Должно быть три строки: `lib/arm64-v8a/`, `lib/armeabi-v7a/` и `lib/x86_64/libnative.so`. В проверке все шесть функций экспортированы, а выравнивание сегментов — 16 КБ (`0x4000`), как требует Google Play.

---

## 0. Как это устроено

```
native/src/lib.rs                 ← вы пишете Rust: #[unsafe(no_mangle)] pub extern "C" fn ...
      │ cbindgen                    (запускаете вы: dart run tool/ffigen.dart)
      ▼
native/include/native.h           ← C-заголовок, сгенерирован
      │ ffigen                      (тот же скрипт)
      ▼
lib/src/native_bindings.g.dart    ← Dart @Native-функции, сгенерированы
      │
lib/src/native.dart               ← ваша обёртка: int/String снаружи, указатели внутри
      │
lib/main.dart                     ← UI вызывает Native.add(...)

hook/build.dart                   ← запускается САМ при flutter run/build/test:
                                     cargo build под нужную платформу → libnative.so/.dylib/.dll
```

Нужно помнить два правила:
1. **Поменяли сигнатуру Rust-функции** (добавили, переименовали, изменили типы)? Запустите `dart run tool/ffigen.dart`.
2. **Поменяли только тело функции?** Ничего запускать не нужно: hook сам пересоберёт Rust при `flutter run`. Hot reload Rust не пересобирает, нужен полный перезапуск.

---

## 1. Установка инструментов (один раз)

Всё из этого шага, кроме Xcode и NDK, можно поставить одной командой через mise: см. «Установка: вручную или через mise» в начале файла.

Rust: https://rustup.rs

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

cbindgen (Rust → C-заголовок):

```bash
cargo install cbindgen
```

libclang для ffigen. На macOS нужны Xcode и Command Line Tools:

```bash
xcode-select --install
```

На Linux: `sudo apt-get install libclang-dev`. На Windows: Visual Studio с «Desktop development with C++» и `winget install -e --id LLVM.LLVM`.

Rust-таргеты для мобильных платформ. Ставьте только те, под которые собираете:

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
```

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
```

Для Android также нужен NDK: Android Studio → SDK Manager → SDK Tools → NDK (Side by side).

Для release-сборки macOS. Она собирается сразу под Apple Silicon и Intel, поэтому нужны оба таргета. Один из них, под ваш Mac, уже стоит:

```bash
rustup target add aarch64-apple-darwin x86_64-apple-darwin
```

Проверка:

```bash
cargo --version && cbindgen --version && flutter --version
```

---

## 2. Создать проект

```bash
flutter create --org dev.example rusttest4
```

```bash
cd rusttest4
```

Зависимости. `ffi` нужен для строк и `calloc`, `hooks` и `code_assets` для сборки Rust, а `ffigen` ставится только в dev, потому что нужен только вам для генерации:

```bash
flutter pub add ffi hooks code_assets dev:ffigen
```

Rust-библиотека в папке `native/`. Флаг `--vcs none` обязателен, иначе cargo создаст вложенный `.git` внутри проекта:

```bash
cargo new --lib --vcs none native
```

Папки для hook-а и генератора:

```bash
mkdir -p hook tool
```

Чтобы не коммитить сборку Rust:

```bash
printf '\n# Rust\n/native/target/\n' >> .gitignore
```

Итоговая структура (Flutter-папки `android/ ios/ macos/ ...` не показаны):

```
rusttest4/
├── native/
│   ├── Cargo.toml
│   ├── build.rs
│   ├── cbindgen.toml
│   ├── include/native.h          (сгенерируется)
│   └── src/lib.rs
├── tool/ffigen.dart
├── hook/build.dart
├── lib/
│   ├── main.dart
│   └── src/
│       ├── native.dart
│       └── native_bindings.g.dart (сгенерируется)
└── test/widget_test.dart
```

---

## 3. Rust

### `native/Cargo.toml` (заменить целиком)

```toml
[package]
name = "native"
version = "0.1.0"
edition = "2024"

[lib]
crate-type = ["cdylib"]

[profile.release]
strip = true
```

- `crate-type = ["cdylib"]`: собрать динамическую библиотеку (`libnative.so`, `libnative.dylib`, `native.dll`), а не Rust-библиотеку.
- Имя `native` превратится в имя файла: `libnative.dylib`.

### `native/src/lib.rs` (заменить целиком)

```rust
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
```

- `#[unsafe(no_mangle)]` оставляет имя функции как есть, чтобы Dart её нашёл. В edition 2024 так и пишется; в edition 2021 было `#[no_mangle]`.
- `extern "C"` включает соглашение о вызовах C, единственное, которое понимает FFI.
- Строки: Rust выделяет память (`into_raw`), значит Rust её и освобождает (`native_free_string`). Правило **«кто выделил, тот и освобождает»** — главное в FFI.
- `///`-комментарии пройдут через `.h` и окажутся в Dart как документация.

### Вариант: функции в отдельных файлах (`pub mod`)

Когда функций становится много, держать всё в `lib.rs` неудобно. Код раскладывают по файлам, а `lib.rs` только перечисляет их. Каждый файл — это модуль Rust, и он подключается строкой `pub mod <имя файла без .rs>;`.

```
native/src/
├── lib.rs       ← только список модулей
├── simple.rs    ← native_add, native_greet, native_free_string
├── counter.rs   ← counter_add, counter_reset, counter_value
└── work.rs      ← work_sum, work_sum_start (долгие функции)
```

#### `native/src/lib.rs` (заменить целиком)

```rust
pub mod simple;
pub mod counter;
pub mod work;
```

#### `native/src/simple.rs` (новый файл)

Это весь код `lib.rs` из блока выше без изменений: `use std::ffi::...`, три функции и `mod tests`.

#### `native/src/counter.rs` (новый файл)

```rust
use std::sync::atomic::{AtomicI64, Ordering};

/// Счётчик живёт в Rust, пока работает приложение.
static COUNTER: AtomicI64 = AtomicI64::new(0);

/// Прибавляет `delta` и возвращает новое значение.
#[unsafe(no_mangle)]
pub extern "C" fn counter_add(delta: i64) -> i64 {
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
        assert_eq!(counter_add(5), 5);
        assert_eq!(counter_add(-2), 3);
        assert_eq!(counter_value(), 3);
        assert_eq!(counter_reset(), 0);
    }
}
```

`AtomicI64` вместо обычной переменной: изменяемый `static` в Rust требует `unsafe`, а атомик безопасен даже при вызовах из нескольких изолятов.

**`counter_add` принимает шаг, а не новое значение.** `counter_add(1)` прибавляет 1 и возвращает результат. Если написать `counter_add(_counter + 1)`, счётчик растёт как 1, 3, 7, 15… Это реальный случай: так было в тестовом проекте, пока его не проверили на эмуляторе.

#### `native/src/work.rs` (новый файл): долгие функции и асинхронность

**Вызов через FFI всегда синхронный.** `@Native`-функция не может вернуть `Future`. Пока Rust работает, isolate, который его вызвал, ждёт. Во Flutter это UI, поэтому вызов на 300 мс — это около 18 пропущенных кадров. Асинхронность делается вокруг вызова:

| Способ | Когда подходит |
| --- | --- |
| Обычный вызов | функция быстрая, микросекунды: `native_add`, `counter_add` |
| `Isolate.run(() => raw.work_sum(n, ms))` | одна долгая функция, результат приходит один раз. Так делает frustbite |
| Поток в Rust + `NativeCallable.listener` | нужен прогресс или много событий: Rust сам запускает поток и зовёт Dart-callback |

```rust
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
```

**В `tool/ffigen.dart` добавьте в `Visitor` строку**, чтобы ffigen создал именованный тип callback-а (`WorkCallbackFunction`):

```dart
typealias: (node) => node.isIncluded = TypealiasInclude.ifUsed,
```

`= true` здесь не скомпилируется: это enum, а не `bool`.

Обёртка `lib/src/work.dart`:

```dart
import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'native_bindings.g.dart' as raw;

abstract final class Work {
  /// Синхронно: текущий isolate (во Flutter это UI) ждёт, пока Rust считает.
  static int sumSync(int n, {int ms = 0}) => raw.work_sum(n, ms);

  /// Через Isolate.run: тот же синхронный вызов, но в отдельном isolate.
  static Future<int> sum(int n, {int ms = 0}) =>
      Isolate.run(() => raw.work_sum(n, ms));

  /// Через поток Rust: Rust сам запускает поток и шлёт прогресс в callback.
  static Future<int> sumWithProgress(
    int n, {
    int ms = 0,
    void Function(int percent)? onProgress,
  }) {
    final done = Completer<int>();
    late final NativeCallable<raw.WorkCallbackFunction> callback;
    callback = NativeCallable<raw.WorkCallbackFunction>.listener((
      int progress,
      int result,
    ) {
      onProgress?.call(progress);
      if (progress == 100) {
        callback.close(); // Rust больше не позовёт — закрываем
        done.complete(result);
      }
    });
    raw.work_sum_start(n, ms, callback.nativeFunction);
    return done.future;
  }
}
```

Как пользоваться на странице (поля и методы внутри `State`):

```dart
String _status = '';

// Isolate.run: просто await, UI продолжает рисоваться.
Future<void> _sum() async {
  final sum = await Work.sum(1000000, ms: 2000);
  if (mounted) setState(() => _status = 'Сумма: $sum');
}

// Поток Rust: прогресс приходит по ходу работы.
Future<void> _sumWithProgress() async {
  final sum = await Work.sumWithProgress(
    1000000,
    ms: 2000,
    onProgress: (p) {
      if (mounted) setState(() => _status = 'Считаю: $p%');
    },
  );
  if (mounted) setState(() => _status = 'Сумма: $sum');
}
```

Главное:
- **`Isolate.run`** — самый простой способ: тот же синхронный вызов, но в отдельном isolate. Rust-библиотека видна из любого isolate.
- **В `Isolate.run` отправляются только числа, строки, списки.** `Finalizable`-объект (например, `Calc` из раздела 13) не отправить: Dart падает с `object is unsendable`. Поэтому передают его адрес как `int`, а после `await` вызывают `_keepAlive()` (раздел 14.4).
- **`NativeCallable.listener`:** вызов из потока Rust не выполняется сразу, а встаёт в очередь событий isolate-а. Поэтому callback возвращает только `void`, и Rust не ждёт Dart. После последнего вызова обязателен `close()`.
- **`if (mounted)` обязателен:** Rust досчитает, даже если страницу уже закрыли.
- Как проверить, что UI не блокируется, тесты, страница с прогрессом и `pushAsync` для Rust-объекта — в разделе 14.

#### Правила

- **Нет строки `pub mod` — нет функций.** Файл без строки `pub mod <имя>;` в `lib.rs` не компилируется вовсе, и cbindgen его тоже не видит. Ошибки не будет: функции просто не появятся ни в `.h`, ни в `native_bindings.g.dart`.
- **`mod` или `pub mod` — для FFI без разницы.** С `mod counter;` функции тоже попадают и в `.h`, и в библиотеку (проверено). Обычно пишут `pub mod`.
- **Имена функций общие на весь crate.** `#[unsafe(no_mangle)]` убирает имя модуля из имени символа. Две функции `native_add` в разных файлах дают ошибку `error: symbol native_add is already defined` (проверено). Поэтому называйте функции с префиксом модуля: `counter_add`, `audio_volume`.
- **`use` у каждого файла свой.** `simple.rs` сам импортирует `std::ffi::{CStr, CString, c_char}`; из `lib.rs` импорты в него не попадают.
- **Тесты.** `mod tests` можно держать в каждом файле, и `cargo test` запустит все.
- **Предупреждение cbindgen `WARN: Skip native::COUNTER - (not no_mangle)` — это нормально.** Это `static`, наружу он и не должен попадать.

Вложенная папка тоже работает: cbindgen идёт по `mod` вглубь (проверено).

```
native/src/
├── lib.rs        ← pub mod audio;
├── audio.rs      ← pub mod volume;
└── audio/
    └── volume.rs ← #[unsafe(no_mangle)] pub extern "C" fn audio_volume() -> i32
```

#### Что ещё менять

**Почти ничего:**
- `cbindgen.toml` и `hook/build.dart` остаются как есть, `tool/ffigen.dart` тоже, кроме строки `typealias` для callback-а из `work.rs`. Hook следит за всеми `.rs` в `native/src/`, включая подпапки.
- После добавления файла запустите `dart run tool/ffigen.dart`. Функции из всех модулей попадут в **один** `lib/src/native_bindings.g.dart`. Как разложить их по отдельным `.g.dart`, описано в разделе 11.1.

Обёртку для нового модуля удобно держать в отдельном Dart-файле, например `lib/src/counter.dart`:

```dart
import 'native_bindings.g.dart' as raw;

/// Счётчик на стороне Rust. Снаружи обычные int.
abstract final class Counter {
  static int get value => raw.counter_value();
  static int add(int delta) => raw.counter_add(delta);
  static int reset() => raw.counter_reset();
}
```

> **Проверено** на копии проекта:
> - `simple.rs` + `counter.rs` + `audio/volume.rs`, подключённые через `pub mod`: `cargo test` прошёл (2 теста), в привязках все 7 функций, `flutter analyze` без замечаний, `flutter test` прошёл;
> - вариант с `mod` вместо `pub mod`: cbindgen видит все функции, и `nm` находит в `libnative.dylib` все 6 экспортированных функций;
> - одинаковые имена в двух файлах дают ошибку сборки;
> - `work.rs` и обёртка: `Isolate.run` и callback из потока Rust возвращают результат, пример со страницы показывает его в обоих вариантах (`flutter test`).

### `native/build.rs` (новый файл)

```rust
fn main() {
    let os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    match os.as_str() {
        // Android 15+: страницы памяти 16 КБ.
        "android" => println!("cargo:rustc-cdylib-link-arg=-Wl,-z,max-page-size=16384"),
        // macOS/iOS: Flutter переименовывает библиотеку внутри .framework.
        "macos" | "ios" => {
            println!("cargo:rustc-cdylib-link-arg=-Wl,-headerpad_max_install_names");
            println!("cargo:rustc-cdylib-link-arg=-Wl,-install_name,@rpath/libnative.dylib");
        }
        _ => {}
    }
    println!("cargo:rerun-if-changed=build.rs");
}
```

### `native/cbindgen.toml` (новый файл)

```toml
language = "C"
include_guard = "NATIVE_H"
```

Без `language = "C"` cbindgen пишет C++-заголовок, а ffigen читает только C.

Проверить Rust отдельно:

```bash
cd native && cargo test && cd ..
```

---

## 4. Генератор: `tool/ffigen.dart`

```dart
import 'dart:io';

import 'package:ffigen/ffigen.dart';

/// Запуск: dart run tool/ffigen.dart
/// 1) cbindgen: native/src/*.rs -> native/include/native.h
/// 2) ffigen:   native/include/native.h -> lib/src/native_bindings.g.dart
Future<void> main() async {
  final root = Platform.script.resolve('../');
  final nativeDir = root.resolve('native/');
  final header = nativeDir.resolve('include/native.h');

  final cbindgen = Process.runSync('cbindgen', [
    '--config', 'cbindgen.toml',
    '--output', 'include/native.h',
  ], workingDirectory: nativeDir.toFilePath());
  if (cbindgen.exitCode != 0) {
    stderr.write(cbindgen.stderr);
    exit(cbindgen.exitCode);
  }

  await FfiGenerator(
    input: Input(
      entryPoints: [header],
      // Только наш заголовок, без stdlib.h / stdint.h.
      include: (file) => file.path.endsWith('/native.h'),
    ),
    output: Output(
      dart: DartOutput(path: root.resolve('lib/src/native_bindings.g.dart')),
    ),
    visitors: [
      // В ffigen 23 по умолчанию ничего не включается.
      Visitor(
        func: (node) => node.isIncluded = true,
        struct: (node) => node.isIncluded = true,
      ),
    ],
  ).generate();
}
```

Не запускайте скрипт сразу. `dart run` сначала компилирует `hook/build.dart` пакета, и если в hook-е ошибка, генерация тоже не запустится. Сначала напишите hook (шаг 5), запуск в конце шага 5.

---

## 5. Сборка Rust: `hook/build.dart`

Hook вызывается сам при `flutter run`, `flutter build` и `flutter test`. Flutter передаёт ему платформу и архитектуру, а hook запускает `cargo build --target ...` и сообщает Flutter, где лежит библиотека.

```dart
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Запускается сам при flutter run / flutter build / flutter test.
/// Собирает native/ через cargo под нужную платформу и отдаёт библиотеку Flutter.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final nativeDir = input.packageRoot.resolve('native/');
    final targetDir = input.outputDirectoryShared.resolve('cargo/');
    final rustTarget = _rustTarget(code);

    final result = await Process.run(
      'cargo',
      [
        'build',
        '--release',
        '--target', rustTarget,
        '--target-dir', targetDir.toFilePath(),
      ],
      workingDirectory: nativeDir.toFilePath(),
      environment: _cargoEnvironment(code, rustTarget),
    );
    if (result.exitCode != 0) {
      throw Exception('cargo build failed:\n${result.stdout}\n${result.stderr}');
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        // = путь файла привязок внутри lib/, поэтому @DefaultAsset не нужен.
        name: 'src/native_bindings.g.dart',
        linkMode: DynamicLoadingBundled(),
        file: targetDir.resolve(
          '$rustTarget/release/${code.targetOS.dylibFileName('native')}',
        ),
      ),
    );

    // Пересобирать, когда меняются эти файлы.
    output.dependencies.addAll([
      nativeDir.resolve('Cargo.toml'),
      nativeDir.resolve('build.rs'),
      ...Directory.fromUri(nativeDir.resolve('src/'))
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.rs'))
          .map((f) => f.uri),
    ]);
  });
}

String _rustTarget(CodeConfig code) {
  final os = code.targetOS;
  final arch = code.targetArchitecture;
  if (os == OS.android) {
    if (arch == Architecture.arm64) return 'aarch64-linux-android';
    if (arch == Architecture.arm) return 'armv7-linux-androideabi';
    if (arch == Architecture.x64) return 'x86_64-linux-android';
  }
  if (os == OS.iOS) {
    final simulator = code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
    if (arch == Architecture.arm64) {
      return simulator ? 'aarch64-apple-ios-sim' : 'aarch64-apple-ios';
    }
    if (arch == Architecture.x64) return 'x86_64-apple-ios';
  }
  if (os == OS.macOS) {
    if (arch == Architecture.arm64) return 'aarch64-apple-darwin';
    if (arch == Architecture.x64) return 'x86_64-apple-darwin';
  }
  if (os == OS.windows) {
    if (arch == Architecture.x64) return 'x86_64-pc-windows-msvc';
    if (arch == Architecture.arm64) return 'aarch64-pc-windows-msvc';
  }
  if (os == OS.linux) {
    if (arch == Architecture.x64) return 'x86_64-unknown-linux-gnu';
    if (arch == Architecture.arm64) return 'aarch64-unknown-linux-gnu';
  }
  throw UnsupportedError('Rust target for $os $arch is not configured');
}

Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  final env = <String, String>{};
  switch (code.targetOS) {
    case OS.android:
      // Линкер из NDK, который Flutter уже нашёл.
      final key = 'CARGO_TARGET_${rustTarget.toUpperCase().replaceAll('-', '_')}_LINKER';
      env[key] = _androidLinker(code, rustTarget);
    case OS.iOS:
      env['IPHONEOS_DEPLOYMENT_TARGET'] = _version(code.iOS.deploymentVersion);
    case OS.macOS:
      env['MACOSX_DEPLOYMENT_TARGET'] = _version(code.macOS.deploymentVersion);
    default:
  }
  return env;
}

String _androidLinker(CodeConfig code, String rustTarget) {
  final clang = code.cCompiler?.compiler;
  if (clang == null) throw StateError('Android NDK clang not found');
  final binDir = File.fromUri(clang).parent.path;
  final prefix = rustTarget == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : rustTarget;
  final api = code.android.targetNdkApi;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$binDir${Platform.pathSeparator}$prefix$api-clang$ext';
}

String _version(AppleVersion v) => '${v.major}.${v.minor}';
```

Связь hook-а и Dart:
- В файле привязок нет `@DefaultAsset`, поэтому Dart ищет библиотеку по **URI самого файла**: `package:rusttest4/src/native_bindings.g.dart`.
- `CodeAsset(package: 'rusttest4', name: 'src/native_bindings.g.dart')` даёт ровно этот id.
- Если имена разойдутся, при первом вызове будет ошибка `Couldn't resolve native function ... No asset with id`.

Теперь сгенерируйте C-заголовок и Dart-привязки:

```bash
dart run tool/ffigen.dart
```

Появятся `native/include/native.h` и `lib/src/native_bindings.g.dart`. Привязки выглядят так:

```dart
/// Складывает два числа.
@ffi.Native<ffi.Int64 Function(ffi.Int64, ffi.Int64)>()
external int native_add(int a, int b);

@ffi.Native<ffi.Pointer<ffi.Char> Function(ffi.Pointer<ffi.Char>)>()
external ffi.Pointer<ffi.Char> native_greet(ffi.Pointer<ffi.Char> name);

@ffi.Native<ffi.Void Function(ffi.Pointer<ffi.Char>)>()
external void native_free_string(ffi.Pointer<ffi.Char> s);
```

---

## 6. Dart

### `lib/src/native.dart`: обёртка

Сгенерированные функции работают с указателями. Обёртка прячет их, и остальной код видит обычные `int` и `String`.

```dart
import 'package:ffi/ffi.dart';

import 'native_bindings.g.dart' as raw;

/// Удобная обёртка: снаружи обычные int и String, указатели спрятаны здесь.
abstract final class Native {
  static int add(int a, int b) => raw.native_add(a, b);

  static String greet(String name) {
    final namePtr = name.toNativeUtf8();
    final resultPtr = raw.native_greet(namePtr.cast());
    try {
      return resultPtr.cast<Utf8>().toDartString();
    } finally {
      raw.native_free_string(resultPtr); // строку выделил Rust — освобождает Rust
      calloc.free(namePtr); // строку выделил Dart — освобождает Dart
    }
  }
}
```

### `lib/main.dart` (заменить целиком)

В этом шаблоне Flutter 3.50 импорт `package:material_ui/material_ui.dart`. Если у вас в шаблоне `package:flutter/material.dart`, оставьте его.

```dart
import 'package:material_ui/material_ui.dart';

import 'src/native.dart';

void main() => runApp(const MaterialApp(home: HomePage()));

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _sum = 0;
  String _greeting = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Flutter + Rust (ffigen)')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text('Сумма: $_sum', style: const TextStyle(fontSize: 24)),
            FilledButton(
              onPressed: () => setState(() => _sum = Native.add(_sum, 10)),
              child: const Text('+10 в Rust'),
            ),
            FilledButton.tonal(
              onPressed: () => setState(() => _greeting = Native.greet('Flutter')),
              child: const Text('Поздороваться'),
            ),
            Text(_greeting),
          ],
        ),
      ),
    );
  }
}
```

### `test/widget_test.dart` (заменить целиком)

`flutter test` тоже запускает hook, поэтому тесты вызывают настоящий Rust.

```dart
import 'package:rusttest4/main.dart';
import 'package:rusttest4/src/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Rust считает и здоровается', () {
    expect(Native.add(2, 40), 42);
    expect(Native.greet('Dart'), 'Привет, Dart!');
  });

  testWidgets('кнопки вызывают Rust', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.tap(find.text('+10 в Rust'));
    await tester.tap(find.text('Поздороваться'));
    await tester.pump();
    expect(find.text('Сумма: 10'), findsOneWidget);
    expect(find.text('Привет, Flutter!'), findsOneWidget);
  });
}
```

---

## 7. Запуск и проверка

```bash
flutter analyze
```

```bash
flutter test
```

Ожидается: `All tests passed!`

```bash
flutter run -d macos
```

Другие платформы:

```bash
flutter run -d ios
```

```bash
flutter run -d android
```

```bash
flutter build apk --debug
```

Первая сборка под каждую платформу идёт дольше обычного: cargo компилирует Rust с нуля. Дальше пересобираются только изменения.

Проверить, что библиотека попала в macOS-приложение и экспортирует функции:

```bash
nm -gU build/macos/Build/Products/Debug/rusttest4.app/Contents/Frameworks/native.framework/native | grep native_
```

---

## 8. Ежедневная работа

| Что сделали | Что запустить |
| --- | --- |
| Поменяли тело Rust-функции | ничего, `flutter run` пересоберёт (hot reload не поможет, нужен перезапуск) |
| Добавили, переименовали или изменили сигнатуру функции | `dart run tool/ffigen.dart`, затем обновить `native.dart` |
| Добавили новый `.rs` файл | строка `pub mod <имя>;` в `lib.rs`, затем `dart run tool/ffigen.dart` (см. «Вариант: функции в отдельных файлах») |
| Добавили Rust-структуру для Dart | `#[repr(C)]` + `dart run tool/ffigen.dart` |
| Странная ошибка сборки | `flutter clean`, потом заново |

Пример: добавили `native_multiply`.

```rust
#[unsafe(no_mangle)]
pub extern "C" fn native_multiply(a: i64, b: i64) -> i64 {
    a * b
}
```

```bash
dart run tool/ffigen.dart
```

После этого в `native_bindings.g.dart` появится `native_multiply`. Добавьте в `Native` строку `static int multiply(int a, int b) => raw.native_multiply(a, b);`.

---

## 9. Если что-то не работает

| Ошибка или симптом | Причина | Решение |
| --- | --- | --- |
| `Running build hooks failed` при `dart run tool/ffigen.dart` | `dart run` сначала компилирует hook, а в нём ошибка | прочитать текст выше этой строки: там файл и строка ошибки |
| `could not compile native` без подробностей | полный лог cargo лежит в файле | `.dart_tool/hooks_runner/rusttest4/<hash>/stderr.txt` |
| `target may not be installed` | нет Rust-таргета | `rustup target add <таргет>` (см. шаг 1); для iOS-симулятора нужны **оба**: `aarch64-apple-ios-sim` и `x86_64-apple-ios` |
| `cargo build failed` … `can't find crate for std` … `the aarch64-linux-android target may not be installed` (сборка под Android) | не установлены Rust-таргеты для Android | `rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android`. `flutter build apk` по умолчанию собирает все три архитектуры, поэтому ставьте сразу все. Ещё нужен NDK (шаг 1). После установки таргетов сборка и запуск на эмуляторе проверены |
| `flutter build macos` (release) падает: `can't find crate for std` и подсказка `rustup target add x86_64-apple-darwin` | release для macOS собирается под arm64 и x86_64 сразу, а debug только под ваш Mac | `rustup target add x86_64-apple-darwin` (на Intel Mac: `aarch64-apple-darwin`) |
| `Couldn't resolve native function ... No asset with id` | `name` в `CodeAsset` ≠ путь привязок внутри `lib/` | сделать одинаковыми (`src/native_bindings.g.dart`) |
| В `native_bindings.g.dart` тысячи функций (`abort`, `atoi`…) | ffigen взял всё из `stdlib.h` | `Input(include: ...)` только на `native.h` |
| `native_bindings.g.dart` пустой | ffigen 23 по умолчанию ничего не включает | `Visitor(func: (n) => n.isIncluded = true, ...)` |
| В `.h` структура без полей (`typedef struct P P;`) | нет `#[repr(C)]` | добавить `#[repr(C)]` над структурой |
| `error: unsafe attribute used without unsafe` | edition 2024, а написано `#[no_mangle]` | `#[unsafe(no_mangle)]` |
| ffigen не находит `stdint.h` (macOS) | libclang не видит SDK | в `Input` добавить `compilerOptions: ['-isysroot', '<вывод xcrun --sdk macosx --show-sdk-path>']` |
| Android: `linker ... not found` | нет NDK | установить NDK в Android Studio, проверить `flutter doctor` |
| Изменения в Rust не видны | был hot reload | остановить и снова `flutter run` |
| Падение или утечка со строками | память освобождает не тот, кто её выделил | Rust → `native_free_*`, Dart → `calloc.free` |

### Разбор: `cargo build failed` … `can't find crate for std` при запуске на Android

Так выглядит ошибка (реальный случай: приложение до этого запускалось на macOS и iOS, а на Android упало):

```
Unhandled exception:
Exception: cargo build failed:

   Compiling native v0.1.0 (.../native)
error[E0463]: can't find crate for `std`
  |
  = note: the `aarch64-linux-android` target may not be installed
  = help: consider downloading the target with `rustup target add aarch64-linux-android`
```

**Код здесь ни при чём: не установлен Rust-таргет для Android.** Что происходит по шагам:

1. Вы запускаете приложение на Android-устройстве или эмуляторе с процессором arm64. На Mac с Apple Silicon эмулятор тоже arm64.
2. Flutter вызывает `hook/build.dart` и передаёт: собирай под Android arm64.
3. Hook запускает `cargo build --target aarch64-linux-android`.
4. Чтобы скомпилировать код под Android, Rust нужна стандартная библиотека (`std`), заранее собранная под Android. `rustup` ставит её только для вашего компьютера и для таргетов, добавленных через `rustup target add`.
5. Под `aarch64-linux-android` её нет, отсюда `can't find crate for std` и подсказка `target may not be installed`.
6. Hook видит, что cargo упал, и бросает `Exception: cargo build failed:` с текстом ошибки cargo внутри. Это строка `throw Exception('cargo build failed: ...')` в `hook/build.dart`.

**Почему macOS и iOS работали:** их таргеты (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `x86_64-apple-ios`) уже стояли, а Android-таргетов не было ни одного.

**Что нужно Android, чтобы собралось:**

| Что | Зачем |
| --- | --- |
| Rust-таргеты Android | `std` под Android, чтобы компилировать |
| NDK | линкер, который собирает из скомпилированного кода `libnative.so` |

**Решение:**

```bash
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
```

Ставьте сразу все три, хотя упало только на `aarch64`. `flutter run` собирает под одно устройство, а `flutter build apk` по умолчанию под все три архитектуры и иначе упадёт на следующей.

**Проверено:** после этой команды `flutter build apk --debug` и `flutter run` на эмуляторе arm64 прошли без ошибок. Порядок запуска под Android описан в начале файла, в разделе «Android: порядок запуска».

Так же падает любая платформа, таргет которой не установлен. Например, iOS-симулятор без `x86_64-apple-ios` или release-сборка macOS без `x86_64-apple-darwin`. Что ставить под каждую платформу — в таблице «Перед запуском» в начале файла.

---

## 10. Ограничения этого подхода

- **Web не поддерживается:** в браузере нет `dart:ffi`. Нужна отдельная сборка в `wasm32` и `dart:js_interop`.
- **Вызов синхронный и идёт в том же потоке.** Долгая Rust-функция заморозит UI. Решение: `await Isolate.run(() => Native.heavy())`.
- **`async fn` Rust через FFI не передать.** Варианты: Dart-изолят, либо Rust-поток плюс `SendPort` / `NativeCallable.listener`.
- **ffigen понимает только C, не C++.**

---

## 11. Вопросы и ответы

### 11.1. Один файл привязок или отдельный на каждый `.rs`?

**Короткий ответ:** один `native_bindings.g.dart` — это нормально, так и делают обычно. На несколько файлов делите **обёртки** (`native.dart`, `counter.dart`), а не сгенерированный файл.

Так устроены реальные проекты:
- **pixer:** весь Rust-API в одном `native/src/ffi.rs`, один `pixer.h` и один `lib/src/bindings/bindings.dart`.
- **frustbite:** один `bindings.dart`.

Почему одного файла хватает:
- `.g.dart` никто не читает и не правит. Его импортирует только обёртка в `lib/src/`.
- Один запуск ffigen, один asset id и одна запись в hook.
- Нет дублей типов (см. ниже).

Раздельные файлы оправданы, если функций сотни и над разными частями работают разные люди. Тогда хочется, чтобы `counter.dart` видел только `counter_*`.

**Подводные камни раздельной генерации:**
1. **Структура, которую используют два модуля, сгенерируется в обоих `.g.dart`.** Получатся два разных Dart-типа, и передать один вместо другого нельзя. Варианты:
   - держать общие структуры и функции с ними в одном `.rs`;
   - использовать `Output(symbolFile: ...)` вместе с `FfiGenerator(importType: ...)` — механизм ffigen для общих типов. Его я не проверял.
2. **Файлов несколько, а библиотека одна.** Если не указать id, у каждого файла он свой (URI файла), и в hook понадобится по `CodeAsset` на каждый. Проще дать всем файлам один id через `NativeExternalBindings(assetId: ...)`: ffigen допишет в каждый файл `@DefaultAsset`.

**Как сделать.** Проверено на копии этого проекта с добавленным `counter.rs`: `flutter analyze` без замечаний, 3 теста прошли, `flutter build macos --debug` собирается.

cbindgen по-прежнему делает один `native.h` на весь crate. Скрипт находит в каждом `.rs` функции `extern "C" fn` и для каждого файла запускает ffigen только с ними.

`tool/ffigen.dart` (вместо версии из шага 4):

```dart
import 'dart:io';

import 'package:ffigen/ffigen.dart';

/// Запуск: dart run tool/ffigen.dart
/// 1) cbindgen: весь crate -> native/include/native.h (один заголовок)
/// 2) для каждого native/src/<файл>.rs ищем его `extern "C" fn`
///    и генерируем lib/src/bindings/<файл>.g.dart только с ними.
Future<void> main() async {
  final root = Platform.script.resolve('../');
  final nativeDir = root.resolve('native/');
  final header = nativeDir.resolve('include/native.h');
  final outDir = Directory.fromUri(root.resolve('lib/src/bindings/'));

  final cbindgen = Process.runSync('cbindgen', [
    '--config', 'cbindgen.toml',
    '--output', 'include/native.h',
  ], workingDirectory: nativeDir.toFilePath());
  if (cbindgen.exitCode != 0) {
    stderr.write(cbindgen.stderr);
    exit(cbindgen.exitCode);
  }

  // Старые .g.dart удаляем, чтобы не остались привязки от удалённых .rs.
  if (outDir.existsSync()) outDir.deleteSync(recursive: true);
  outDir.createSync(recursive: true);

  final fnName = RegExp(r'extern\s+"C"\s+fn\s+(\w+)');
  final rustFiles = Directory.fromUri(nativeDir.resolve('src/'))
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.rs'));

  for (final file in rustFiles) {
    final names = fnName
        .allMatches(file.readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    if (names.isEmpty) continue; // в файле нет FFI-функций

    final stem = file.uri.pathSegments.last.replaceAll('.rs', '');
    await FfiGenerator(
      input: Input(
        entryPoints: [header],
        include: (f) => f.path.endsWith('/native.h'),
      ),
      output: Output(
        dart: DartOutput(path: outDir.uri.resolve('$stem.g.dart')),
        // Все файлы ссылаются на ОДНУ библиотеку: тот же id, что в hook-е.
        style: const NativeExternalBindings(
          assetId: 'package:rusttest4/native',
        ),
      ),
      visitors: [
        Visitor(func: (node) => node.isIncluded = names.contains(node.originalName)),
      ],
    ).generate();
  }
}
```

В `hook/build.dart` поменять одну строку в `CodeAsset`:

```dart
        name: 'native', // = assetId в tool/ffigen.dart
```

В обёртках поменять импорт:

```dart
import 'bindings/lib.g.dart' as raw;      // в lib/src/native.dart
import 'bindings/counter.g.dart' as raw;  // в lib/src/counter.dart
```

После `dart run tool/ffigen.dart` старый `lib/src/native_bindings.g.dart` удалите. Получится:

```
lib/src/
├── bindings/
│   ├── lib.g.dart       ← native_add, native_greet, native_free_string
│   └── counter.g.dart   ← counter_add, counter_reset, counter_value
├── native.dart          ← обёртка над lib.g.dart
└── counter.dart         ← обёртка над counter.g.dart
```

Ограничения поиска по регулярному выражению:
- функции, которые создаёт макрос, он не увидит;
- закомментированную функцию примет за настоящую. Тогда ffigen её просто не найдёт в `.h`, и в файле её не будет.

Если это мешает, называйте функции с префиксом модуля (`counter_*`) и фильтруйте по префиксу: `node.originalName.startsWith('counter_')`.

### 11.2. Hook собирает Rust сразу под все платформы и процессоры?

**Нет.** `_rustTarget` в hook-е — это список того, что **можно** собрать. А **что собирается**, решает команда Flutter: она вызывает hook отдельно для каждой пары «ОС + архитектура», нужной этой сборке.

| Команда | Под что вызывается hook |
| --- | --- |
| `flutter run -d macos`, `flutter build macos --debug` | только архитектура вашего Mac (проверено: arm64) |
| `flutter build macos` (release) | arm64 **и** x86_64, универсальное приложение. Без `x86_64-apple-darwin` сборка падает (проверено) |
| `flutter build ios --simulator` | arm64-симулятор **и** x86_64 (проверено) |
| `flutter build ios` | arm64 (iPhone) (проверено) |
| `flutter build apk` | по умолчанию arm, arm64 и x64; `--target-platform` сужает список (проверено: в debug-APK три `libnative.so`) |
| `flutter run` на Android-устройстве | архитектура устройства (не проверял) |
| `flutter build windows` / `linux` | архитектура компьютера, на котором собираете |

Кому что нужно:
- **Тому, кто ставит приложение, ничего не нужно.** Готовая библиотека лежит внутри `.app`, `.apk` или `.exe`.
- **Тому, кто собирает,** нужны Rust, таргеты из шага 1, а для Android — NDK. Desktop собирается только на своей ОС: Windows на Windows, Linux на Linux, macOS и iOS на Mac. Android можно собрать с любой ОС.
- **Если архитектуры нет в `_rustTarget`**, сборка остановится на `UnsupportedError`. Например, Linux на RISC-V.

**Если это пакет для pub.dev, а не приложение,** ваш hook запустится у каждого, кто подключит пакет, и Rust понадобится всем им. pixer решает это так (проверено по коду, коммит `eadef8e`):
- CI собирает 12 бинарников (Android ×3, iOS ×3, macOS ×2, Windows ×2, Linux ×2) и кладёт их в GitHub Releases;
- hook (`packages/pixer/hook/build.dart`) скачивает бинарник под нужную платформу и сверяет его хеш со списком в пакете;
- сборка из исходников включается только через user define `local_build: true` и идёт через пакет [`native_toolchain_rust`](https://pub.dev/packages/native_toolchain_rust) (`RustBuilder`). Он делает то же, что наш hook: выбирает таргет и подставляет линкер NDK;
- версия Rust и все таргеты закреплены в `native/rust-toolchain.toml`.

Для своего приложения всё это не обязательно: сборки из исходников, как в шаге 5, достаточно. Если готовые бинарники всё же нужны (например, в команде есть разработчики без Rust), то как это сделано во frustbite и pixer и как сделать так же, описано в разделе 12.

### 11.3. Нужна ли обёртка `abstract final class Native`?

**Не обязательна.** Сгенерированные функции можно звать напрямую: `raw.counter_add(1)` работает. Для функций только с `int` и `double` обёртка просто косметика.

**Нужна, когда есть указатели:** строки, структуры, handle-ы, коды ошибок. Обёртка:
- **управляет памятью:** `toNativeUtf8` и `calloc.free` с одной стороны, `native_free_string` с другой. Забыли освободить — утечка; освободили не тем — падение;
- **превращает коды ошибок в исключения**;
- **даёт Dart-имена** (`Native.add` вместо `native_add`), и остальной код не видит `Pointer`;
- **держит API стабильным:** после перегенерации меняется только обёртка, UI не трогается;
- **позволяет сделать web-версию** с тем же API (через условный импорт).

`abstract final class` со `static`-методами — это просто пространство имён: экземпляр создать нельзя, унаследовать тоже. Можно вместо неё написать функции верхнего уровня, разницы нет.

**В pixer обёртка есть, и даже в два слоя:**
- `lib/src/backend_native.dart`: `final class BackendImage implements Finalizable`.
  - Держит `Pointer<ImageHandle>`, то есть Rust-объект.
  - `NativeFinalizer` сам вызывает `pixer_free`, когда Dart-объект собран сборщиком мусора.
  - Строки передаёт через `arena`.
  - Коды ошибок превращает в исключения (`checkImageError`).
  - Сверяет ABI-версию бинарника.
- `lib/src/pixer_base.dart`: публичный класс `Pixer`. Условным импортом он выбирает `backend_native.dart` или `web/backend_web.dart`.
- `lib/pixer.dart` экспортирует только публичные классы, а привязки (`bindings.dart`) наружу не отдаёт.

Чем это отличается от нашего примера: у pixer обёртка — **класс с экземплярами**, потому что каждый `Pixer` владеет своим Rust-объектом. У нас методы `static`, потому что Rust-функции либо без состояния (`add`), либо с одним глобальным состоянием (`COUNTER`).

Правило: если Rust отдаёт указатель на объект, который потом надо освободить, делайте класс с экземплярами и `NativeFinalizer`, как в pixer. Пример с освобождением памяти при закрытии страницы — в разделе 13.

Не копируйте `tool/generate_bindings.dart` из pixer как есть: там ffigen 20 со старым API (`headers:`, `functions: Functions(include: ...)`). В ffigen 23 это `input:` и `visitors:`, как в шаге 4.

---

## 12. Готовые бинарники под все платформы (как во frustbite и pixer)

**Главное:** hook ни во frustbite, ни в pixer не собирает всё сам. Под все платформы собирает **CI**: GitHub Actions на трёх ОС. Иначе нельзя, потому что iOS и macOS собираются только на Mac, а Windows только на Windows. Получается 12 бинарников, и при сборке приложения hook просто берёт готовый под нужную платформу.

|  | frustbite | pixer | этот раздел |
| --- | --- | --- | --- |
| Кто собирает 12 бинарников | CI `build_release.yaml`: 12 задач, `dart tool/build.dart` | CI `build_release.yaml`: 3 задачи (по ОС), `dart tool/build.dart` | CI `native.yaml`: 3 задачи, `dart tool/build_native.dart` |
| Где лежат | внутри пакета на pub.dev: `prebuilt/<таргет>/` + `checksums.json` | в GitHub Releases, hook их скачивает | в репозитории: `native/prebuilt/<таргет>/` |
| Как проверяются | sha256 из `checksums.json` | sha256 из `hashes.dart` | sha256 и хеш Rust-исходников в `build.json` |
| Если готового нет | cargo; режим задаёт `source: auto / prebuilt / build / none` или `library: <путь>` | cargo через `native_toolchain_rust` (`local_build: true`) | cargo; режим задаёт `source: auto / prebuilt / build` |
| Linux arm64 | `cargo zigbuild`, glibc 2.17 | `gcc-aarch64-linux-gnu` | `gcc-aarch64-linux-gnu` |

**Зачем это приложению, а не только пакету:**
- коллега, который пишет только на Flutter, собирает приложение без Rust;
- CI приложения обходится без Rust;
- первая сборка быстрее: cargo не компилирует с нуля.

**Главный риск:** бинарник устарел, то есть Rust поменяли, а `prebuilt/` нет. Поэтому `build.json` хранит хеш исходников Rust (`Cargo.toml`, `build.rs`, `src/**/*.rs`), и hook сверяет его с текущими файлами.

**Как hook выбирает библиотеку** (`source` в `pubspec.yaml`, по умолчанию `auto`):

| `source` | `prebuilt/` свежий | `prebuilt/` устарел или его нет |
| --- | --- | --- |
| `auto` | берёт готовый | cargo; если cargo нет, понятная ошибка |
| `prebuilt` | берёт готовый | ошибка: «соберите `dart tool/build_native.dart <таргет>`» |
| `build` | всегда cargo | cargo |

Если sha256 файла не совпадает с `build.json`, это ошибка в любом режиме: файл подменён или повреждён.

![Откуда hook берёт Rust-библиотеку](flutter-rust-ffigen-prebuilt-flow.svg)

**Откуда берётся библиотека** (проверено на копии rusttest4: с `prebuilt/` и без него):

```
flutter run / flutter build
        │
        ▼
hook/build.dart: есть native/prebuilt/<таргет>/libnative.* и build.json?
        │
        ├── есть, sha256 совпал, хеш Rust-кода совпал
        │       → берёт native/prebuilt/<таргет>/libnative.*      (cargo не нужен)
        │
        ├── есть, но sha256 не совпал
        │       → ошибка: файл подменён или повреждён
        │
        └── нет или устарел (Rust менялся)
                ├── source: auto / build → cargo build --release --target <triple>
                │       → .dart_tool/hooks_runner/shared/<пакет>/build/cargo/<triple>/release/
                └── source: prebuilt     → ошибка: «соберите dart tool/build_native.dart <таргет>»
        │
        ▼
Flutter кладёт библиотеку в приложение:
  Android      → APK: lib/<abi>/libnative.so
  iOS, macOS   → Frameworks/native.framework
```

**После `dart tool/build_native.dart` больше ничего делать не надо.** При следующем `flutter run` hook сам берёт из `native/prebuilt/` таргет под то, что сейчас собирается:
- Android-эмулятор или телефон arm64 → `android_arm64`; `flutter build apk` → все три `android_*`;
- симулятор iOS на Apple Silicon → `ios_sim_arm64`, iPhone → `ios_arm64`;
- `flutter run -d macos` и `flutter test` → `macos_arm64` (на Intel-Mac `macos_x86_64`); release-сборка macOS → оба.

Готовый бинарник берётся, только пока он свежий: хеш в `build.json` совпадает с текущими `Cargo.toml`, `build.rs` и `src/**/*.rs`. Поменяли Rust — в режиме `auto` hook молча соберёт через cargo, а `prebuilt/` останется старым, пока снова не запустите `dart tool/build_native.dart`.

Как убедиться, что берётся готовый: уберите cargo из `PATH` или поставьте `source: prebuilt` (12.8). Тогда при устаревшем `prebuilt/` будет ошибка, а не тихая сборка через cargo.

> **Проверено** на копии проекта на macOS (Apple Silicon). Без cargo в `PATH` (с собранным `prebuilt/`) работают `flutter test`, `flutter build macos --debug`, `flutter build ios --simulator --debug` (x86_64 + arm64) и `flutter build ios --debug --no-codesign`. Проверены и все режимы:
> - свежий `prebuilt/` берётся без cargo;
> - после правки Rust без cargo — ошибка «устарел», с cargo — сборка через cargo;
> - `source: prebuilt` при устаревшем — ошибка с командой;
> - подменённый файл — ошибка sha256;
> - `flutter analyze` без замечаний.
>
> **Не проверено:**
> - Windows и Linux (Android проверен, см. 12.5);
> - workflow на GitHub (я его не запускал, только проверил, что YAML читается);
> - `macos_x86_64` собран (12.5), но на Intel-Mac приложение я не запускал.

### 12.1. Зависимость

```bash
flutter pub add crypto
```

### 12.2. `lib/src/hook/native_build.dart`: общий код hook-а и скрипта

Лежит в `lib/`, чтобы его могли импортировать и `hook/build.dart`, и `tool/build_native.dart` (через `package:rusttest4/...`). Так же сделано во frustbite и pixer (`lib/src/hook/`). Само приложение этот файл не импортирует.

Минимальные версии ОС (`iOSMinVersion`, `macOSMinVersion`) должны быть **не выше**, чем в проекте:
- iOS: `IPHONEOS_DEPLOYMENT_TARGET` в `ios/Runner.xcodeproj/project.pbxproj` (в шаблоне Flutter 3.50 это 15.0);
- macOS: `MACOSX_DEPLOYMENT_TARGET` в `macos/Runner.xcodeproj/project.pbxproj` (12.0).

```dart
// Общий код для hook/build.dart и tool/build_native.dart.
// Приложение этот файл не импортирует.
import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';

/// Все платформы, под которые собирается Rust: имя папки в prebuilt → Rust-таргет.
const nativeTargets = <String, (OS, String)>{
  'android_arm64': (OS.android, 'aarch64-linux-android'),
  'android_armv7': (OS.android, 'armv7-linux-androideabi'),
  'android_x86_64': (OS.android, 'x86_64-linux-android'),
  'ios_arm64': (OS.iOS, 'aarch64-apple-ios'),
  'ios_sim_arm64': (OS.iOS, 'aarch64-apple-ios-sim'),
  'ios_sim_x86_64': (OS.iOS, 'x86_64-apple-ios'),
  'macos_arm64': (OS.macOS, 'aarch64-apple-darwin'),
  'macos_x86_64': (OS.macOS, 'x86_64-apple-darwin'),
  'windows_arm64': (OS.windows, 'aarch64-pc-windows-msvc'),
  'windows_x86_64': (OS.windows, 'x86_64-pc-windows-msvc'),
  'linux_arm64': (OS.linux, 'aarch64-unknown-linux-gnu'),
  'linux_x86_64': (OS.linux, 'x86_64-unknown-linux-gnu'),
};

/// Минимальные версии ОС для готовых бинарников. Не выше, чем в проекте:
/// ios/Runner.xcodeproj (IPHONEOS_DEPLOYMENT_TARGET) и
/// macos/Runner.xcodeproj (MACOSX_DEPLOYMENT_TARGET).
const iOSMinVersion = '15.0';
const macOSMinVersion = '12.0';
const androidMinApi = 24;

/// Имя таргета (ключ [nativeTargets]) для того, что сейчас собирает Flutter.
String targetName(CodeConfig code) {
  final os = code.targetOS;
  final arch = code.targetArchitecture;
  final archName = switch (arch) {
    Architecture.arm64 => 'arm64',
    Architecture.x64 => 'x86_64',
    Architecture.arm when os == OS.android => 'armv7',
    _ => throw UnsupportedError('Rust: архитектура $arch для $os не настроена'),
  };
  final simulator =
      os == OS.iOS && code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
  final name = '${os.name.toLowerCase()}${simulator ? '_sim' : ''}_$archName';
  if (!nativeTargets.containsKey(name)) {
    throw UnsupportedError('Rust: таргет $name не настроен');
  }
  return name;
}

/// Имя файла библиотеки: libnative.so / libnative.dylib / native.dll.
String libraryFileName(OS os) => os.dylibFileName('native');

/// `cargo build --release --target <triple>`. Возвращает путь к библиотеке.
Future<File> cargoBuild({
  required Uri nativeDir,
  required String name,
  required Uri targetDir,
  Map<String, String> environment = const {},
}) async {
  final (os, triple) = nativeTargets[name]!;
  final result = await Process.run(
    'cargo',
    [
      'build',
      '--release',
      '--target', triple,
      '--target-dir', targetDir.toFilePath(),
    ],
    workingDirectory: nativeDir.toFilePath(),
    environment: environment,
  );
  if (result.exitCode != 0) {
    throw Exception('cargo build ($name) failed:\n${result.stdout}\n${result.stderr}');
  }
  return File.fromUri(targetDir.resolve('$triple/release/${libraryFileName(os)}'));
}

/// Хеш исходников Rust. Записывается рядом с готовым бинарником:
/// если исходники поменялись, бинарник считается устаревшим.
String sourceHash(Uri nativeDir) {
  final root = Directory.fromUri(nativeDir).absolute.uri;
  final files = [
    File.fromUri(root.resolve('Cargo.toml')),
    File.fromUri(root.resolve('build.rs')),
    ...Directory.fromUri(root.resolve('src/'))
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.rs')),
  ].where((f) => f.existsSync()).toList();

  final skip = root.pathSegments.where((s) => s.isNotEmpty).length;
  final entries = [
    for (final f in files)
      (
        f.absolute.uri.pathSegments.skip(skip).join('/'),
        // \r убираем: git на Windows может поменять концы строк.
        f.readAsStringSync().replaceAll('\r', ''),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  final text = entries.map((e) => '${e.$1}\n${e.$2}\n').join();
  return sha256.convert(utf8.encode(text)).toString();
}

String fileHash(File file) => sha256.convert(file.readAsBytesSync()).toString();

/// `native/prebuilt/<name>/`
Uri prebuiltDir(Uri nativeDir, String name) =>
    nativeDir.resolve('prebuilt/$name/');

/// Кладёт собранную библиотеку в `prebuilt/<name>/` и пишет `build.json`.
void savePrebuilt(Uri nativeDir, String name, File library) {
  final (os, _) = nativeTargets[name]!;
  final dir = Directory.fromUri(prebuiltDir(nativeDir, name))
    ..createSync(recursive: true);
  final copy = library.copySync(
    dir.uri.resolve(libraryFileName(os)).toFilePath(),
  );
  File.fromUri(dir.uri.resolve('build.json')).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({
      'source': sourceHash(nativeDir),
      'sha256': fileHash(copy),
    })}\n',
  );
}

/// Готовая библиотека для [name]: файл или причина, почему его нельзя взять.
({File? file, String? problem}) findPrebuilt(Uri nativeDir, String name) {
  final (os, _) = nativeTargets[name]!;
  final dir = prebuiltDir(nativeDir, name);
  final file = File.fromUri(dir.resolve(libraryFileName(os)));
  final info = File.fromUri(dir.resolve('build.json'));
  if (!file.existsSync() || !info.existsSync()) {
    return (file: null, problem: 'нет native/prebuilt/$name/');
  }
  final json = jsonDecode(info.readAsStringSync()) as Map<String, Object?>;
  if (json['sha256'] != fileHash(file)) {
    // Файл подменён или повреждён: это ошибка, а не повод собрать заново.
    throw StateError('native/prebuilt/$name: sha256 не совпадает с build.json');
  }
  if (json['source'] != sourceHash(nativeDir)) {
    return (file: null, problem: 'native/prebuilt/$name устарел: Rust-код менялся');
  }
  return (file: file, problem: null);
}
```

### 12.3. `hook/build.dart` (вместо версии из шага 5)

```dart
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:rusttest4/src/hook/native_build.dart';
import 'package:hooks/hooks.dart';

/// Запускается сам при flutter run / flutter build / flutter test.
///
/// Откуда берётся библиотека (`source` в pubspec.yaml, по умолчанию auto):
///   auto     — native/prebuilt/<таргет>/, если он есть и свежий; иначе cargo
///   prebuilt — только native/prebuilt/, без cargo (ошибка, если нет или устарел)
///   build    — всегда cargo
///
/// pubspec.yaml:
///   hooks:
///     user_defines:
///       rusttest4:
///         source: build
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;

    final code = input.config.code;
    final nativeDir = input.packageRoot.resolve('native/');
    final name = targetName(code);
    final source = input.userDefines['source'] as String? ?? 'auto';
    if (!const {'auto', 'prebuilt', 'build'}.contains(source)) {
      throw ArgumentError('source: $source — допустимо auto, prebuilt, build');
    }

    final prebuilt = source == 'build'
        ? (file: null, problem: null)
        : findPrebuilt(nativeDir, name);

    final File library;
    if (prebuilt.file != null) {
      library = prebuilt.file!;
    } else if (source == 'prebuilt') {
      throw StateError(
        '${prebuilt.problem}. Соберите: dart tool/build_native.dart $name',
      );
    } else {
      try {
        library = await cargoBuild(
          nativeDir: nativeDir,
          name: name,
          targetDir: input.outputDirectoryShared.resolve('cargo/'),
          environment: _cargoEnvironment(code, nativeTargets[name]!.$2),
        );
      } on ProcessException {
        // cargo не установлен.
        throw StateError(
          '${prebuilt.problem ?? 'source: build'}, а cargo не найден. '
          'Установите Rust (https://rustup.rs) или возьмите свежий native/prebuilt/.',
        );
      }
    }

    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'src/native_bindings.g.dart',
        linkMode: DynamicLoadingBundled(),
        file: library.uri,
      ),
    );

    // Пересобирать, когда меняются эти файлы. Несуществующий файл hook-runner
    // считает «только что изменённым» и перезапускает hook при каждой сборке,
    // поэтому добавляем только то, что есть. Папку prebuilt/ создаём, чтобы
    // заметить, когда в ней появится новый таргет.
    final prebuiltRoot = Directory.fromUri(nativeDir.resolve('prebuilt/'))
      ..createSync(recursive: true);
    output.dependencies.addAll([
      prebuiltRoot.uri,
      nativeDir.resolve('Cargo.toml'),
      nativeDir.resolve('build.rs'),
      ...Directory.fromUri(nativeDir.resolve('src/'))
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.rs'))
          .map((f) => f.uri),
      if (Directory.fromUri(prebuiltDir(nativeDir, name)).existsSync())
        prebuiltDir(nativeDir, name),
      for (final f in ['build.json', libraryFileName(code.targetOS)])
        if (File.fromUri(prebuiltDir(nativeDir, name).resolve(f)).existsSync())
          prebuiltDir(nativeDir, name).resolve(f),
    ]);
  });
}

Map<String, String> _cargoEnvironment(CodeConfig code, String rustTarget) {
  final env = <String, String>{};
  switch (code.targetOS) {
    case OS.android:
      // Линкер из NDK, который Flutter уже нашёл.
      final key = 'CARGO_TARGET_${rustTarget.toUpperCase().replaceAll('-', '_')}_LINKER';
      env[key] = _androidLinker(code, rustTarget);
    case OS.iOS:
      env['IPHONEOS_DEPLOYMENT_TARGET'] = _version(code.iOS.deploymentVersion);
    case OS.macOS:
      env['MACOSX_DEPLOYMENT_TARGET'] = _version(code.macOS.deploymentVersion);
    default:
  }
  return env;
}

String _androidLinker(CodeConfig code, String rustTarget) {
  final clang = code.cCompiler?.compiler;
  if (clang == null) throw StateError('Android NDK clang not found');
  final binDir = File.fromUri(clang).parent.path;
  final prefix = rustTarget == 'armv7-linux-androideabi'
      ? 'armv7a-linux-androideabi'
      : rustTarget;
  final api = code.android.targetNdkApi;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$binDir${Platform.pathSeparator}$prefix$api-clang$ext';
}

String _version(AppleVersion v) => '${v.major}.${v.minor}';
```

Почему зависимости добавляются только для существующих файлов. Hook-runner (`hooks_runner`, `dependencies_hash_file.dart`) считает несуществующий файл «только что изменённым» и тогда перезапускает hook при **каждой** сборке. Папку `prebuilt/` hook создаёт сам: так он заметит, когда в ней появится новый таргет.

### 12.4. `tool/build_native.dart`: собрать заранее

```dart
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:rusttest4/src/hook/native_build.dart';

/// Собирает Rust заранее и кладёт в native/prebuilt/<таргет>/.
///
///   dart tool/build_native.dart                     # всё, что можно на этой ОС
///   dart tool/build_native.dart macos_arm64 ios_arm64
///   dart tool/build_native.dart all                 # все 12 (нужны все ОС — это для CI)
///
/// Что где собирается:
///   macOS   → ios_*, macos_*        (+ android_*, если задан ANDROID_NDK_ROOT)
///   Linux   → linux_*, android_*    (android нужен ANDROID_NDK_ROOT)
///   Windows → windows_*
Future<void> main(List<String> args) async {
  final nativeDir = Platform.script.resolve('../native/');
  final names = switch (args) {
    [] => _hostTargets(),
    ['all'] => nativeTargets.keys.toList(),
    _ => args,
  };
  final unknown = names.where((n) => !nativeTargets.containsKey(n));
  if (unknown.isNotEmpty) {
    stderr.writeln('Неизвестные таргеты: ${unknown.join(', ')}');
    stderr.writeln('Известные: ${nativeTargets.keys.join(', ')}');
    exit(64);
  }

  for (final name in names) {
    final (os, triple) = nativeTargets[name]!;
    stdout.writeln('== $name ($triple)');
    final library = await cargoBuild(
      nativeDir: nativeDir,
      name: name,
      targetDir: nativeDir.resolve('target/'),
      environment: _environment(os, triple),
    );
    savePrebuilt(nativeDir, name, library);
    stdout.writeln('   -> native/prebuilt/$name/');
  }
}

List<String> _hostTargets() {
  final ndk = _ndkRoot() != null;
  bool forOs(OS os) =>
      (Platform.isMacOS && (os == OS.iOS || os == OS.macOS)) ||
      (Platform.isLinux && os == OS.linux) ||
      (Platform.isWindows && os == OS.windows) ||
      (ndk && os == OS.android);
  return [
    for (final MapEntry(key: name, value: (os, _)) in nativeTargets.entries)
      if (forOs(os)) name,
  ];
}

Map<String, String> _environment(OS os, String triple) {
  final linkerKey = 'CARGO_TARGET_${triple.toUpperCase().replaceAll('-', '_')}_LINKER';
  switch (os) {
    case OS.iOS:
      return {'IPHONEOS_DEPLOYMENT_TARGET': iOSMinVersion};
    case OS.macOS:
      return {'MACOSX_DEPLOYMENT_TARGET': macOSMinVersion};
    case OS.android:
      return {linkerKey: _androidLinker(triple)};
    case OS.linux when triple.startsWith('aarch64') && Abi.current() != Abi.linuxArm64:
      // Кросс-сборка arm64 на x64: sudo apt-get install gcc-aarch64-linux-gnu
      return {linkerKey: 'aarch64-linux-gnu-gcc'};
    default:
      return {};
  }
}

String? _ndkRoot() =>
    Platform.environment['ANDROID_NDK_ROOT'] ?? Platform.environment['ANDROID_NDK_HOME'];

String _androidLinker(String triple) {
  final ndk = _ndkRoot();
  if (ndk == null) {
    throw StateError('Для Android задайте ANDROID_NDK_ROOT (папка NDK)');
  }
  final host = Platform.isMacOS
      ? 'darwin-x86_64'
      : Platform.isWindows
          ? 'windows-x86_64'
          : 'linux-x86_64';
  final prefix = triple == 'armv7-linux-androideabi' ? 'armv7a-linux-androideabi' : triple;
  final ext = Platform.isWindows ? '.cmd' : '';
  return '$ndk/toolchains/llvm/prebuilt/$host/bin/$prefix$androidMinApi-clang$ext';
}
```

Запускать **`dart tool/build_native.dart`, а не `dart run tool/build_native.dart`.** `dart run` сначала запускает build hook пакета. В режиме `source: prebuilt` с устаревшим `prebuilt/` hook падает, и скрипт, который должен это исправить, не запускается (проверено). `dart tool/...` hook не запускает (проверено). Во frustbite CI запускает так же: `dart tool/build.dart`.

На Mac (соберёт `ios_*` и `macos_*`; `macos_x86_64` требует `rustup target add x86_64-apple-darwin`):

```bash
dart tool/build_native.dart
```

Один таргет:

```bash
dart tool/build_native.dart macos_arm64
```

Получится:

```
native/prebuilt/
├── ios_arm64/        libnative.dylib + build.json
├── ios_sim_arm64/    ...
├── ios_sim_x86_64/
├── macos_arm64/
└── ...               (всего 12 после CI)
```

`build.json`:

```json
{
  "source": "7f4ead94…",   ← хеш Rust-исходников
  "sha256": "48f94c88…"    ← хеш самой библиотеки
}
```

`native/prebuilt/` **коммитится** в git, в отличие от `native/target/`. Здесь каждый бинарник весит около 300 КБ. Если библиотека тяжёлая (у frustbite мегабайты на таргет) и меняется часто, git быстро распухнет. Тогда лучше Git LFS или GitHub Releases со скачиванием, как в pixer.

### 12.5. Соберёт ли один компьютер все 12?

**Нет.** `dart tool/build_native.dart` без аргументов собирает только то, что можно на текущей ОС:

| Где запускаете | Что соберётся | Что нужно |
| --- | --- | --- |
| macOS | `ios_*` (3), `macos_*` (2) и, если задан `ANDROID_NDK_ROOT`, `android_*` (3) | Xcode; для Android — NDK |
| Linux | `linux_x86_64`, `linux_arm64` и `android_*` с `ANDROID_NDK_ROOT` | для arm64 на x64 — `gcc-aarch64-linux-gnu` |
| Windows | `windows_x86_64`, `windows_arm64` и `android_*` с `ANDROID_NDK_ROOT` | Visual Studio с C++ |

И везде нужны Rust-таргеты: `rustup target add ...` или `mise install` (раздел «Установка»).

**Почему в `native/prebuilt/` только iOS и macOS.** Не задан `ANDROID_NDK_ROOT`, и Android-таргеты пропускаются без ошибки. На Mac Android собирается так:

```bash
export ANDROID_NDK_ROOT=~/Library/Android/sdk/ndk/28.2.13676358
dart tool/build_native.dart
```

Версию NDK возьмите из `ls ~/Library/Android/sdk/ndk`. Только Android: `dart tool/build_native.dart android_arm64 android_armv7 android_x86_64`.

**Windows и Linux на Mac не собрать.** Варианты:
- **CI** (12.7): три задачи на раннерах macOS, Ubuntu и Windows собирают все 12. Для этого в проекте нужен `.github/workflows/native.yaml`;
- **вручную:** на Windows-машине `dart tool/build_native.dart`, на Linux-машине тоже, а потом закоммитить `native/prebuilt/windows_*` и `linux_*`;
- **не собирать заранее вообще.** `flutter build windows` всё равно работает только на Windows, а `flutter build linux` только на Linux. Если там нет готового бинарника, hook в режиме `auto` соберёт его cargo прямо на этой машине. Готовые нужны, только чтобы на ней не ставить Rust.

> **Проверено** на копии rusttest4 на macOS с `ANDROID_NDK_ROOT`:
> - `dart tool/build_native.dart` собрал 8 таргетов: 3 Android, 3 iOS, 2 macOS;
> - `flutter build apk --debug` без cargo в `PATH` прошёл, в APK три `libnative.so` (arm64-v8a, armeabi-v7a, x86_64);
> - в APK попал файл из `prebuilt/`: до шага Gradle `stripDebugDebugSymbols` sha256 совпадает, этот шаг срезает ещё 8 байт.

### 12.6. `native/build.rs`: все ли платформы там есть?

**Нет, там только Android и Apple, но для Flutter-приложения этого достаточно.** Windows и Linux работают без особых флагов линкера.

| ОС | этот проект (`build.rs`) | frustbite | pixer |
| --- | --- | --- | --- |
| Android | `-z max-page-size=16384`: страницы 16 КБ, требование Google Play | то же, в `build.rs` | то же, но в `native/.cargo/config.toml` (`rustflags`) |
| macOS, iOS | `-headerpad_max_install_names` и `-install_name @rpath/libnative.dylib`: Flutter переименовывает библиотеку внутри `.framework` | то же | нет |
| Linux | ничего | `-static-libgcc`: библиотеке не нужен `libgcc_s.so.1`, которого нет в минимальных Docker-образах | только кросс-линкеры в `.cargo/config.toml` |
| Windows | ничего | `+crt-static` в `native/.cargo/config.toml`: DLL работает без VC++ Redistributable | ничего |

- **Linux `-static-libgcc` и Windows `+crt-static`** нужны frustbite, потому что он работает и в чистом Dart, на серверах. В обычном Linux-десктопе `libgcc_s` есть. Если хотите как во frustbite, добавьте в `match` в `build.rs`:
  ```rust
  "linux" => println!("cargo:rustc-cdylib-link-arg=-static-libgcc"),
  ```
- **`+crt-static` через `build.rs` не задать.** Это `-C target-feature`, а `build.rs` умеет передавать только аргументы линкера. Поэтому frustbite держит его в `.cargo/config.toml`:
  ```toml
  [target.x86_64-pc-windows-msvc]
  rustflags = ["-C", "target-feature=+crt-static"]

  [target.aarch64-pc-windows-msvc]
  rustflags = ["-C", "target-feature=+crt-static"]
  ```
  Нужно ли это Flutter-приложению под Windows, я не проверял.
- **Почему флаги в `build.rs`, а не в `.cargo/config.toml`, как у pixer.** Переменная окружения `RUSTFLAGS` у того, кто собирает, **заменяет** `rustflags` из `config.toml`, и флаг 16 КБ тихо пропадёт. Вывод `build.rs` применяется всегда. Это объяснение из комментария в `native/build.rs` frustbite.

### 12.7. `.github/workflows/native.yaml`: все 12 на трёх ОС

```yaml
# Собирает Rust под все 12 таргетов на трёх ОС и отдаёт native/prebuilt/
# одним артефактом. Скачайте его, распакуйте в native/prebuilt/ и закоммитьте.
name: native

on:
  workflow_dispatch: # запуск вручную: Actions → native → Run workflow
  push:
    paths: [native/**]

jobs:
  build:
    strategy:
      fail-fast: false
      matrix:
        include:
          - os: ubuntu-latest
            rust_targets: aarch64-linux-android armv7-linux-androideabi x86_64-linux-android aarch64-unknown-linux-gnu
            build: android_arm64 android_armv7 android_x86_64 linux_x86_64 linux_arm64
          - os: macos-latest
            rust_targets: aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios aarch64-apple-darwin x86_64-apple-darwin
            build: ios_arm64 ios_sim_arm64 ios_sim_x86_64 macos_arm64 macos_x86_64
          - os: windows-latest
            rust_targets: aarch64-pc-windows-msvc
            build: windows_x86_64 windows_arm64
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - uses: dtolnay/rust-toolchain@stable
        with:
          targets: ${{ matrix.rust_targets }}

      # Android: NDK уже стоит на ubuntu-раннерах GitHub.
      # Linux arm64 на x64-раннере: нужен кросс-линкер.
      - name: Android NDK и кросс-линкер
        if: runner.os == 'Linux'
        run: |
          echo "ANDROID_NDK_ROOT=$ANDROID_NDK_LATEST_HOME" >> "$GITHUB_ENV"
          sudo apt-get update && sudo apt-get install -y gcc-aarch64-linux-gnu

      - run: flutter pub get
      # `dart tool/...`, а не `dart run`: так build hook не запускается.
      - run: dart tool/build_native.dart ${{ matrix.build }}

      - uses: actions/upload-artifact@v4
        with:
          name: prebuilt-${{ runner.os }}
          path: native/prebuilt/
          if-no-files-found: error

  # Склеивает три артефакта в один: native/prebuilt/<12 папок>.
  merge:
    needs: build
    runs-on: ubuntu-latest
    steps:
      - uses: actions/download-artifact@v4
        with:
          pattern: prebuilt-*
          merge-multiple: true
          path: prebuilt/
      - name: Проверить, что есть все 12
        run: |
          ls -R prebuilt/
          test "$(ls prebuilt | wc -l)" -eq 12
      - uses: actions/upload-artifact@v4
        with:
          name: prebuilt
          path: prebuilt/
```

Как пользоваться:
1. Поменяли Rust и запушили. Workflow запускается сам: у него стоит `paths: [native/**]`. Можно запустить и вручную: Actions → native → Run workflow.
2. Скачайте артефакт `prebuilt` и распакуйте его в `native/prebuilt/`, заменив старое.
3. Закоммитьте.

Пока вы этого не сделали, у коллег с Rust в режиме `auto` всё собирается через cargo. У коллег без Rust будет ошибка «устарел», а не тихая работа на старом коде.

### 12.8. Строгий режим

Для CI приложения без Rust, или чтобы никогда не собирать Rust локально, добавьте в `pubspec.yaml`:

```yaml
hooks:
  user_defines:
    rusttest4:
      source: prebuilt
```

Наоборот, `source: build` всегда собирает через cargo. Это удобно, когда правите Rust и не хотите каждый раз обновлять `prebuilt/`.

---

## 13. Память: кто и когда её освобождает

Вопрос: Rust-логика используется на одной странице приложения. Что будет с памятью, когда страницу закрыли?

**Коротко:** сборщик мусора Dart освобождает только память Dart. Память, которую выделил Rust, он не видит. Её освобождает Rust: сам, если она не вышла за пределы функции, или когда Dart вызовет функцию освобождения.

### 13.1. Что где живёт

| Что | Чья память | Когда освобождается |
| --- | --- | --- |
| Сама библиотека `libnative` (код) | процесса | никогда: загружается при первом вызове и не выгружается до конца процесса |
| `static` в Rust (`COUNTER`) | Rust | никогда. Закрыли страницу, значение осталось. Открыли снова, и `counter_value()` вернёт старое |
| Локальные переменные внутри Rust-функции (`Vec`, `String`, `Box`) | Rust | сами, в конце функции (`drop`). Ничего делать не надо |
| `int`, `double`, `bool` в аргументах и результате | копируются | освобождать нечего |
| Указатель, который вернул Rust (`into_raw`: строка, объект) | Rust | только когда Dart вызовет `*_free`. Не вызвал — утечка |
| Строка, которую передал Dart (`toNativeUtf8`) | нативная куча (malloc) | только `calloc.free` или `arena` |
| Поля `State`, другие Dart-объекты | Dart | сборщик мусора, после того как страницу убрали |

- В rusttest3 (`native_add`, `counter_add`) освобождать нечего: там только `int`.
- Счётчик живёт в `static` и переживает закрытие страницы. Если каждой странице нужен свой, свежий, делайте объект, как в 13.2.
- Когда процесс приложения завершён, ОС забирает всю его память: и Rust, и Dart.

### 13.2. Rust-объект на время жизни страницы

Схема:
1. Rust создаёт объект в куче и отдаёт Dart указатель (`Box::into_raw`). С этого момента Rust сам его не освободит.
2. Dart держит указатель, пока открыта страница.
3. В `dispose()` страницы Dart вызывает `calc_free`. `Box::from_raw` возвращает владение Rust, и `drop` освобождает объект вместе со всем, что внутри (`Vec`).

`native/src/calc.rs` (и `pub mod calc;` в `native/src/lib.rs`):

```rust
//! Объект, который живёт, пока открыта страница.
use std::sync::atomic::{AtomicI64, Ordering};

/// Сколько `Calc` сейчас живо. Только для проверки, что нет утечек.
static LIVE: AtomicI64 = AtomicI64::new(0);

/// Хранит введённые числа. Поля Dart не видит: для него это просто указатель.
pub struct Calc {
    numbers: Vec<i64>,
}

impl Drop for Calc {
    fn drop(&mut self) {
        LIVE.fetch_sub(1, Ordering::SeqCst);
    }
}

/// Создаёт `Calc`. Освободить через `calc_free`.
#[unsafe(no_mangle)]
pub extern "C" fn calc_new() -> *mut Calc {
    LIVE.fetch_add(1, Ordering::SeqCst);
    Box::into_raw(Box::new(Calc { numbers: Vec::new() }))
}

/// Добавляет число и возвращает сумму всех чисел.
///
/// # Safety
/// `calc` получен из `calc_new` и ещё не освобождён.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn calc_push(calc: *mut Calc, value: i64) -> i64 {
    let calc = unsafe { &mut *calc };
    calc.numbers.push(value);
    calc.numbers.iter().sum()
}

/// Освобождает `Calc` вместе с его `Vec`.
///
/// # Safety
/// `calc` получен из `calc_new` и ещё не освобождён (или null).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn calc_free(calc: *mut Calc) {
    if !calc.is_null() {
        drop(unsafe { Box::from_raw(calc) });
    }
}

/// Сколько `Calc` сейчас не освобождено.
#[unsafe(no_mangle)]
pub extern "C" fn calc_live_count() -> i64 {
    LIVE.load(Ordering::SeqCst)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn new_push_free() {
        let before = calc_live_count();
        let calc = calc_new();
        assert_eq!(unsafe { calc_push(calc, 2) }, 2);
        assert_eq!(unsafe { calc_push(calc, 3) }, 5);
        unsafe { calc_free(calc) };
        assert_eq!(calc_live_count(), before);
    }
}
```

- cbindgen делает из `Calc` непрозрачный тип `typedef struct Calc Calc;`: поля в `.h` не попадают. ffigen делает из него `final class Calc extends ffi.Opaque {}`.
- ffigen при этом пишет `[WARNING]: No definition found for declaration ... Calc`. Для непрозрачного типа это нормально.
- `calc_live_count` и `LIVE` нужны только для проверки утечек, в своём коде их можно не делать.

`lib/src/calc.dart`: обёртка

```dart
import 'dart:ffi';

import 'native_bindings.g.dart' as raw;

/// Rust-объект `Calc`. Его память выделил Rust, сборщик мусора Dart о ней
/// не знает. Освобождаем сами в [dispose]; NativeFinalizer — страховка,
/// если [dispose] забыли вызвать.
final class Calc implements Finalizable {
  Calc() : _ptr = raw.calc_new() {
    _finalizer.attach(this, _ptr.cast(), detach: this);
  }

  static final _finalizer = NativeFinalizer(
    Native.addressOf<NativeFunction<Void Function(Pointer<raw.Calc>)>>(
      raw.calc_free,
    ).cast(),
  );

  /// Сколько `Calc` сейчас живо в Rust. Для тестов и отладки.
  static int get liveCount => raw.calc_live_count();

  Pointer<raw.Calc> _ptr;

  /// Добавляет число, возвращает сумму.
  int push(int value) {
    if (_ptr == nullptr) throw StateError('Calc уже освобождён');
    return raw.calc_push(_ptr, value);
  }

  /// Освобождает память в Rust. Повторный вызов ничего не делает.
  void dispose() {
    if (_ptr == nullptr) return;
    _finalizer.detach(this); // иначе finalizer освободит второй раз
    raw.calc_free(_ptr);
    _ptr = nullptr;
  }
}
```

`lib/calc_page.dart`: страница

```dart
import 'package:material_ui/material_ui.dart';

import 'src/calc.dart';

/// Страница со своим Rust-объектом: создаётся с ней, освобождается с ней.
class CalcPage extends StatefulWidget {
  const CalcPage({super.key});

  @override
  State<CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<CalcPage> {
  final _calc = Calc(); // память в Rust выделена здесь
  int _sum = 0;

  @override
  void dispose() {
    _calc.dispose(); // страницу закрыли — память в Rust освобождена
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Calc')),
    body: Center(
      child: FilledButton(
        onPressed: () => setState(() => _sum = _calc.push(5)),
        child: Text('Сумма: $_sum'),
      ),
    ),
  );
}
```

`test/calc_test.dart`

```dart
import 'package:rusttest4/calc_page.dart';
import 'package:rusttest4/src/calc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('dispose освобождает память в Rust', () {
    final before = Calc.liveCount;
    final calc = Calc();
    expect(Calc.liveCount, before + 1);
    expect(calc.push(2), 2);
    expect(calc.push(3), 5);

    calc.dispose();
    expect(Calc.liveCount, before);
    calc.dispose(); // второй раз — ничего
    expect(Calc.liveCount, before);
    expect(() => calc.push(1), throwsStateError);
  });

  testWidgets('закрыли страницу — Calc освобождён', (tester) async {
    final before = Calc.liveCount;
    await tester.pumpWidget(const MaterialApp(home: CalcPage()));
    expect(Calc.liveCount, before + 1);

    await tester.tap(find.text('Сумма: 0'));
    await tester.pump();
    await tester.tap(find.text('Сумма: 5'));
    await tester.pump();
    expect(find.text('Сумма: 10'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // страницы больше нет
    expect(Calc.liveCount, before);
  });
}
```

Правила:
- **`dispose()` в `State` — главное место.** Создали объект в поле или в `initState`, освобождаете в `dispose`. Не в `deactivate` и не в `build`.
- **`NativeFinalizer` — страховка, а не замена `dispose`.** Он срабатывает после сборки мусора, а когда она будет, заранее неизвестно. Проверено: 1000 объектов `Calc` без `dispose` освободились после нескольких сборок мусора.
- **`detach` в `dispose()` обязателен.** Иначе finalizer потом вызовет `calc_free` второй раз (double free), и приложение упадёт.
- **После `dispose` указатель равен `nullptr`.** Повторный `dispose` ничего не делает, а `push` бросает `StateError`. Обращение к освобождённой памяти (use-after-free) роняет приложение целиком, это не Dart-исключение.
- **`implements Finalizable`** не даёт Dart собрать объект, пока идёт вызов с его указателем.
- **Большой Rust-объект** (картинка, аудиобуфер): передайте размер, `_finalizer.attach(this, _ptr.cast(), detach: this, externalSize: bytes)`. Без этого сборщик мусора не знает про Rust-память и не торопится. Этот параметр я не проверял.
- **Объект нужен нескольким страницам:** создайте его выше по дереву (в scope, провайдере) и освобождайте там же, в его `dispose`.
- **`Native.addressOf` здесь из `dart:ffi`.** Если в том же файле импортирована обёртка `Native` из шага 6, имена столкнутся: импортируйте её с префиксом или назовите иначе.

### 13.3. Строки: короче через `arena`

`Native.greet` из шага 6 работает по тому же правилу: `native_free_string` для того, что выделил Rust, `calloc.free` для того, что выделил Dart. С `arena` (так делает pixer) Dart-сторону освобождать вручную не нужно:

```dart
  static String greet(String name) => using((arena) {
    // Всё, что выделено через arena, освободится при выходе из using.
    final result = raw.native_greet(name.toNativeUtf8(allocator: arena).cast());
    try {
      return result.cast<Utf8>().toDartString();
    } finally {
      raw.native_free_string(result); // это выделил Rust — освобождает Rust
    }
  });
```

Это замена метода `greet` в `abstract final class Native` из шага 6.

### 13.4. Как проверить, что нет утечек

- **Счётчик живых объектов в Rust**, как `calc_live_count`: тест открывает и закрывает страницу и сравнивает числа (`test/calc_test.dart` выше).
- **DevTools → Memory** считает Dart-кучу, Rust-объектов в ней нет. Rust-память видна только в общей памяти процесса (RSS).
- **Нативные профайлеры:** Xcode Instruments (Allocations, Leaks) для iOS и macOS, Android Studio Profiler (Native memory) для Android.

> **Проверено** на macOS: `cargo test`, `flutter test` (оба теста из 13.2), `flutter analyze`. Отдельно проверены страховка `NativeFinalizer` (1000 объектов без `dispose`) и вариант с `arena`. На устройстве не запускал.

---

## 14. Асинхронность: долгий Rust без зависания UI

**Главное:** вызов через FFI всегда синхронный. `@Native`-функция не может вернуть `Future`. Пока Rust работает, isolate, который его вызвал, стоит. Во Flutter главный isolate рисует UI, поэтому вызов на 300 мс — это около 18 пропущенных кадров при 60 Гц.

Асинхронность делается одним из способов:

| Способ | Когда подходит | Кто даёт поток |
| --- | --- | --- |
| Обычный вызов | функция быстрая (микросекунды): `native_add`, `counter_add` | никто, всё в текущем isolate |
| `Isolate.run(() => raw.f(...))` | одна долгая функция, результат приходит один раз | Dart: новый isolate |
| `NativeCallable.listener` и поток в Rust | нужен прогресс или много событий; Rust сам решает, когда звать | Rust: `thread::spawn`, tokio |

- **frustbite** использует `Isolate.run` в `lib/src/backend_native.dart` (`waveformAsync`, `decodeAsync`, `renderAsync`).
- **pixer** обходится только синхронными вызовами, многие помечены `isLeaf`.

### 14.1. Rust: `native/src/work.rs`

Подключается строкой `pub mod work;` в `native/src/lib.rs`.

```rust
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
```

- Тип `extern "C" fn(...)` cbindgen превращает в `typedef void (*WorkCallback)(int64_t progress, int64_t result);`.
- **В `tool/ffigen.dart` добавьте строку в `Visitor`:**
  ```dart
  typealias: (node) => node.isIncluded = TypealiasInclude.ifUsed,
  ```
  Тогда ffigen создаст `WorkCallbackFunction` и `DartWorkCallbackFunction`. Без этой строки тип callback-а будет расписан прямо в сигнатуре `work_sum_start`, и в Dart его придётся повторять вручную. `= true` здесь не скомпилируется: это enum, а не `bool`.

### 14.2. Dart: `lib/src/work.dart`

```dart
import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'native_bindings.g.dart' as raw;

abstract final class Work {
  /// Синхронно: текущий isolate (во Flutter это UI) ждёт, пока Rust считает.
  static int sumSync(int n, {int ms = 0}) => raw.work_sum(n, ms);

  /// Через Isolate.run: тот же синхронный вызов, но в отдельном isolate.
  static Future<int> sum(int n, {int ms = 0}) =>
      Isolate.run(() => raw.work_sum(n, ms));

  /// Через поток Rust: Rust сам запускает поток и шлёт прогресс в callback.
  static Future<int> sumWithProgress(
    int n, {
    int ms = 0,
    void Function(int percent)? onProgress,
  }) {
    final done = Completer<int>();
    late final NativeCallable<raw.WorkCallbackFunction> callback;
    callback = NativeCallable<raw.WorkCallbackFunction>.listener((
      int progress,
      int result,
    ) {
      onProgress?.call(progress);
      if (progress == 100) {
        callback.close(); // Rust больше не позовёт — закрываем
        done.complete(result);
      }
    });
    raw.work_sum_start(n, ms, callback.nativeFunction);
    return done.future;
  }
}
```

**`Isolate.run`:**
- создаёт isolate, выполняет в нём функцию, возвращает результат, и isolate завершается;
- Rust-библиотека видна из любого isolate, ничего настраивать не надо;
- замыкание может захватывать только то, что можно отправить в другой isolate: числа, строки, списки. `Finalizable`-объект нельзя, см. 14.4;
- создание isolate-а стоит времени. Для очень частых мелких вызовов держат один долгоживущий isolate (`Isolate.spawn` и `SendPort`).

**`NativeCallable.listener`:**
- даёт указатель на C-функцию (`nativeFunction`), которую можно звать из любого потока;
- вызов не выполняется сразу, он встаёт в очередь событий isolate-а. Dart-функция выполнится, когда isolate освободится. Поэтому callback возвращает только `void`, и Rust не ждёт Dart;
- **`close()` обязателен.** Открытый listener держит isolate живым. Закрывайте после последнего вызова из Rust. Если Rust вызовет уже закрытый callback, поведение не определено, приложение может упасть;
- `NativeCallable.isolateLocal` для потоков Rust не подходит: его можно звать только из того же потока и только во время вызова из Dart.

### 14.3. Страница: `lib/work_page.dart`

```dart
import 'package:material_ui/material_ui.dart';

import 'src/work.dart';

/// Долгая работа в Rust, а UI не зависает и показывает прогресс.
class WorkPage extends StatefulWidget {
  const WorkPage({super.key});

  @override
  State<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends State<WorkPage> {
  String _status = 'Готово к запуску';

  Future<void> _start() async {
    final sum = await Work.sumWithProgress(
      1000000,
      ms: 2000,
      onProgress: (p) {
        if (mounted) setState(() => _status = 'Считаю: $p%');
      },
    );
    // Страницу могли закрыть, пока Rust считал.
    if (mounted) setState(() => _status = 'Сумма: $sum');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Work')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(_status),
          const CircularProgressIndicator(), // крутится — UI не завис
          FilledButton(onPressed: _start, child: const Text('Посчитать')),
        ],
      ),
    ),
  );
}
```

- **`if (mounted)` обязателен.** Rust досчитает, даже если страницу закрыли, и `setState` после `dispose` бросит ошибку.
- `CircularProgressIndicator` крутится всё время подсчёта: UI не завис.

### 14.4. Rust-объект из раздела 13 в другом isolate

Добавьте в класс `Calc` (`lib/src/calc.dart`) этот метод и `import 'dart:isolate';`:

```dart
  /// То же, что [push], но в отдельном isolate.
  Future<int> pushAsync(int value) async {
    if (_ptr == nullptr) throw StateError('Calc уже освобождён');
    // Calc — Finalizable, в другой isolate его не отправить. Отправляем адрес.
    final address = _ptr.address;
    try {
      return await Isolate.run(
        () => raw.calc_push(Pointer.fromAddress(address), value),
      );
    } finally {
      _keepAlive(); // this нужен и после await: finalizer не сработает раньше
    }
  }

  @pragma('vm:never-inline')
  void _keepAlive() {}
```

- **`Calc` в другой isolate не отправить.** Если захватить `calc` в замыкании, `Isolate.run` упадёт с `Illegal argument in isolate message: object is unsendable ... Class: Calc` (проверено). Поэтому отправляем адрес, обычное `int`. Так же делает frustbite.
- **`_keepAlive()` после `await`** держит `this` живым до конца вызова. Иначе сборщик мусора мог бы собрать `Calc`, `NativeFinalizer` освободил бы память, а Rust в это время ещё работал бы с ней. `vm:never-inline` не даёт компилятору выбросить пустой вызов.
- **Не вызывайте `dispose()`, пока `pushAsync` не завершился.** Rust будет работать с освобождённой памятью, и приложение упадёт.
- **Два вызова одновременно** — это `&mut` к одному объекту из двух потоков, гонка данных. Либо не запускайте их параллельно, либо держите данные в Rust под `Mutex`.

### 14.5. `test/work_test.dart`

```dart
import 'dart:async';

import 'package:rusttest4/src/calc.dart';
import 'package:rusttest4/src/work.dart';
import 'package:rusttest4/work_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Сколько раз сработал таймер, пока шла работа. 0 — isolate был занят.
Future<int> ticksDuring(FutureOr<void> Function() work) async {
  var ticks = 0;
  final timer = Timer.periodic(
    const Duration(milliseconds: 10),
    (_) => ticks++,
  );
  await work();
  final result = ticks;
  timer.cancel();
  return result;
}

void main() {
  test('синхронный вызов блокирует isolate', () async {
    expect(await ticksDuring(() => Work.sumSync(100, ms: 300)), 0);
  });

  test('Isolate.run не блокирует', () async {
    late int sum;
    final ticks = await ticksDuring(() async {
      sum = await Work.sum(100, ms: 300);
    });
    expect(sum, 5050);
    expect(ticks, greaterThan(5));
  });

  test('callback из потока Rust: прогресс и результат', () async {
    final progress = <int>[];
    final sum = await Work.sumWithProgress(
      100,
      ms: 200,
      onProgress: progress.add,
    );
    expect(sum, 5050);
    expect(progress, [0, 25, 50, 75, 100]);
  });

  test('Rust-объект в Isolate.run', () async {
    final calc = Calc();
    expect(await calc.pushAsync(2), 2);
    expect(await calc.pushAsync(3), 5);
    calc.dispose();
  });

  testWidgets('страница показывает результат', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WorkPage()));
    await tester.tap(find.text('Посчитать'));
    // Настоящее время: Rust работает в своём потоке.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2500)),
    );
    await tester.pump();
    expect(find.text('Сумма: 500000500000'), findsOneWidget);
  });
}
```

- Таймер считает, сколько раз isolate успел заняться другими делами, пока шла работа. После синхронного вызова получается 0, после `Isolate.run` — больше 5.
- В `testWidgets` время ненастоящее, а поток Rust работает в настоящем. Поэтому ожидание идёт через `tester.runAsync`.

### 14.6. Что ещё бывает (не проверял)

- **Отмена.** В Rust-объект задачи кладут `AtomicBool`, функция `*_cancel` ставит флаг, поток Rust его проверяет и выходит.
- **Поток событий.** Если listener вызывается много раз без конца, вместо `Completer` берут `StreamController` и закрывают listener в `onCancel`.
- **async в Rust (tokio).** Rust держит `static RUNTIME: OnceLock<Runtime>`, запускает задачу через `RUNTIME.spawn(...)` и по завершении зовёт тот же callback. Для Dart это выглядит так же, как `NativeCallable.listener` из 14.2.
- **Ошибки.** Если поток Rust паникует, callback никто не позовёт, и `Future` повиснет навсегда. Ловите панику через `std::panic::catch_unwind` и передавайте в callback код ошибки.
- **`isLeaf`.** Очень быстрые функции можно пометить в `Visitor`: `node.isLeaf = true`. Такой вызов дешевле, но функция не должна долго работать и не может вызывать Dart. frustbite помечает так только список дешёвых функций (`_leafSymbols` в `tool/generate_bindings.dart`).

> **Проверено** на macOS: `cargo test`, `flutter test` (5 тестов из 14.5 и тесты из 13.2), `flutter analyze`. На устройстве не запускал.

---

## Ссылки

**ffigen**
- [pub.dev/packages/ffigen](https://pub.dev/packages/ffigen): Getting Started, требования, конфигурация.
- [API: FfiGenerator, Input, Output, Visitor](https://pub.dev/documentation/ffigen/latest/ffigen/).
- [FAQ](https://github.com/dart-lang/native/blob/main/pkgs/ffigen/doc/faq.md): переименование, фильтры, строки, enum-ы, макросы.
- [Частые ошибки](https://github.com/dart-lang/native/blob/main/pkgs/ffigen/doc/errors.md).
- [Примеры](https://github.com/dart-lang/native/tree/main/pkgs/ffigen/example).
- [Changelog](https://pub.dev/packages/ffigen/changelog): мажорные версии ломают API.
- [Миграция с YAML на Dart API](https://github.com/dart-lang/native/tree/main/pkgs/ffigen/skills/ffigen-migrate-yaml-to-dart). Статьи с `ffigen.yaml` устарели.

**cbindgen**
- [docs.md: все опции cbindgen.toml](https://github.com/mozilla/cbindgen/blob/master/docs.md).
- [template.toml со значениями по умолчанию](https://github.com/mozilla/cbindgen/blob/master/template.toml).

**dart:ffi, hooks, Flutter**
- [C interop using dart:ffi (dart.dev)](https://dart.dev/server/c-interop).
- [dart:ffi во Flutter (docs.flutter.dev)](https://docs.flutter.dev/interop/dart-ffi).
- [FFIgen во Flutter (docs.flutter.dev)](https://docs.flutter.dev/interop/ffigen).
- [Build hooks (dart.dev)](https://dart.dev/tools/hooks).
- [package:hooks](https://pub.dev/packages/hooks), [package:code_assets](https://pub.dev/packages/code_assets), [package:ffi](https://pub.dev/packages/ffi).

**Rust**
- [rustup](https://rustup.rs), [список таргетов](https://doc.rust-lang.org/rustc/platform-support.html).
- [Rust FFI в Rustonomicon](https://doc.rust-lang.org/nomicon/ffi.html).
- [`unsafe(no_mangle)` в edition 2024](https://doc.rust-lang.org/edition-guide/rust-2024/unsafe-attributes.html).

**Живые примеры**
- frustbite, сборка всех платформ: [`.github/workflows/build_release.yaml`](frustbite/.github/workflows/build_release.yaml), [`tool/build.dart`](frustbite/packages/frustbite/tool/build.dart), [`hook/build.dart`](frustbite/packages/frustbite/hook/build.dart), [`native/build.rs`](frustbite/native/build.rs), [`native/.cargo/config.toml`](frustbite/native/.cargo/config.toml).
- pixer, сборка всех платформ: [`build_release.yaml`](https://github.com/hawkkiller/pixer/blob/main/.github/workflows/build_release.yaml), [`native/.cargo/config.toml`](https://github.com/hawkkiller/pixer/blob/main/native/.cargo/config.toml), [`native/rust-toolchain.toml`](https://github.com/hawkkiller/pixer/blob/main/native/rust-toolchain.toml).
- frustbite: [`tool/generate_bindings.dart`](frustbite/packages/frustbite/tool/generate_bindings.dart), [`native/cbindgen.toml`](frustbite/native/cbindgen.toml), `hook/build.dart`. Это большой реальный вариант: `isLeaf`, `assetId`, отдельные enum-ы.
- [hawkkiller/pixer](https://github.com/hawkkiller/pixer): пример из Flutter-чата, с build hooks. Смотреть:
  - [`hook/build.dart`](https://github.com/hawkkiller/pixer/blob/main/packages/pixer/hook/build.dart): скачивание готовых бинарников;
  - [`lib/src/backend_native.dart`](https://github.com/hawkkiller/pixer/blob/main/packages/pixer/lib/src/backend_native.dart): обёртка с `NativeFinalizer`;
  - [`tool/generate_bindings.dart`](https://github.com/hawkkiller/pixer/blob/main/packages/pixer/tool/generate_bindings.dart): ffigen 20.
- [native_toolchain_rust](https://pub.dev/packages/native_toolchain_rust): готовый `RustBuilder` для hook-а вместо ручного `cargo build`.

**Связанные заметки**
- [ffigen-guide.md](ffigen-guide.md): тот же путь на чистом Dart (без Flutter), плюс структуры.
- [flutter-native-calls.md](flutter-native-calls.md): теория (потоки, platform channels, FFI, hooks).
