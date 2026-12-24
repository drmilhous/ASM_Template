; demo_x64.asm: use the list and hash map from ds_x64.asm (pure assembly, no C library for them).
; An ASM_Template program: asm_main + the template's io.asm (printing only) + driver.c.
; Build: make demo_x64    (Linux/macOS)   or   .\quickBuild.ps1   (Windows)
;
; Our functions take arguments in rcx, rdx, r8 and return rax (value) and rdx (1 ok / 0 not).
; Printing goes through the template library, which is a C-style call that clobbers every
; caller-saved register, so the list and map pointers live in rbx and r12 (callee-saved).

%include "platform.inc"
default rel
global ASM_MAIN

extern list_new, list_push, list_push_front, list_get, list_pop_front, list_len
extern map_new, map_put, map_get, map_len

; LIST_PUSH value / LIST_PUSH_FRONT value
%macro LIST_PUSH 1
    mov  rcx, rbx
    mov  edx, %1
    call list_push
%endmacro
%macro LIST_PUSH_FRONT 1
    mov  rcx, rbx
    mov  edx, %1
    call list_push_front
%endmacro

; LIST_SHOW : print every item by index until list_get says the index is out of range
%macro LIST_SHOW 0
    xor  r13d, r13d
%%loop:
    mov  rcx, rbx
    mov  rdx, r13
    call list_get
    test edx, edx                   ; rdx = 0: past the end
    jz   %%done
    mov  r14, rax
    PRINT_STR s_open
    PRINT_INT r13d
    PRINT_STR s_close
    PRINT_INT r14d
    PRINT_NL
    inc  r13
    jmp  %%loop
%%done:
%endmacro

; MAP_PUT key_label, value
%macro MAP_PUT 2
    mov  rcx, r12
    lea  rdx, [%1]
    mov  r8d, %2
    call map_put
%endmacro

; MAP_SHOW key_label : print "key = value", or "key = (missing)"
%macro MAP_SHOW 1
    PRINT_STR %1
    PRINT_STR s_eq
    mov  rcx, r12
    lea  rdx, [%1]
    call map_get
    test edx, edx
    jz   %%missing
    mov  r14, rax
    PRINT_INT r14d
    jmp  %%done
%%missing:
    PRINT_STR s_missing
%%done:
    PRINT_NL
%endmacro

section .data
    s_list    db "--- linked list (assembly) ---", 0
    s_map     db "--- hash map (assembly) ---", 0
    s_len     db "length = ", 0
    s_popped  db "pop_front gives ", 0
    s_open    db "list[", 0
    s_close   db "] = ", 0
    s_eq      db " = ", 0
    s_missing db "(missing)", 0
    k_apple   db "apple", 0
    k_banana  db "banana", 0
    k_cherry  db "cherry", 0
    k_durian  db "durian", 0

section .text
ASM_MAIN:
    push rbp
    mov  rbp, rsp
    push rbx                        ; rbx = list
    push r12                        ; r12 = map
    push r13                        ; r13 = loop index
    push r14                        ; r14 = scratch that survives library calls

    ; ---- list ----
    PRINT_STR s_list
    PRINT_NL
    call list_new
    mov  rbx, rax
    LIST_PUSH 20
    LIST_PUSH 30
    LIST_PUSH 40
    LIST_PUSH_FRONT 10              ; now 10 20 30 40

    PRINT_STR s_len
    mov  rcx, rbx
    call list_len
    mov  r14d, eax
    PRINT_INT r14d
    PRINT_NL
    LIST_SHOW

    PRINT_STR s_popped
    mov  rcx, rbx
    call list_pop_front
    mov  r14, rax
    PRINT_INT r14d
    PRINT_NL
    LIST_SHOW                       ; 20 30 40

    ; ---- hash map ----
    PRINT_STR s_map
    PRINT_NL
    call map_new
    mov  r12, rax
    MAP_PUT k_apple, 3
    MAP_PUT k_banana, 5
    MAP_PUT k_cherry, 7
    MAP_PUT k_apple, 4              ; same key again: replaces the value

    PRINT_STR s_len
    mov  rcx, r12
    call map_len
    mov  r14d, eax
    PRINT_INT r14d
    PRINT_NL

    MAP_SHOW k_apple
    MAP_SHOW k_banana
    MAP_SHOW k_cherry
    MAP_SHOW k_durian               ; never inserted

    xor  eax, eax
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    pop  rbp
    ret

GNU_STACK_NOTE
