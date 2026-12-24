// demo_gas.S: use the C list and hash map (ds.c) from ARM64 assembly.
// An ASM_Template program: asm_main + the template's ARM I/O library + driver.c, plus ds.c.
// Build: make demo_gas     (see the Makefile for Linux / macOS / Windows notes)
//
// ARM64 passes the first arguments in x0, x1, x2, x3 on every operating system, and the result
// comes back in x0, so the same code runs on Linux, macOS and Windows. Only the symbol name
// differs: macOS puts an underscore in front of C names.

#include "platform.h"

#if defined(__APPLE__)
#define C(name) _##name
#else
#define C(name) name
#endif

    .globl ASM_MAIN

    .data
s_list:    .asciz "--- list (C dynamic array) ---"
s_map:     .asciz "--- hash map (C chaining table) ---"
s_len:     .asciz "length = "
s_open:    .asciz "list["
s_close:   .asciz "] = "
s_eq:      .asciz " = "
s_missing: .asciz "(missing)"
k_apple:   .asciz "apple"
k_banana:  .asciz "banana"
k_cherry:  .asciz "cherry"
k_durian:  .asciz "durian"

// LIST_PUSH value : list_push(list, value)      (the list is kept in x19)
.macro LIST_PUSH value
    mov  x0, x19
    mov  x1, #\value
    bl   C(list_push)
.endm

// MAP_PUT key, value : map_put(map, key, value)  (the map is kept in x20)
.macro MAP_PUT key, value
    mov  x0, x20
    ADDR x1, \key
    mov  x2, #\value
    bl   C(map_put)
.endm

// MAP_SHOW key : print "key = value", or "key = (missing)"
.macro MAP_SHOW key
    PRINT_STR \key
    PRINT_STR s_eq
    mov  x0, x20
    ADDR x1, \key
    add  x2, sp, #16                // out parameter: where map_get writes the value
    bl   C(map_get)                 // w0 = 1 found, 0 missing
    cbz  w0, 1f
    ldr  x22, [sp, #16]
    PRINT_INT w22
    b    2f
1:  PRINT_STR s_missing
2:  PRINT_NL
.endm

    .text
    .balign 4
ASM_MAIN:
    stp  x29, x30, [sp, #-64]!      // frame: [sp+16] = out parameter, x19..x22 saved above it
    mov  x29, sp
    stp  x19, x20, [sp, #32]        // x19 = list, x20 = map
    stp  x21, x22, [sp, #48]        // x21 = loop index, x22 = scratch that survives library calls

    // ---- list ----
    PRINT_STR s_list
    PRINT_NL
    bl   C(list_new)
    mov  x19, x0
    LIST_PUSH 10
    LIST_PUSH 20
    LIST_PUSH 30
    LIST_PUSH 40

    PRINT_STR s_len
    mov  x0, x19
    bl   C(list_len)
    mov  w22, w0
    PRINT_INT w22
    PRINT_NL

    mov  x21, #0
.list_loop:
    mov  x0, x19
    mov  x1, x21
    add  x2, sp, #16
    bl   C(list_get)
    cbz  w0, .list_done             // 0 = index past the end
    ldr  x22, [sp, #16]
    PRINT_STR s_open
    PRINT_INT w21
    PRINT_STR s_close
    PRINT_INT w22
    PRINT_NL
    add  x21, x21, #1
    b    .list_loop
.list_done:
    mov  x0, x19
    bl   C(list_free)

    // ---- hash map ----
    PRINT_STR s_map
    PRINT_NL
    bl   C(map_new)
    mov  x20, x0
    MAP_PUT k_apple, 3
    MAP_PUT k_banana, 5
    MAP_PUT k_cherry, 7
    MAP_PUT k_apple, 4              // same key again: replaces the value

    PRINT_STR s_len
    mov  x0, x20
    bl   C(map_len)
    mov  w22, w0
    PRINT_INT w22
    PRINT_NL

    MAP_SHOW k_apple
    MAP_SHOW k_banana
    MAP_SHOW k_cherry
    MAP_SHOW k_durian               // never inserted
    mov  x0, x20
    bl   C(map_free)

    mov  w0, #0
    ldp  x21, x22, [sp, #48]
    ldp  x19, x20, [sp, #32]
    ldp  x29, x30, [sp], #64
    ret

    GNU_STACK_NOTE
