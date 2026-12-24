/* test_ds.c: checks ds.c from plain C. Runs on every platform: make test */
#include "ds.h"
#include <stdio.h>
#include <string.h>

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FAIL line %d: %s\n", __LINE__, #c); failures++; } } while (0)

int main(void) {
    int64_t v;
    List *l = list_new();
    CHECK(l && list_len(l) == 0);
    CHECK(!list_get(l, 0, &v) && !list_pop(l, &v));
    for (int i = 0; i < 1000; i++) CHECK(list_push(l, i * 3));
    CHECK(list_len(l) == 1000);
    CHECK(list_get(l, 999, &v) && v == 2997);
    CHECK(!list_get(l, 1000, &v));
    CHECK(list_set(l, 5, -1) && list_get(l, 5, &v) && v == -1);
    CHECK(list_pop(l, &v) && v == 2997 && list_len(l) == 999);
    list_free(l);

    Map *m = map_new();
    char key[32];
    CHECK(m && map_len(m) == 0 && !map_has(m, "x"));
    for (int i = 0; i < 500; i++) { snprintf(key, sizeof key, "key%d", i); CHECK(map_put(m, key, i * i)); }
    CHECK(map_len(m) == 500);
    for (int i = 0; i < 500; i++) { snprintf(key, sizeof key, "key%d", i); CHECK(map_get(m, key, &v) && v == i * i); }
    CHECK(map_put(m, "key7", 12345) && map_get(m, "key7", &v) && v == 12345 && map_len(m) == 500);
    CHECK(map_remove(m, "key7") && !map_has(m, "key7") && !map_remove(m, "key7") && map_len(m) == 499);
    size_t cur = 0, seen = 0; const char *k;
    while (map_next(m, &cur, &k, &v)) seen++;
    CHECK(seen == 499);
    map_free(m);

    if (failures) { printf("%d check(s) failed\n", failures); return 1; }
    printf("ds.c: all checks passed\n");
    return 0;
}
