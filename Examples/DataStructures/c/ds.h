/* ds.h: a growable list of 64-bit integers and a string -> 64-bit integer hash map, in plain C.
 *
 * Written so that assembly can call it: every function takes only pointers and integers, and
 * "found / not found" is the return value while the result goes through an out pointer. There is
 * no struct passed by value and no variadic function.
 *
 * Calling convention (the C compiler and your assembly must agree):
 *   x86-64 Linux, macOS      args in rdi, rsi, rdx, rcx   result in rax
 *   x86-64 Windows           args in rcx, rdx, r8, r9     result in rax   (+32 bytes of shadow space)
 *   ARM64 (all systems)      args in x0, x1, x2, x3       result in x0
 * On macOS every C name gets a leading underscore (_list_new).
 */
#ifndef DS_H
#define DS_H
#include <stddef.h>
#include <stdint.h>

typedef struct List List;   /* opaque: dynamic array */
typedef struct Map  Map;    /* opaque: hash table with chaining */

/* ---- List ---- */
List  *list_new(void);                                  /* NULL if out of memory */
void   list_free(List *l);
int    list_push(List *l, int64_t value);               /* append; 1 = ok, 0 = out of memory */
int    list_get(const List *l, size_t index, int64_t *out);   /* 1 = ok, 0 = index out of range */
int    list_set(List *l, size_t index, int64_t value);  /* 1 = ok, 0 = index out of range */
int    list_pop(List *l, int64_t *out);                 /* remove the last item; 0 = list was empty */
size_t list_len(const List *l);

/* ---- Map (keys are C strings; the map keeps its own copy of each key) ---- */
Map   *map_new(void);                                   /* NULL if out of memory */
void   map_free(Map *m);
int    map_put(Map *m, const char *key, int64_t value); /* insert or replace; 1 = ok, 0 = out of memory */
int    map_get(const Map *m, const char *key, int64_t *out);  /* 1 = found, 0 = missing */
int    map_has(const Map *m, const char *key);
int    map_remove(Map *m, const char *key);             /* 1 = removed, 0 = was missing */
size_t map_len(const Map *m);
/* Walk every entry: start with *cursor = 0, call until it returns 0. Order is unspecified.
 * Do not put or remove entries while walking. */
int    map_next(const Map *m, size_t *cursor, const char **key, int64_t *value);

#endif
