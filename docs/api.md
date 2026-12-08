# API 设计

四个实现分支暴露完全相同的 C API，容器元素统一为 `void *`，不负责元素生命周期（与 tbox 默认的 item 语义相比做了简化）。

头文件：各分支目录下的 `include/tbox.h`。

## vector（动态数组，类似 `tb_vector`）

```c
tbox_vector *tbox_vector_init(size_t initial_cap);
void         tbox_vector_exit(tbox_vector *v);
int          tbox_vector_append(tbox_vector *v, void *item); /* 0 成功，-1 失败 */
void        *tbox_vector_get(const tbox_vector *v, size_t index);
int          tbox_vector_set(tbox_vector *v, size_t index, void *item);
void        *tbox_vector_pop(tbox_vector *v);
size_t       tbox_vector_size(const tbox_vector *v);
size_t       tbox_vector_capacity(const tbox_vector *v);
```

- 连续内存，容量不足时按 2 倍扩容。
- `initial_cap == 0` 时使用默认容量 8。
- 越界 `get` 返回 `NULL`，越界 `set` 返回 `-1`。

## list（双向链表，类似 `tb_list`）

```c
tbox_list *tbox_list_init(void);
void       tbox_list_exit(tbox_list *l);
int        tbox_list_append(tbox_list *l, void *item);
int        tbox_list_prepend(tbox_list *l, void *item);
void      *tbox_list_pop_front(tbox_list *l);
void      *tbox_list_pop_back(tbox_list *l);
size_t     tbox_list_size(const tbox_list *l);
```

- 头插/尾插 O(1)，两端弹出 O(1)。
- 空链表弹出返回 `NULL`。

## hashmap（字符串键哈希表，类似 `tb_hash_map`）

```c
tbox_hashmap *tbox_hashmap_init(size_t initial_cap);
void          tbox_hashmap_exit(tbox_hashmap *m);
int           tbox_hashmap_set(tbox_hashmap *m, const char *key, void *value);
void         *tbox_hashmap_get(const tbox_hashmap *m, const char *key);
int           tbox_hashmap_del(tbox_hashmap *m, const char *key);
size_t        tbox_hashmap_size(const tbox_hashmap *m);
```

- 键为以 `\0` 结尾的字符串，内部会复制一份键。
- 哈希函数 FNV-1a 64 位，桶数组大小为 2 的幂，使用链地址法。
- 负载因子超过 3/4 时自动扩容（2 倍）并 rehash。
- `get` 未命中返回 `NULL`，`del` 未命中返回 `-1`。

## stack（栈，类似 `tb_stack`）

```c
tbox_stack *tbox_stack_init(size_t initial_cap);
void        tbox_stack_exit(tbox_stack *s);
int         tbox_stack_push(tbox_stack *s, void *item);
void       *tbox_stack_pop(tbox_stack *s);
void       *tbox_stack_top(const tbox_stack *s);
size_t      tbox_stack_size(const tbox_stack *s);
```

## queue（循环队列，类似 `tb_queue`）

```c
tbox_queue *tbox_queue_init(size_t initial_cap);
void        tbox_queue_exit(tbox_queue *q);
int         tbox_queue_push(tbox_queue *q, void *item);
void       *tbox_queue_pop(tbox_queue *q);
void       *tbox_queue_front(const tbox_queue *q);
size_t      tbox_queue_size(const tbox_queue *q);
```

- 环形缓冲区，容量为 2 的幂，用位与代替取模。
- 满时 2 倍扩容，并把环形数据整理为线性顺序。
