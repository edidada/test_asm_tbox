#ifndef TEST_ASM_TBOX_H
#define TEST_ASM_TBOX_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ---------------------------------------------------------------- vector */
typedef struct tbox_vector tbox_vector;

tbox_vector *tbox_vector_init(size_t initial_cap);
void         tbox_vector_exit(tbox_vector *v);
int          tbox_vector_append(tbox_vector *v, void *item);
void        *tbox_vector_get(const tbox_vector *v, size_t index);
int          tbox_vector_set(tbox_vector *v, size_t index, void *item);
void        *tbox_vector_pop(tbox_vector *v);
size_t       tbox_vector_size(const tbox_vector *v);
size_t       tbox_vector_capacity(const tbox_vector *v);

/* ------------------------------------------------------------------ list */
typedef struct tbox_list tbox_list;

tbox_list *tbox_list_init(void);
void       tbox_list_exit(tbox_list *l);
int        tbox_list_append(tbox_list *l, void *item);
int        tbox_list_prepend(tbox_list *l, void *item);
void      *tbox_list_pop_front(tbox_list *l);
void      *tbox_list_pop_back(tbox_list *l);
size_t     tbox_list_size(const tbox_list *l);

/* --------------------------------------------------------------- hashmap */
typedef struct tbox_hashmap tbox_hashmap;

tbox_hashmap *tbox_hashmap_init(size_t initial_cap);
void          tbox_hashmap_exit(tbox_hashmap *m);
int           tbox_hashmap_set(tbox_hashmap *m, const char *key, void *value);
void         *tbox_hashmap_get(const tbox_hashmap *m, const char *key);
int           tbox_hashmap_del(tbox_hashmap *m, const char *key);
size_t        tbox_hashmap_size(const tbox_hashmap *m);

/* ----------------------------------------------------------------- stack */
typedef struct tbox_stack tbox_stack;

tbox_stack *tbox_stack_init(size_t initial_cap);
void        tbox_stack_exit(tbox_stack *s);
int         tbox_stack_push(tbox_stack *s, void *item);
void       *tbox_stack_pop(tbox_stack *s);
void       *tbox_stack_top(const tbox_stack *s);
size_t      tbox_stack_size(const tbox_stack *s);

/* ----------------------------------------------------------------- queue */
typedef struct tbox_queue tbox_queue;

tbox_queue *tbox_queue_init(size_t initial_cap);
void        tbox_queue_exit(tbox_queue *q);
int         tbox_queue_push(tbox_queue *q, void *item);
void       *tbox_queue_pop(tbox_queue *q);
void       *tbox_queue_front(const tbox_queue *q);
size_t      tbox_queue_size(const tbox_queue *q);

#ifdef __cplusplus
}
#endif

#endif /* TEST_ASM_TBOX_H */
