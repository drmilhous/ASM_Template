# Lists and hash maps for ASM_Template

Two ways to get a list and a hash map in an assembly program. Both give the same demo output, so you can compare them line by line.

| Folder | What it is | Platforms |
|---|---|---|
| [`c/`](c/) | **Written in C.** `ds.h` / `ds.c`: a growable array of 64-bit integers and a string-keyed hash map. Assembly calls them like any C function (`call list_push`, `bl map_get`). | All: the C code is portable; demos for x86-64 (NASM) and ARM64 (GNU as) |
| [`asm/`](asm/) | **Written in assembly only.** A singly linked list and a chained hash map, with a bump allocator over a static array, so no `malloc` and no libc. | x86-64 (NASM) and ARM64 (GNU as) |

Use `c/` when you just need the data structure. Use `asm/` to see how it is built: node layouts, pointer chasing, the FNV-1a hash loop, bucket chains.

## Build

From each folder (Linux, macOS, or Windows via MSYS2; Visual Studio users run `.\quickBuild.ps1`):

    cd c                      cd asm
    make test                 make demo_x64        # x86-64
    make demo_nasm            make demo_arm64      # ARM64
    make demo_gas

Like the other examples they are ASM_Template programs (`asm_main` + the template's `io` library + `driver.c`). The Makefiles find the template three folders up; set `ASM_TEMPLATE_HOME` or pass `T=/path/to/ASM_Template` if you moved things.

## The API

| | C library (`c/`) | Assembly (`asm/`) |
|---|---|---|
| list type | dynamic array: O(1) `get`, amortised O(1) `push` | linked list: O(1) `push` / `push_front` / `pop_front`, O(n) `get` |
| list calls | `list_new`, `list_push`, `list_get`, `list_set`, `list_pop`, `list_len`, `list_free` | `list_new`, `list_push`, `list_push_front`, `list_get`, `list_pop_front`, `list_len` |
| map calls | `map_new`, `map_put`, `map_get`, `map_has`, `map_remove`, `map_len`, `map_next`, `map_free` | `map_new`, `map_put`, `map_get`, `map_len` |
| keys | copied by the map | the map keeps your pointer: the string must outlive the map |
| growth | map doubles its bucket array | fixed 64 buckets (chains just get longer); 1 MB arena, nothing freed |
| not found | return value 0, result through an out pointer | `rdx` / `x1` = 0 |
| calling convention | the platform's C convention (see `c/ds.h`) | our own, documented at the top of `ds_x64.asm` / `ds_arm64.S`: arguments in `rcx, rdx, r8` or `x0, x1, x2` |

The values are 64-bit integers. To store something bigger, store a pointer to it.

## Checked

- Linux x86-64: C test under AddressSanitizer and UBSan, both demos, plus a 500-key stress test of the assembly list and map.
- Linux ARM64: both demos, cross-built with `aarch64-linux-gnu-gcc` and run under `qemu-aarch64`.
- Not run: macOS (Intel or Apple Silicon), Windows x64, Windows ARM64. The macOS and Windows paths follow the conventions of `Examples/AVX` (underscore prefix, shadow space, `quickBuild.ps1`) but have not been executed.
