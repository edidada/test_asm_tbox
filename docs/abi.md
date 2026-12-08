# 调用约定与汇编器差异

本机是 Windows 11 + WSL（Ubuntu 24.04），CPU 相同，但两边的 **ABI** 和常用汇编器不同。

## 1. 调用约定（ABI）不一样

即使寄存器名字一样，函数传参位置、栈纪律也不同，汇编代码不能直接互相调用 C 函数。

### System V AMD64 ABI（Linux / WSL）

- 整数/指针参数依次放在 `rdi, rsi, rdx, rcx, r8, r9`。
- 返回值在 `rax`（第二返回值在 `rdx`）。
- `rsp` 在函数入口时是 `16n + 8`，调用前必须调整为 16 字节对齐。
- 有 128 字节红区（red zone），叶子函数可以直接使用 `rsp` 以下的空间。
- 调用者保存：`rax, rcx, rdx, rsi, rdi, r8-r11`；被调用者保存：`rbx, rbp, r12-r15`。

### Microsoft x64 ABI（Windows 原生）

- 前 4 个整数/指针参数放在 `rcx, rdx, r8, r9`，更多参数走栈。
- 返回值在 `rax`。
- 调用者必须预留 32 字节影子空间（shadow space）。
- 没有 System V 的红区。
- 调用者保存：`rax, rcx, rdx, r8-r11`；被调用者保存：`rbx, rbp, rdi, rsi, r12-r15`。

> 本仓库四个分支分别覆盖这两种 ABI。

## 2. 汇编器语法不同

| 汇编器 | 平台 | 语法 | 本仓库分支 |
| --- | --- | --- | --- |
| NASM | Windows / Linux | Intel | `win_nasm`、`linux_nasm` |
| MASM | Windows | Intel（MASM 方言） | `win_masm` |
| GAS | Linux | AT&T（也支持 `.intel_syntax`） | `linux_gas` |

- **NASM**：Windows、WSL 都能安装，两个平台语法一致，主要差异在输出格式（`win64` / `elf64`）和 ABI。
- **GAS**：GNU 汇编器，AT&T 语法，操作数顺序与 Intel 相反，寄存器带 `%`，立即数带 `$`。
- **MASM**：Windows 专属，`ml64` 汇编，语法和 NASM 有细节差异（`PROC`、`ENDP`、`OPTION CASEMAP:NONE` 等）。

## 3. 为什么不能直接复用

同一份汇编源码如果直接换平台，至少需要处理：

1. 参数寄存器不同（`rcx/rdx/r8/r9` vs `rdi/rsi/rdx/rcx/r8/r9`）。
2. 栈对齐和影子空间规则不同。
3. 符号修饰、外部符号调用方式不同。
4. 目标文件格式不同（COFF vs ELF）。

所以本仓库按“平台 + 汇编器”拆成四个分支，每个分支实现同一套 C API。
