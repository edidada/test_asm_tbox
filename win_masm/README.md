# win_masm

用 **MASM (`ml64.exe`)** 实现的 tbox 风格容器，平台为 Windows x64，遵循
**Microsoft x64 ABI**。

包含五种容器：

| 结构 | 说明 |
| --- | --- |
| `tbox_vector` | 动态数组，2 倍扩容 |
| `tbox_list` | 双向链表，O(1) 头尾插入/删除 |
| `tbox_hashmap` | 字符串键哈希表，FNV-1a + 链地址法 |
| `tbox_stack` | 动态数组栈 |
| `tbox_queue` | 环形队列，2 倍扩容 |

## 目录结构

```text
win_masm/
├── README.md
├── build.ps1
├── include/
│   └── tbox.h
├── src/
│   └── tbox.asm
└── tests/
    └── test.c
```

## 构建

需要 VS 2022 的 `ml64.exe`（x64 Native Tools 环境或已在 `PATH` 中）以及
MinGW `gcc`：

```powershell
cd win_masm
./build.ps1
```

脚本依次执行：

```powershell
ml64 /c /Fo build\tbox.obj src\tbox.asm
gcc -O2 -Wall -Wextra -I include -o build\test.exe tests\test.c build\tbox.obj
build\test.exe
```

成功时输出：

```text
ALL TESTS PASSED
```

也可以打开 "x64 Native Tools Command Prompt for VS 2022" 后手动执行上面的命令。

## 与 NASM 版本的差异

算法、内存布局、导出的 C 符号与 `win_nasm` 分支完全一致，只有汇编语法不同：

- `option casemap:none`，符号大小写敏感；
- 外部函数用 `EXTERN malloc:PROC`，导出符号用 `PUBLIC`；
- 函数用 `PROC` / `ENDP` 定义，文件以 `END` 结束；
- 内存操作数需要显式尺寸时写 `qword ptr` / `byte ptr`；
- 64 位立即数写成 MASM 形式，例如 `0cbf29ce484222325h`；
- 所有跳转标签使用函数级唯一前缀，避免 MASM 标签重名；
- 不使用 `FRAME` / 自动展开信息，手写 prologue。

## 内存布局

```text
vector : +0 data, +8 size, +16 cap
list   : +0 head, +8 tail, +16 size
node   : +0 next, +8 prev, +16 data
hashmap: +0 buckets, +8 cap, +16 size
node   : +0 next, +8 hash, +16 key, +24 value
stack  : +0 data, +8 size, +16 cap
queue  : +0 data, +8 head, +16 tail, +24 size, +32 cap
```

## ABI 约定

- 前四个整数/指针参数放在 `rcx`, `rdx`, `r8`, `r9`；
- 指针与 `size_t` 通过 `rax` 返回，`int` 通过 `eax` 返回；
- 每次 `call` 前保留 32 字节影子空间（shadow space）；
- 调用点保持 `rsp` 16 字节对齐；
- 被调用函数保存 `rbx`, `rbp`, `rdi`, `rsi`, `r12`-`r15`。

容器只保存 `void *`，不管理元素生命周期；哈希表会复制并释放自己的字符串键。
