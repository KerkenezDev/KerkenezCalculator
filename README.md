<div align="center">

# ⚡ `kcal` — KerkenezCalculator

### **We rewrote the Rust calculator rewrite in raw x86 NASM assembly because `cargo` was holding humanity back.**

![Binary Size](https://img.shields.io/badge/binary_size-2%2C048_bytes-00f5a0?style=for-the-badge)
![Heap Allocations](https://img.shields.io/badge/heap_allocations-0_bytes-00d9f5?style=for-the-badge)
![Dependencies](https://img.shields.io/badge/crates_%2F_npm-0-00f5a0?style=for-the-badge)
![FPU](https://img.shields.io/badge/FPU-80--bit_x87-38bdf8?style=for-the-badge)
![License](https://img.shields.io/badge/license-MIT-8b949e?style=for-the-badge)

*Zero-cost abstractions? Cute. Try **zero abstractions**.*

</div>

---

## Why We Abandoned Rust

Last Tuesday, someone on Hacker News posted a **blazingly fast, fearless-concurrency, memory-safe** Rust CLI calculator (`calc-rs`). It only took **412 crates**, **3 minutes of `rustc`**, and **8.4 MB** on disk to compute `2 + 2`.

We looked at `target/release/calc-rs.exe` and felt physically ill. Why does adding two integers require `tokio`, `serde`, `clap`, `unicode-width`, and a `Cargo.lock` longer than *War and Peace*?

So we threw away the borrow checker, deleted the C runtime, fired the linker, hand-forged a Windows **PE32 executable header** byte-by-byte in pure **32-bit x86 NASM assembly**, and shipped a working 4-operation terminal calculator in **2,048 bytes** — smaller than most developers' `.gitignore`.

---

## Benchmarks (Totally Unbiased & Peer-Reviewed*)

### 1. Binary Footprint Comparison

![Binary Footprint Comparison](assets/chart-binary-size.svg)

`kcal.exe` fits comfortably inside a single HTTP header, **4,101x smaller** than a "minimal" Rust CLI binary and **11,425,781x smaller** than MATLAB R2026a.

### 2. Cold Start + Compute Latency (`2 + 2`)

![Cold Start Latency Comparison](assets/chart-cold-start.svg)

While Windows Calculator is still negotiating Fluent Design acrylic blur shaders with the GPU and Excel is helpfully converting `2 + 2` into `Feb 2`, `kcal.exe` has already entered the kernel, folded two 80-bit x87 registers, flushed stdout, and retired to a farm upstate.

### 3. Heap Allocations & Memory Leaks (1,000,000 Operations)

![Heap Allocation and Leak Trajectory](assets/chart-memory-leaks.svg)

You cannot leak memory if **`HeapAlloc`, `VirtualAlloc`, `LocalAlloc`, `GlobalAlloc`, and `malloc` do not exist in your Import Address Table**. Every single variable in `kcal.exe` lives inside a fixed **256-byte stack frame** (`sub esp, 256`). When the process exits, the stack evaporates. Memory safety achieved without asking a compiler for permission.

### 4. Silicon Purity & Hype-to-Byte Scorecard

![Silicon Purity Scorecard](assets/chart-vibe-metrics.svg)

---

## Head-to-Head Industry Comparison

| Feature / Metric | `kcal.exe` (x86 NASM) | `calc-rs` (Rust) | Windows Calculator | MATLAB R2026a | Microsoft Excel | TI-84 Plus |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Disk Footprint** | **2,048 bytes** (real) | 8.4 MB | 64 MB | 23.4 GB | 4.1 GB | 128 KB ROM |
| **Cold Start (`2 + 2`)** | **0.0004 ms\*** | 14.2 ms | 3,840 ms | 14,720 ms | 9,400 ms | 600 ms |
| **Heap Memory Used** | **0 B** (real) | 4.2 MB | 78 MB | 1,840 MB | 620 MB | 24 KB RAM |
| **Memory Leaks / 1M Ops** | **0 B** (real) | 0 B (allegedly) | 24 MB | Escapes to swap | Crashes at row 1M | Battery dies |
| **Dependencies** | **0** (`kernel32.dll` only) | 412 crates | WinUI + Telemetry | JVM + 47 Toolboxes | Office 365 | 4x AAA |
| **FPU Precision** | **80-bit x87 Extended** | 64-bit IEEE-754 | Arbitrary + UI lag | 64-bit + JVM tax | 64-bit (`Feb 2`) | BCD |
| **Divides by Zero** | Prints `ERR: div/0` | `panic!()` | `"Cannot divide by zero"` | `Inf` (confidently) | `#DIV/0!` | `ERR:DIVIDE BY 0` |
| **Works Without Internet** | **Yes** | After `cargo vendor` | Probably | Checks license server | Calls OneDrive | Yes |
| **Supports `+ - * /`** | **Yes** | Yes | Yes | Yes | Converts to date | Yes |
| **Supports Graphing** | Ask `scripts/generate_charts.py` | Needs `plotters` | Yes | Yes ($2,350/yr) | Pie charts | Yes |

---

## Actual Architecture, Build & Usage (No Jokes Here)

Believe it or not, `kcal.exe` is a real, working, verified Windows PE32 console executable assembled directly from [`src/kcal.asm`](src/kcal.asm) with **no linker** (`nasm -f bin`).

### Real Verified Binary Breakdown

Verified on Windows 11 with `nasm 3.01` and `objdump`:

| Section / Component | Virtual Size | Raw Size on Disk | Notes |
| :--- | :--- | :--- | :--- |
| **PE32 Headers** (DOS + COFF + Optional + Section Table) | `0x188` (392 B) | `0x200` (512 B) | Hand-written in `.hdr`, `FileAlignment = 0x200` |
| **`.text`** (executable x86 + x87 code) | `0x323` (803 B) | `0x400` (1,024 B) | Entrypoint at RVA `0x1000`, `NX_COMPAT` enabled |
| **`.rdata`** (IAT, ILT, constants, 3 tiny strings) | `0x0DF` (223 B) | `0x200` (512 B) | Read-only data, 2 float constants (`10.0`, `1e6`) |
| **Total `kcal.exe`** | **1,418 B payload** | **2,048 bytes (2 KB)** | Zero `.reloc`, zero `.bss`, zero CRT, zero linker |

### Real Import Table (`objdump -p kcal.exe`)

Only **one DLL** (`kernel32.dll`) and **six Win32 functions** are imported:

```text
DLL Name: kernel32.dll
    GetStdHandle
    ReadFile
    WriteFile
    GetCommandLineA
    GetFileType
    ExitProcess
```

Zero heap allocators. Zero runtime DLLs. Zero telemetry.

### Build & Test

Requires **NASM** (`nasm` in `PATH`). Optionally **Python 3** to regenerate the SVG charts and **PowerShell** + `objdump` for the test suite.

```powershell
# Assemble kcal.exe (2,048 bytes)
.\build.ps1

# Assemble and run all CLI, piped REPL, and PE import audit tests
.\build.ps1 -Test

# Regenerate SVG benchmark charts
python scripts/generate_charts.py
```

### Usage

**CLI One-Shot Mode** (returns exit code `0` on success, `1` on error):

```powershell
.\kcal.exe 2 + 2
# 4

.\kcal.exe "7 / 2"
# 3.5

.\kcal.exe 0.1 + 0.2
# 0.3

.\kcal.exe 5 / 0
# ERR: div/0
```

**Interactive REPL / Piped Stdin Mode**:

```powershell
.\kcal.exe
> 100 - 42
58
> 6 * 7
42
> 10 / 3
3.333333
> q
```

Piped stdin automatically suppresses the `> ` prompt via `GetFileType(hStdin) == FILE_TYPE_CHAR`:

```powershell
"2 + 2`n10 * 5`nq" | .\kcal.exe
# 4
# 50
```

---

## Disclaimer

*\*The real binary size (`2,048 bytes`), section sizes (`803 B` `.text`, `223 B` `.rdata`), zero heap allocator imports, 80-bit x87 precision, and automated test results are **100% real and reproducible**. The cold-start latency numbers, MATLAB license trauma, negative CO2 emissions, and Excel turning `2 + 2` into `Feb 2` are satirical parody of "blazingly fast rewrite" READMEs.*

---

<div align="center">

**Built with raw opcodes and zero respect for abstractions.**

</div>
