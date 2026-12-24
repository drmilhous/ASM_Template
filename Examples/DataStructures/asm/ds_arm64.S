// ds_arm64.S: a linked list and a hash map written entirely in ARM64 assembly (GNU as syntax).
// No C, no malloc, no libc: memory comes from a bump allocator over a static 1 MB array.
// The same data structures as ds_x64.asm, instruction for instruction where the CPUs allow it.
//
// OUR OWN CALLING CONVENTION (the functions only call each other, never C):
//     arguments  x0, x1, x2        results  x0 (value), x1 (1 = found / ok, 0 = not found)
// Every function may change x0-x5 and x9-x12 (the map functions keep their working values in
// x9-x12), and non-leaf functions save x29/x30 on the stack. Nothing else is touched, so the
// registers x19-x28 that a caller keeps its data in survive every call.
// (x16-x18 are never used: x18 is reserved on macOS and Windows.)
//
// DATA LAYOUT (every field is 8 bytes)
//   List header   [0] head node   [8] tail node   [16] length
//   List node     [0] next node   [8] value
//   Map header    [0] entry count [8 + 8*i] bucket i = first entry of a chain, 64 buckets
//   Map entry     [0] next entry  [8] key (pointer to a zero-terminated string)  [16] value
// A pointer of 0 means "none". The map stores the key POINTER, not a copy, so the key string
// must stay alive and unchanged as long as the map is used.
// Nothing is ever freed: the bump allocator only moves forward.

#include "platform.h"

    .set ARENA_SIZE, 1048576
    .set NBUCKETS, 64               // a power of two: we mask with NBUCKETS - 1

    .globl arena_alloc, hash_str, str_eq
    .globl list_new, list_push, list_push_front, list_get, list_pop_front, list_len
    .globl map_new, map_put, map_get, map_len

    .bss
    .balign 16
arena:      .space ARENA_SIZE
arena_used: .space 8

    .text
    .balign 4

// arena_alloc: x0 = bytes  ->  x0 = pointer to that many zeroed bytes, or 0 if the arena is full
arena_alloc:
    add  x0, x0, #7
    and  x0, x0, #-8                // round up to a multiple of 8
    ADDR x5, arena_used
    ldr  x1, [x5]                   // offset of the first free byte
    add  x2, x1, x0                 // new end
    mov  x3, #ARENA_SIZE
    cmp  x2, x3
    b.hi 1f
    str  x2, [x5]
    ADDR x4, arena
    add  x0, x4, x1                 // arena start + old offset
    ret
1:  mov  x0, #0
    ret

// ---------------------------------------------------------------- linked list

// list_new: -> x0 = new empty list (0 if out of memory)
list_new:
    mov  x0, #24
    b    arena_alloc                // tail call: arena_alloc returns to our caller

// list_push: x0 = list, x1 = value. Appends at the end in O(1) using the tail pointer.
//   -> x0 = new node (0 if out of memory)
list_push:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    stp  x0, x1, [sp, #16]          // keep list and value across the call
    mov  x0, #16
    bl   arena_alloc
    ldp  x2, x3, [sp, #16]          // x2 = list, x3 = value
    cbz  x0, 9f
    str  x3, [x0, #8]               // node.value (node.next is already 0)
    ldr  x4, [x2, #8]               // old tail
    cbz  x4, 1f
    str  x0, [x4]                   // old tail.next = node
    b    2f
1:  str  x0, [x2]                   // list was empty: head = node
2:  str  x0, [x2, #8]               // tail = node
    ldr  x5, [x2, #16]
    add  x5, x5, #1
    str  x5, [x2, #16]
9:  ldp  x29, x30, [sp], #32
    ret

// list_push_front: x0 = list, x1 = value. Inserts at the start in O(1).
//   -> x0 = new node (0 if out of memory)
list_push_front:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    stp  x0, x1, [sp, #16]
    mov  x0, #16
    bl   arena_alloc
    ldp  x2, x3, [sp, #16]          // x2 = list, x3 = value
    cbz  x0, 9f
    str  x3, [x0, #8]               // node.value
    ldr  x4, [x2]
    str  x4, [x0]                   // node.next = old head
    str  x0, [x2]                   // head = node
    ldr  x4, [x2, #8]
    cbnz x4, 1f
    str  x0, [x2, #8]               // the list was empty: node is also the tail
1:  ldr  x5, [x2, #16]
    add  x5, x5, #1
    str  x5, [x2, #16]
9:  ldp  x29, x30, [sp], #32
    ret

// list_get: x0 = list, x1 = index  ->  x0 = value, x1 = 1 ok / 0 index out of range
// This walks the chain node by node: O(index). That cost is the price of a linked list.
list_get:
    ldr  x2, [x0, #16]
    cmp  x1, x2                     // unsigned compare, so a negative index is out of range too
    b.hs 3f
    ldr  x0, [x0]                   // head
1:  cbz  x1, 2f
    ldr  x0, [x0]                   // node = node.next
    sub  x1, x1, #1
    b    1b
2:  ldr  x0, [x0, #8]
    mov  x1, #1
    ret
3:  mov  x0, #0
    mov  x1, #0
    ret

// list_pop_front: x0 = list  ->  x0 = removed value, x1 = 1 ok / 0 list was empty
list_pop_front:
    ldr  x1, [x0]                   // head node
    cbz  x1, 2f
    ldr  x2, [x1]                   // next node
    str  x2, [x0]                   // head = next
    cbnz x2, 1f
    str  xzr, [x0, #8]              // removed the last node: the tail is empty too
1:  ldr  x3, [x0, #16]
    sub  x3, x3, #1
    str  x3, [x0, #16]
    ldr  x0, [x1, #8]
    mov  x1, #1
    ret
2:  mov  x0, #0
    mov  x1, #0
    ret

// list_len: x0 = list  ->  x0 = number of nodes
list_len:
    ldr  x0, [x0, #16]
    ret

// ---------------------------------------------------------------- hash map

// hash_str: x0 = zero-terminated string  ->  x0 = 64-bit FNV-1a hash
//   hash = 0xcbf29ce484222325; for each byte: hash = (hash xor byte) * 0x100000001b3
hash_str:
    movz x1, #0x2325
    movk x1, #0x8422, lsl #16
    movk x1, #0x9ce4, lsl #32
    movk x1, #0xcbf2, lsl #48       // x1 = 0xcbf29ce484222325
    movz x2, #0x01b3
    movk x2, #0x0100, lsl #32       // x2 = 0x100000001b3
1:  ldrb w3, [x0], #1               // next byte, advance
    cbz  w3, 2f
    eor  x1, x1, x3
    mul  x1, x1, x2
    b    1b
2:  mov  x0, x1
    ret

// str_eq: x0 = string a, x1 = string b  ->  x0 = 1 if equal, 0 if different
str_eq:
1:  ldrb w2, [x0], #1
    ldrb w3, [x1], #1
    cmp  w2, w3
    b.ne 2f
    cbnz w2, 1b                     // equal and not the terminator: keep going
    mov  x0, #1                     // both strings ended together
    ret
2:  mov  x0, #0
    ret

// map_new: -> x0 = new empty map (0 if out of memory)
map_new:
    mov  x0, #(8 + 8 * NBUCKETS)
    b    arena_alloc

// map_find (internal): x0 = map, x1 = key
//   -> x0 = entry for the key, or 0
//      x9 = map, x10 = key, x11 = address of the bucket's head pointer (map_put needs these)
map_find:
    stp  x29, x30, [sp, #-16]!
    mov  x29, sp
    mov  x9, x0
    mov  x10, x1
    mov  x0, x1
    bl   hash_str                   // clobbers x0-x3 only
    and  x0, x0, #(NBUCKETS - 1)    // hash mod 64
    add  x11, x9, #8
    add  x11, x11, x0, lsl #3       // &bucket[i]
    ldr  x12, [x11]                 // first entry of the chain
1:  cbz  x12, 3f                    // end of chain: not found
    ldr  x0, [x12, #8]              // entry.key
    mov  x1, x10
    bl   str_eq
    cbnz x0, 2f
    ldr  x12, [x12]                 // entry = entry.next
    b    1b
2:  mov  x0, x12
    b    4f
3:  mov  x0, #0
4:  ldp  x29, x30, [sp], #16
    ret

// map_put: x0 = map, x1 = key string, x2 = value. Inserts, or replaces the value of an existing key.
//   -> x0 = 1 ok, 0 out of memory
map_put:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    str  x2, [sp, #16]
    bl   map_find
    ldr  x2, [sp, #16]
    cbz  x0, 1f
    str  x2, [x0, #16]              // key exists: replace the value
    mov  x0, #1
    b    9f
1:  mov  x0, #24
    bl   arena_alloc                // leaves x9-x12 from map_find alone
    ldr  x2, [sp, #16]
    cbz  x0, 9f                     // out of memory: x0 = 0
    str  x10, [x0, #8]              // entry.key
    str  x2, [x0, #16]              // entry.value
    ldr  x3, [x11]
    str  x3, [x0]                   // entry.next = old head of the chain
    str  x0, [x11]                  // the chain now starts with the new entry
    ldr  x3, [x9]
    add  x3, x3, #1
    str  x3, [x9]                   // count++
    mov  x0, #1
9:  ldp  x29, x30, [sp], #32
    ret

// map_get: x0 = map, x1 = key string  ->  x0 = value, x1 = 1 found / 0 missing
map_get:
    stp  x29, x30, [sp, #-16]!
    mov  x29, sp
    bl   map_find
    cbz  x0, 1f
    ldr  x0, [x0, #16]
    mov  x1, #1
    b    2f
1:  mov  x0, #0
    mov  x1, #0
2:  ldp  x29, x30, [sp], #16
    ret

// map_len: x0 = map  ->  x0 = number of keys
map_len:
    ldr  x0, [x0]
    ret

    GNU_STACK_NOTE
