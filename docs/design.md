# 实现设计

所有结构都只保存 `void *` 元素，内存由 `malloc/free/realloc` 管理，键字符串由哈希表自己复制和释放。

## 内存布局

### vector

```text
+0  data   void **
+8  size   size_t
+16 cap    size_t
```

### list

```text
list:                       node:
+0  head  node *            +0  next  node *
+8  tail  node *            +8  prev  node *
+16 size  size_t            +16 data  void *
```

### hashmap

```text
hashmap:                    node:
+0  buckets  node **        +0  next   node *
+8  cap      size_t         +8  hash   uint64
+16 size     size_t         +16 key    char *
                            +24 value  void *
```

### stack

```text
+0  data  void **
+8  size  size_t
+16 cap   size_t
```

### queue

```text
+0  data  void **
+8  head  size_t
+16 tail  size_t
+24 size  size_t
+32 cap   size_t
```

## 关键算法

- **vector 扩容**：`realloc`，容量从 8 开始翻倍。
- **list**：维护 head/tail 与 size，插入和两端删除都是 O(1)。
- **hashmap**：
  - FNV-1a 64 位哈希。
  - 桶索引 `hash & (cap - 1)`。
  - 链地址法解决冲突，新节点头插。
  - 负载因子 `size >= cap - cap/4` 时扩容。
  - 扩容时遍历旧桶，把节点重新挂到新桶；节点保存的 hash 避免重复计算。
  - 键使用 `strlen + 1` 字节的 `malloc` 复制。
- **queue**：`head/tail` 环形推进，扩容时按逻辑顺序复制到新缓冲区并重置 `head = 0`、`tail = size`。

## 失败处理

- 分配失败：`init` 返回 `NULL`，`append/push/set` 返回 `-1`。
- 空容器弹出：返回 `NULL`。
- 越界访问：`get` 返回 `NULL`，`set` 返回 `-1`。
