# doc
汇编（以 x86-64 / NASM/GAS 最常用）要记的四块：

### 1. 寄存器（最重要，优先记）
x86-64 通用寄存器：`rax rbx rcx rdx rsi rdi rbp rsp r8~r15`
还要记住：

- 用途：`rsp`栈顶、`rbp`栈基、`rdi/rsi/rdx`传参（System V AMD64 ABI）、`rax`存返回值
- 子寄存器：`eax ax al`，修改低 32 位会自动清零高 32 位这个坑非常关键
- 段寄存器：`cs ds ss fs gs`（fs 在 Linux 用于 TLS）

### 2. 高频指令（不用全背手册几百条）
必背基础：
`mov, add, sub, mul, div, inc, dec, and, or, xor, not, cmp, test`
跳转：`jmp, je/jz, jne/jnz, jl, jg`
栈：`push, pop`
函数：`call, ret`
循环：`loop`（现在很少用，了解即可）
其他常用：`lea`（重点！不是加载内存，是算地址）

> 冷门指令（SIMD、特权指令、串指令 rep 系列）用到再查，不用死记。

### 3. 调用约定 ABI（汇编最容易翻车的地方，比指令还重要）
也就是函数怎么传参、谁保存寄存器、栈怎么对齐、返回值放哪。

- Linux：System V AMD64 ABI（rdi,rsi,rdx,rcx,r8,r9 前 6 参数，剩下栈上；call 之后 rsp 要 16 字节对齐；caller-saved /callee-saved 寄存器划分）
- Windows：Microsoft x64 ABI（不一样！rcx,rdx,r8,r9，还有影子空间 shadow space）
这是跨 C 和汇编互调的核心，Java 没有这个概念。

### 4. 内存、寻址模式、伪指令、程序结构
- 寻址：`[rax]`、`[rax+rbx*8+offset]` 缩放寻址格式
- 伪指令（不是 CPU 指令，汇编器识别）：`db dw dd dq` 定义字节 / 字，`section .text/.data/.bss`，`global _start`，`extern`
- 栈模型：栈向下增长，push 会减 rsp
- 标志寄存器 flags：ZF 零标志、SF 符号、CF 进位、OF 溢出，cmp/test 就是改 flags 给跳转用