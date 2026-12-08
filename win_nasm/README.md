# win_nasm

Windows x64 + NASM（Microsoft x64 ABI）。

## 构建

需要 `nasm` 和 MinGW `gcc` 在 `PATH` 中。

```powershell
./build.ps1
./build/test.exe
```

脚本会：

1. `nasm -f win64` 汇编 `src/tbox.asm`；
2. `gcc` 编译 `tests/test.c` 并链接；
3. 运行测试。

## 文件

- `src/tbox.asm`：五个容器的 NASM 实现，Microsoft x64 调用约定。
- `include/tbox.h`：C API。
- `tests/test.c`：统一测试程序。
