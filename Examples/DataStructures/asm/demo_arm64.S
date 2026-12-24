// demo_arm64.S: use the list and hash map from ds_arm64.S (pure assembly, no C library for them).
// An ASM_Template program: asm_main + the template's ARM I/O library (printing only) + driver.c.
// Build: make demo_arm64
//
// Our functions take arguments in x0, x1, x2 and return x0 (value) and x1 (1 ok / 0 not).
// Printing goes through the template library, which is a C-style call that clobbers x0-x17,
// so the list and map pointers live in x19 and x20 (callee-saved).

#include "platform.h"

    .globl ASM_MAIN

    .data
s_list:    .asciz "--- linked list (assembly) ---"
s_map:     .asciz "--- hash map (assembly) ---"
s_len:     .asciz "length = "
s_popped:  .asciz "pop_front gives "
s_open:    .asciz "list["
s_close:   .asciz "] = "
s_eq:      .asciz " = "
s_missing: .asciz "(missing)"
k_apple:   .asciz "apple"
k_banana:  .asciz "banana"
k_cherry:  .asciz "cherry"
k_durian:  .asciz "durian"

// LIST_PUSH value / LIST_PUSH_FRONT value   (the list is kept in x19)
.macro LIST_PUSH value
    mov  x0, x19
    mov  x1, #\value
    bl   list_push
.endm
.macro LIST_PUSH_FRONT value
    mov  x0, x19
    mov  x1, #\value
    bl   list_push_front
.endm

// LIST_SHOW : print every item by index until list_get says the index is out of range
.macro LIST_SHOW
    mov  x21, #0
1:  mov  x0, x19
    mov  x1, x21
    bl   list_get
    cbz  x1, 2f                     // x1 = 0: past the end
    mov  x22, x0
    PRINT_STR s_open
    PRINT_INT w21
    PRINT_STR s_close
    PRINT_INT w22
    PRINT_NL
    add  x21, x21, #1
    b    1b
2:
.endm

// MAP_PUT key, value   (the map is kept in x20)
.macro MAP_PUT key, value
    mov  x0, x20
    ADDR x1, \key
    mov  x2, #\value
    bl   map_put
.endm

// MAP_SHOW key : print "key = value", or "key = (missing)"
.macro MAP_SHOW key
    PRINT_STR \key
    PRINT_STR s_eq
    mov  x0, x20
    ADDR x1, \key
    bl   map_get
    cbz  x1, 1f
    mov  x22, x0
    PRINT_INT w22
    b    2f
1:  PRINT_STR s_missing
2:  PRINT_NL
.endm

    .text
    .balign 4
ASM_MAIN:
    stp  x29, x30, [sp, #-48]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]        // x19 = list, x20 = map
    stp  x21, x22, [sp, #32]        // x21 = loop index, x22 = scratch that survives library calls

    // ---- list ----
    PRINT_STR s_list
    PRINT_NL
    bl   list_new
    mov  x19, x0
    LIST_PUSH 20
    LIST_PUSH 30
    LIST_PUSH 40
    LIST_PUSH_FRONT 10              // now 10 20 30 40

    PRINT_STR s_len
    mov  x0, x19
    bl   list_len
    mov  w22, w0
    PRINT_INT w22
    PRINT_NL
    LIST_SHOW

    PRINT_STR s_popped
    mov  x0, x19
    bl   list_pop_front
    mov  w22, w0
    PRINT_INT w22
    PRINT_NL
    LIST_SHOW                       // 20 30 40

    // ---- hash map ----
    PRINT_STR s_map
    PRINT_NL
    bl   map_new
    mov  x20, x0
    MAP_PUT k_apple, 3
    MAP_PUT k_banana, 5
    MAP_PUT k_cherry, 7
    MAP_PUT k_apple, 4              // same key again: replaces the value

    PRINT_STR s_len
    mov  x0, x20
    bl   map_len
    mov  w22, w0
    PRINT_INT w22
    PRINT_NL

    MAP_SHOW k_apple
    MAP_SHOW k_banana
    MAP_SHOW k_cherry
    MAP_SHOW k_durian               // never inserted

    mov  w0, #0
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #48
    ret

    GNU_STACK_NOTE
