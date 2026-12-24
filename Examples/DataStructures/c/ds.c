/* ds.c: implementation of ds.h. Plain C99, no platform-specific code. */
#include "ds.h"
#include <stdlib.h>
#include <string.h>

/* ================= List: a growable array ================= */
struct List {
    int64_t *items;
    size_t   len, cap;
};

List *list_new(void) {
    return calloc(1, sizeof(List));
}

void list_free(List *l) {
    if (l) { free(l->items); free(l); }
}

int list_push(List *l, int64_t value) {
    if (l->len == l->cap) {                       /* full: double the capacity */
        size_t ncap = l->cap ? l->cap * 2 : 8;
        int64_t *p = realloc(l->items, ncap * sizeof *p);
        if (!p) return 0;
        l->items = p;
        l->cap = ncap;
    }
    l->items[l->len++] = value;
    return 1;
}

int list_get(const List *l, size_t index, int64_t *out) {
    if (index >= l->len) return 0;
    *out = l->items[index];
    return 1;
}

int list_set(List *l, size_t index, int64_t value) {
    if (index >= l->len) return 0;
    l->items[index] = value;
    return 1;
}

int list_pop(List *l, int64_t *out) {
    if (l->len == 0) return 0;
    *out = l->items[--l->len];
    return 1;
}

size_t list_len(const List *l) {
    return l->len;
}

/* ================= Map: separate chaining ================= */
typedef struct Entry {
    struct Entry *next;
    char         *key;
    int64_t       value;
} Entry;

struct Map {
    Entry **buckets;
    size_t  nbuckets;    /* always a power of two */
    size_t  count;
};

/* FNV-1a, 64 bit: xor in each byte, then multiply by the FNV prime. */
static uint64_t hash_str(const char *s) {
    uint64_t h = 0xcbf29ce484222325ULL;
    for (; *s; s++) {
        h ^= (unsigned char)*s;
        h *= 0x100000001b3ULL;
    }
    return h;
}

Map *map_new(void) {
    Map *m = calloc(1, sizeof(Map));
    if (!m) return NULL;
    m->nbuckets = 16;
    m->buckets = calloc(m->nbuckets, sizeof(Entry *));
    if (!m->buckets) { free(m); return NULL; }
    return m;
}

void map_free(Map *m) {
    if (!m) return;
    for (size_t i = 0; i < m->nbuckets; i++) {
        Entry *e = m->buckets[i];
        while (e) {
            Entry *next = e->next;
            free(e->key);
            free(e);
            e = next;
        }
    }
    free(m->buckets);
    free(m);
}

static Entry *find(const Map *m, const char *key) {
    for (Entry *e = m->buckets[hash_str(key) & (m->nbuckets - 1)]; e; e = e->next)
        if (strcmp(e->key, key) == 0) return e;
    return NULL;
}

/* Double the number of buckets and move every entry to its new bucket. */
static int grow(Map *m) {
    size_t n = m->nbuckets * 2;
    Entry **nb = calloc(n, sizeof(Entry *));
    if (!nb) return 0;
    for (size_t i = 0; i < m->nbuckets; i++) {
        Entry *e = m->buckets[i];
        while (e) {
            Entry *next = e->next;
            size_t b = hash_str(e->key) & (n - 1);
            e->next = nb[b];
            nb[b] = e;
            e = next;
        }
    }
    free(m->buckets);
    m->buckets = nb;
    m->nbuckets = n;
    return 1;
}

int map_put(Map *m, const char *key, int64_t value) {
    Entry *e = find(m, key);
    if (e) { e->value = value; return 1; }
    if (m->count * 4 >= m->nbuckets * 3 && !grow(m)) return 0;   /* keep load factor under 0.75 */
    e = malloc(sizeof *e);
    if (!e) return 0;
    size_t len = strlen(key) + 1;
    e->key = malloc(len);
    if (!e->key) { free(e); return 0; }
    memcpy(e->key, key, len);
    e->value = value;
    size_t b = hash_str(key) & (m->nbuckets - 1);
    e->next = m->buckets[b];
    m->buckets[b] = e;
    m->count++;
    return 1;
}

int map_get(const Map *m, const char *key, int64_t *out) {
    Entry *e = find(m, key);
    if (!e) return 0;
    *out = e->value;
    return 1;
}

int map_has(const Map *m, const char *key) {
    return find(m, key) != NULL;
}

int map_remove(Map *m, const char *key) {
    Entry **link = &m->buckets[hash_str(key) & (m->nbuckets - 1)];
    for (Entry *e = *link; e; link = &e->next, e = *link) {
        if (strcmp(e->key, key) == 0) {
            *link = e->next;
            free(e->key);
            free(e);
            m->count--;
            return 1;
        }
    }
    return 0;
}

size_t map_len(const Map *m) {
    return m->count;
}

/* The cursor counts the entries already returned, so each call walks the table again to find
 * the next one: simple, and fine for small maps. */
int map_next(const Map *m, size_t *cursor, const char **key, int64_t *value) {
    size_t skip = *cursor;
    for (size_t i = 0; i < m->nbuckets; i++) {
        for (Entry *e = m->buckets[i]; e; e = e->next) {
            if (skip == 0) {
                *key = e->key;
                *value = e->value;
                (*cursor)++;
                return 1;
            }
            skip--;
        }
    }
    return 0;
}
