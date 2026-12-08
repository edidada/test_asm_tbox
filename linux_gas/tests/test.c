#include <stdio.h>
#include <stdint.h>
#include <string.h>

#include "tbox.h"

static int failures = 0;

#define CHECK(cond)                                                      \
    do {                                                                 \
        if (!(cond)) {                                                   \
            printf("FAIL %s:%d: %s\n", __FILE__, __LINE__, #cond);       \
            failures++;                                                  \
        }                                                                \
    } while (0)

static void test_vector(void)
{
    tbox_vector *v = tbox_vector_init(2);
    CHECK(v != NULL);
    CHECK(tbox_vector_size(v) == 0);

    for (int i = 0; i < 1000; i++)
        CHECK(tbox_vector_append(v, (void *)(uintptr_t)(i + 1)) == 0);

    CHECK(tbox_vector_size(v) == 1000);
    CHECK(tbox_vector_capacity(v) >= 1000);

    for (int i = 0; i < 1000; i++)
        CHECK(tbox_vector_get(v, (size_t)i) == (void *)(uintptr_t)(i + 1));

    CHECK(tbox_vector_get(v, 1000) == NULL);
    CHECK(tbox_vector_set(v, 10, (void *)0xdeadbeef) == 0);
    CHECK(tbox_vector_get(v, 10) == (void *)0xdeadbeef);
    CHECK(tbox_vector_set(v, 1000, (void *)1) == -1);

    for (int i = 999; i >= 0; i--) {
        void *p = tbox_vector_pop(v);
        if (i == 10)
            CHECK(p == (void *)0xdeadbeef);
        else
            CHECK(p == (void *)(uintptr_t)(i + 1));
    }
    CHECK(tbox_vector_pop(v) == NULL);
    CHECK(tbox_vector_size(v) == 0);

    tbox_vector_exit(v);
}

static void test_list(void)
{
    tbox_list *l = tbox_list_init();
    CHECK(l != NULL);
    CHECK(tbox_list_size(l) == 0);

    for (int i = 1; i <= 50; i++)
        CHECK(tbox_list_append(l, (void *)(uintptr_t)i) == 0);
    CHECK(tbox_list_size(l) == 50);

    CHECK(tbox_list_prepend(l, (void *)0) == 0);
    CHECK(tbox_list_size(l) == 51);

    CHECK(tbox_list_pop_front(l) == NULL);
    CHECK(tbox_list_pop_back(l) == (void *)50);
    CHECK(tbox_list_size(l) == 49);

    CHECK(tbox_list_pop_front(l) == (void *)1);

    while (tbox_list_size(l) != 0)
        CHECK(tbox_list_pop_front(l) != NULL);
    CHECK(tbox_list_pop_front(l) == NULL);
    CHECK(tbox_list_pop_back(l) == NULL);

    tbox_list_exit(l);
}

static void test_hashmap(void)
{
    enum { N = 2000 };
    char key[32];
    tbox_hashmap *m = tbox_hashmap_init(8);
    CHECK(m != NULL);

    for (int i = 0; i < N; i++) {
        snprintf(key, sizeof key, "key-%d", i);
        CHECK(tbox_hashmap_set(m, key, (void *)(uintptr_t)(i + 1)) == 0);
    }
    CHECK(tbox_hashmap_size(m) == N);

    for (int i = 0; i < N; i++) {
        snprintf(key, sizeof key, "key-%d", i);
        CHECK(tbox_hashmap_get(m, key) == (void *)(uintptr_t)(i + 1));
    }

    CHECK(tbox_hashmap_get(m, "missing") == NULL);
    CHECK(tbox_hashmap_set(m, "key-0", (void *)0x1234) == 0);
    CHECK(tbox_hashmap_get(m, "key-0") == (void *)0x1234);
    CHECK(tbox_hashmap_size(m) == N);

    for (int i = 0; i < N; i += 2) {
        snprintf(key, sizeof key, "key-%d", i);
        CHECK(tbox_hashmap_del(m, key) == 0);
        CHECK(tbox_hashmap_del(m, key) == -1);
    }
    CHECK(tbox_hashmap_size(m) == N / 2);

    for (int i = 0; i < N; i++) {
        snprintf(key, sizeof key, "key-%d", i);
        if (i % 2 == 0)
            CHECK(tbox_hashmap_get(m, key) == NULL);
        else
            CHECK(tbox_hashmap_get(m, key) == (void *)(uintptr_t)(i + 1));
    }

    tbox_hashmap_exit(m);
}

static void test_stack(void)
{
    enum { N = 500 };
    tbox_stack *s = tbox_stack_init(0);
    CHECK(s != NULL);
    CHECK(tbox_stack_size(s) == 0);
    CHECK(tbox_stack_pop(s) == NULL);
    CHECK(tbox_stack_top(s) == NULL);

    for (int i = 1; i <= N; i++)
        CHECK(tbox_stack_push(s, (void *)(uintptr_t)i) == 0);
    CHECK(tbox_stack_size(s) == N);
    CHECK(tbox_stack_top(s) == (void *)N);

    for (int i = N; i >= 1; i--)
        CHECK(tbox_stack_pop(s) == (void *)(uintptr_t)i);
    CHECK(tbox_stack_pop(s) == NULL);
    CHECK(tbox_stack_size(s) == 0);

    tbox_stack_exit(s);
}

static void test_queue(void)
{
    enum { N = 500 };
    tbox_queue *q = tbox_queue_init(0);
    CHECK(q != NULL);
    CHECK(tbox_queue_size(q) == 0);
    CHECK(tbox_queue_pop(q) == NULL);
    CHECK(tbox_queue_front(q) == NULL);

    for (int i = 1; i <= N; i++)
        CHECK(tbox_queue_push(q, (void *)(uintptr_t)i) == 0);
    CHECK(tbox_queue_size(q) == N);
    CHECK(tbox_queue_front(q) == (void *)1);

    for (int i = 1; i <= N; i++)
        CHECK(tbox_queue_pop(q) == (void *)(uintptr_t)i);
    CHECK(tbox_queue_pop(q) == NULL);
    CHECK(tbox_queue_size(q) == 0);

    /* wrap-around after grow */
    for (int round = 0; round < 4; round++) {
        for (int i = 1; i <= 300; i++)
            CHECK(tbox_queue_push(q, (void *)(uintptr_t)(round * 1000 + i)) == 0);
        for (int i = 1; i <= 300; i++)
            CHECK(tbox_queue_pop(q) == (void *)(uintptr_t)(round * 1000 + i));
    }

    tbox_queue_exit(q);
}

int main(void)
{
    test_vector();
    test_list();
    test_hashmap();
    test_stack();
    test_queue();

    if (failures) {
        printf("%d CHECK(s) FAILED\n", failures);
        return 1;
    }
    printf("ALL TESTS PASSED\n");
    return 0;
}
