# FreeBSD 15.1 构建与运行记录

- 日期：2026-12-10
- 测试机：FreeBSD 15.1-RELEASE amd64（VM111，4 vCPU / 8 GiB）
- 工具链：nasm 2.16.03、clang 19.1.7、gcc 14.2.0、gmake 4.4.1
- 分支：`freebsd`（基于 `main`）

## 结论

两个 Linux 实现都构建成功并通过全部测试。

## 记录

### linux_nasm（System V AMD64 + NASM）

```text
nasm -f elf64 -o build/tbox.o src/tbox.asm
cc -O2 -Wall -Wextra -no-pie -I include -o build/test tests/test.c build/tbox.o
ALL TESTS PASSED
```

### linux_gas（System V AMD64 + GAS）

```text
gcc -c -o build/tbox.o src/tbox.S
cc -O2 -Wall -Wextra -no-pie -I include -o build/test tests/test.c build/tbox.o
ALL TESTS PASSED
```

## 说明

- 覆盖 vector、list、hashmap、stack、queue 等数据结构。
- Windows MASM/NASM 目录未在 FreeBSD 构建。
- `-no-pie` 在 clang 下有无害警告，测试仍通过。