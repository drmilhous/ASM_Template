; ds_x64.asm: a linked list and a hash map written entirely in x86-64 assembly (NASM).
; No C, no malloc, no libc: memory comes from a bump allocator over a static 1 MB array.
; Assemble with: nasm -f elf64 | macho64 | win64   (see Makefile)
;
; OUR OWN CALLING CONVENTION (the functions only call each other, never C):
;     arguments  rcx, rdx, r8        results  rax (value), rdx (1 = found / ok, 0 = not found)
; rcx, rdx, r8, r9, r10, r11 and rax are free to change in every function; no other register is
; touched, so callers do not need to save anything except what they keep in those seven.
; Those registers are caller-saved in System V *and* in Windows x64, so this file is the same on
; Linux, macOS and Windows.
;
; DATA LAYOUT (every field is 8 bytes)
;   List header   [0] head node   [8] tail node   [16] length
;   List node     [0] next node   [8] value
;   Map header    [0] entry count [8 + 8*i] bucket i = first entry of a chain, 64 buckets
;   Map entry     [0] next entry  [8] key (pointer to a zero-terminated string)  [16] value
; A pointer of 0 means "none". The map stores the key POINTER, not a copy, so the key string
; must stay alive and unchanged as long as the map is used.
; Nothing is ever freed: the bump allocator only moves forward.

default rel

ARENA_SIZE  equ 1048576
NBUCKETS    equ 64                  ; must be a power of two (we mask with NBUCKETS - 1)

global arena_alloc, hash_str, str_eq
global list_new, list_push, list_push_front, list_get, list_pop_front, list_len
global map_new, map_put, map_get, map_len

section .bss align=16
arena:      resb ARENA_SIZE
arena_used: resq 1

section .text

; arena_alloc: rcx = bytes  ->  rax = pointer to that many zeroed bytes, or 0 if the arena is full
arena_alloc:
    add  rcx, 7
    and  rcx, -8                    ; round up to a multiple of 8
    mov  rax, [arena_used]
    lea  rdx, [rax + rcx]           ; new end
    cmp  rdx, ARENA_SIZE
    ja   .full
    mov  [arena_used], rdx
    lea  rdx, [arena]
    add  rax, rdx                   ; arena start + old offset
    ret
.full:
    xor  eax, eax
    ret

; ---------------------------------------------------------------- linked list

; list_new: -> rax = new empty list (0 if out of memory)
list_new:
    mov  ecx, 24
    jmp  arena_alloc                ; tail call: arena_alloc returns to our caller

; list_push: rcx = list, rdx = value. Appends at the end in O(1) using the tail pointer.
;   -> rax = new node (0 if out of memory)
list_push:
    mov  r8, rcx
    mov  r9, rdx
    mov  ecx, 16
    call arena_alloc
    test rax, rax
    jz   .done
    mov  [rax + 8], r9              ; node.value (node.next is already 0)
    mov  rdx, [r8 + 8]              ; old tail
    test rdx, rdx
    jz   .was_empty
    mov  [rdx], rax                 ; old tail.next = node
    jmp  .link_tail
.was_empty:
    mov  [r8], rax                  ; head = node
.link_tail:
    mov  [r8 + 8], rax              ; tail = node
    inc  qword [r8 + 16]
.done:
    ret

; list_push_front: rcx = list, rdx = value. Inserts at the start in O(1).
;   -> rax = new node (0 if out of memory)
list_push_front:
    mov  r8, rcx
    mov  r9, rdx
    mov  ecx, 16
    call arena_alloc
    test rax, rax
    jz   .done
    mov  [rax + 8], r9              ; node.value
    mov  rdx, [r8]
    mov  [rax], rdx                 ; node.next = old head
    mov  [r8], rax                  ; head = node
    cmp  qword [r8 + 8], 0
    jne  .not_empty
    mov  [r8 + 8], rax              ; the list was empty: node is also the tail
.not_empty:
    inc  qword [r8 + 16]
.done:
    ret

; list_get: rcx = list, rdx = index  ->  rax = value, rdx = 1 ok / 0 index out of range
; This walks the chain node by node: O(index). That cost is the price of a linked list.
list_get:
    cmp  rdx, [rcx + 16]            ; unsigned compare, so a negative index is out of range too
    jae  .bad
    mov  rax, [rcx]                 ; head
.walk:
    test rdx, rdx
    jz   .found
    mov  rax, [rax]                 ; node = node.next
    dec  rdx
    jmp  .walk
.found:
    mov  rax, [rax + 8]
    mov  edx, 1
    ret
.bad:
    xor  eax, eax
    xor  edx, edx
    ret

; list_pop_front: rcx = list  ->  rax = removed value, rdx = 1 ok / 0 list was empty
list_pop_front:
    mov  rax, [rcx]
    test rax, rax
    jz   .empty
    mov  rdx, [rax]                 ; next node
    mov  [rcx], rdx                 ; head = next
    test rdx, rdx
    jnz  .still_has_nodes
    mov  qword [rcx + 8], 0         ; removed the last node: the tail is empty too
.still_has_nodes:
    dec  qword [rcx + 16]
    mov  rax, [rax + 8]
    mov  edx, 1
    ret
.empty:
    xor  eax, eax
    xor  edx, edx
    ret

; list_len: rcx = list  ->  rax = number of nodes
list_len:
    mov  rax, [rcx + 16]
    ret

; ---------------------------------------------------------------- hash map

; hash_str: rcx = zero-terminated string  ->  rax = 64-bit FNV-1a hash
;   hash = 0xcbf29ce484222325; for each byte: hash = (hash xor byte) * 0x100000001b3
hash_str:
    mov  rax, 0xcbf29ce484222325
    mov  rdx, 0x100000001b3
.next_byte:
    movzx r8d, byte [rcx]
    test r8d, r8d
    jz   .done
    xor  rax, r8
    imul rax, rdx
    inc  rcx
    jmp  .next_byte
.done:
    ret

; str_eq: rcx = string a, rdx = string b  ->  eax = 1 if equal, 0 if different
str_eq:
.next_byte:
    mov  al, [rcx]
    cmp  al, [rdx]
    jne  .different
    test al, al                     ; both strings ended together
    jz   .same
    inc  rcx
    inc  rdx
    jmp  .next_byte
.same:
    mov  eax, 1
    ret
.different:
    xor  eax, eax
    ret

; map_new: -> rax = new empty map (0 if out of memory)
map_new:
    mov  ecx, 8 + 8 * NBUCKETS
    jmp  arena_alloc

; map_find (internal): rcx = map, rdx = key
;   -> rax = entry for the key, or 0
;      r9 = map, r10 = key, r11 = address of the bucket's head pointer (map_put needs these)
map_find:
    mov  r9, rcx
    mov  r10, rdx
    mov  rcx, rdx
    call hash_str                   ; clobbers rax, rcx, rdx, r8 only
    and  eax, NBUCKETS - 1          ; hash mod 64
    lea  r11, [r9 + 8 + rax * 8]
    mov  rax, [r11]                 ; first entry of the chain
.next_entry:
    test rax, rax
    jz   .done                      ; end of chain: rax = 0
    mov  r8, rax
    mov  rcx, [r8 + 8]              ; entry.key
    mov  rdx, r10
    call str_eq
    test eax, eax
    jnz  .hit
    mov  rax, [r8]                  ; entry = entry.next
    jmp  .next_entry
.hit:
    mov  rax, r8
.done:
    ret

; map_put: rcx = map, rdx = key string, r8 = value. Inserts, or replaces the value of an existing key.
;   -> rax = 1 ok, 0 out of memory
map_put:
    push r8
    call map_find
    pop  r8
    test rax, rax
    jz   .insert
    mov  [rax + 16], r8             ; key exists: replace the value
    mov  eax, 1
    ret
.insert:
    push r8
    mov  ecx, 24
    call arena_alloc                ; keeps r9, r10, r11 from map_find
    pop  r8
    test rax, rax
    jz   .done
    mov  [rax + 8], r10             ; entry.key
    mov  [rax + 16], r8             ; entry.value
    mov  rdx, [r11]
    mov  [rax], rdx                 ; entry.next = old head of the chain
    mov  [r11], rax                 ; the chain now starts with the new entry
    inc  qword [r9]                 ; count
    mov  eax, 1
.done:
    ret

; map_get: rcx = map, rdx = key string  ->  rax = value, rdx = 1 found / 0 missing
map_get:
    call map_find
    test rax, rax
    jz   .missing
    mov  rax, [rax + 16]
    mov  edx, 1
    ret
.missing:
    xor  eax, eax
    xor  edx, edx
    ret

; map_len: rcx = map  ->  rax = number of keys
map_len:
    mov  rax, [rcx]
    ret

%ifidn __OUTPUT_FORMAT__, elf64
section .note.GNU-stack noalloc noexec nowrite progbits
%endif
