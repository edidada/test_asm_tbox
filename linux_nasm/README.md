# linux_nasm

Linux x64 + NASM（System V AMD64 ABI）。

## 构建

需要 `nasm`、`gcc` 和 `make`（Ubuntu / WSL）。

```bash
make test
```

等价于：

1. `nasm -f elf64 -o build/tbox.o src/tbox.asm`；
2. `gcc -O2 -Wall -Wextra -no-pie -I include -o build/test tests/test.c build/tbox.o`；
3. 运行 `./build/test`。

## 文件

- `src/tbox.asm`：五个容器的 NASM 实现，System V AMD64 调用约定，`elf64` 目标格式。
- `include/tbox.h`：C API。
- `tests/test.c`：统一测试程序。
- `Makefile`：构建与测试。

## ABI 要点

- 参数寄存器：`rdi, rsi, rdx, rcx, r8, r9`；返回值：`rax`。
- 函数入口 `rsp % 16 == 8`，每次 `call` 前调整为 16 字节对齐。
- 没有影子空间（shadow space）。
- 被调用者保存：`rbx, rbp, r12-r15`；`rdi/rsi` 由调用者保存。
- 外部函数通过 `call malloc wrt ..plt` 等方式调用，PIE / 非 PIE 均可链接；本工程用 `-no-pie`。
- 文件末尾声明 `.note.GNU-stack`，避免可执行栈警告。
