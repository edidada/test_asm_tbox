# linux_gas

Linux x86-64 + GNU as (GAS)，**AT&T 语法**（非 `.intel_syntax`），System V AMD64 ABI。

## 构建

在 WSL / Linux 中：

```bash
cd linux_gas
make test
```

输出：

```
ALL TESTS PASSED
```

`make` 会：

1. `gcc -c src/tbox.S` 汇编 `src/tbox.S`（GAS AT&T 语法）；
2. `gcc -O2 -Wall -Wextra -no-pie` 编译并链接 `tests/test.c`；
3. 运行 `build/test`。

## 文件

- `src/tbox.S`：五个容器的 GAS AT&T 实现，System V 调用约定。
- `include/tbox.h`：C API。
- `tests/test.c`：统一测试程序（与 `win_nasm` 参考实现相同）。
- `Makefile`：构建与测试。

## 容器与内部布局

| 容器 | 布局（字节） |
| --- | --- |
| vector | `+0 data, +8 size, +16 cap` |
| list | `+0 head, +8 tail, +16 size`；节点 `+0 next, +8 prev, +16 data` |
| hashmap | `+0 buckets, +8 cap, +16 size`；节点 `+0 next, +8 hash, +16 key, +24 value`（32 字节） |
| stack | `+0 data, +8 size, +16 cap` |
| queue | `+0 data, +8 head, +16 tail, +24 size, +32 cap` |

所有元素均为 `void *`，容器不负责释放其指向的对象。

## ABI 约定

- 整型/指针参数：`%rdi, %rsi, %rdx, %rcx, %r8, %r9`；
- 返回值：`%rax`；
- 调用前 `%rsp` 16 字节对齐（函数入口 `%rsp % 16 == 8`）；
- 保留 `%rbx, %rbp, %r12-%r15`；
- 外部函数通过 `@PLT` 调用，链接时使用 `-no-pie`。
