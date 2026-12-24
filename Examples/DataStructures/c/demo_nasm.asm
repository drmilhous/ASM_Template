; demo_nasm.asm: use the C list and hash map (ds.c) from x86-64 assembly.
; An ASM_Template program: asm_main + the template's io.asm library + driver.c, plus ds.c.
; Build: make demo_nasm   (Linux/macOS)   or   .\quickBuild.ps1   (Windows)
;
; The only platform differences are how arguments reach a C function and the name of the symbol:
;   Linux / macOS (System V):  A1 = rdi  A2 = rsi  A3 = rdx
;   Windows x64:               A1 = rcx  A2 = rdx  A3 = r8,  and the caller reserves 32 bytes of shadow space
; The macros below hide that, so the code reads the same everywhere.

%include "platform.inc"
default rel
global ASM_MAIN

%ifidn __OUTPUT_FORMAT__, macho64
  %define CNAME(x) _ %+ x
%else
  %define CNAME(x) x
%endif
%ifidn __OUTPUT_FORMAT__, win64
  %define A1 rcx
  %define A2 rdx
  %define A3 r8
%else
  %define A1 rdi
  %define A2 rsi
  %define A3 rdx
%endif

extern CNAME(list_new)
extern CNAME(list_push)
extern CNAME(list_get)
extern CNAME(list_len)
extern CNAME(list_free)
extern CNAME(map_new)
extern CNAME(map_put)
extern CNAME(map_get)
extern CNAME(map_len)
extern CNAME(map_free)

; LIST_PUSH value : list_push(list, value)
%macro LIST_PUSH 1
    mov  A1, rbx
    mov  A2, %1
    call CNAME(list_push)
%endmacro

; MAP_PUT key_label, value : map_put(map, key, value)
%macro MAP_PUT 2
    mov  A1, r12
    lea  A2, [%1]
    mov  A3, %2
    call CNAME(map_put)
%endmacro

; MAP_SHOW key_label : print "key = value", or "key = (missing)"
%macro MAP_SHOW 1
    PRINT_STR %1
    PRINT_STR s_eq
    mov  A1, r12
    lea  A2, [%1]
    lea  A3, [rsp + 32]             ; out parameter: where map_get writes the value
    call CNAME(map_get)             ; eax = 1 found, 0 missing
    test eax, eax
    jz   %%missing
    mov  r14, [rsp + 32]
    PRINT_INT r14d
    jmp  %%done
%%missing:
    PRINT_STR s_missing
%%done:
    PRINT_NL
%endmacro

section .data
    s_list    db "--- list (C dynamic array) ---", 0
    s_map     db "--- hash map (C chaining table) ---", 0
    s_len     db "length = ", 0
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
    sub  rsp, 48                    ; [rsp+32] = out parameter, rest is Windows shadow space; keeps 16-byte alignment

    ; ---- list ----
    PRINT_STR s_list
    PRINT_NL
    call CNAME(list_new)
    mov  rbx, rax
    LIST_PUSH 10
    LIST_PUSH 20
    LIST_PUSH 30
    LIST_PUSH 40

    PRINT_STR s_len
    mov  A1, rbx
    call CNAME(list_len)
    mov  r14d, eax
    PRINT_INT r14d
    PRINT_NL

    xor  r13d, r13d
.list_loop:
    mov  A1, rbx
    mov  A2, r13
    lea  A3, [rsp + 32]
    call CNAME(list_get)
    test eax, eax                   ; 0 = index past the end
    jz   .list_done
    mov  r14, [rsp + 32]
    PRINT_STR s_open
    PRINT_INT r13d
    PRINT_STR s_close
    PRINT_INT r14d
    PRINT_NL
    inc  r13
    jmp  .list_loop
.list_done:
    mov  A1, rbx
    call CNAME(list_free)

    ; ---- hash map ----
    PRINT_STR s_map
    PRINT_NL
    call CNAME(map_new)
    mov  r12, rax
    MAP_PUT k_apple, 3
    MAP_PUT k_banana, 5
    MAP_PUT k_cherry, 7
    MAP_PUT k_apple, 4              ; same key again: replaces the value

    PRINT_STR s_len
    mov  A1, r12
    call CNAME(map_len)
    mov  r14d, eax
    PRINT_INT r14d
    PRINT_NL

    MAP_SHOW k_apple
    MAP_SHOW k_banana
    MAP_SHOW k_cherry
    MAP_SHOW k_durian               ; never inserted
    mov  A1, r12
    call CNAME(map_free)

    xor  eax, eax
    add  rsp, 48
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    pop  rbp
    ret

GNU_STACK_NOTE
