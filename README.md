# test_asm_tbox

用纯汇编实现一套 [tbox](https://github.com/tboox/tbox) 风格的 C 数据结构，用来对比 **Windows / Linux** 两种 x64 ABI，以及 **NASM / MASM / GAS** 三种汇编器。

`main` 分支只保留文档；每个实现分支在自己同名子目录里放汇编源码、头文件、测试和构建脚本。

## 分支

| 分支 | 平台 / ABI | 汇编器 | 语法 | 实现目录 |
| --- | --- | --- | --- | --- |
| `win_nasm` | Windows x64 / Microsoft x64 | NASM | Intel | `win_nasm/` |
| `win_masm` | Windows x64 / Microsoft x64 | MASM (`ml64`) | Intel (MASM) | `win_masm/` |
| `linux_nasm` | Linux x64 / System V AMD64 | NASM | Intel | `linux_nasm/` |
| `linux_gas` | Linux x64 / System V AMD64 | GAS (`as`) | AT&T | `linux_gas/` |

四个分支实现同一套 API，可以用同一份 C 测试程序验证。

## 数据结构

| 结构 | 对应 tbox | 说明 |
| --- | --- | --- |
| `tbox_vector` | `tb_vector` | 动态数组，2 倍扩容 |
| `tbox_list` | `tb_list` | 双向链表，O(1) 头尾插入/删除 |
| `tbox_hashmap` | `tb_hash_map` | 字符串键哈希表，FNV-1a + 链地址法 |
| `tbox_stack` | `tb_stack` | 动态数组栈 |
| `tbox_queue` | `tb_queue` | 环形队列 |

详细 API 见 [docs/api.md](docs/api.md)，内存布局和算法见 [docs/design.md](docs/design.md)，ABI/汇编器差异见 [docs/abi.md](docs/abi.md)。

## 快速开始

先切换到对应分支，再进入目录构建。

### Windows + NASM

```powershell
gh repo clone edidada/test_asm_tbox
cd test_asm_tbox
git switch win_nasm
cd win_nasm
./build.ps1
./build/test.exe
```

### Windows + MASM

```powershell
git switch win_masm
cd win_masm
./build.ps1
./build/test.exe
```

需要 VS 2022 的 `ml64.exe` 和 MinGW `gcc`（或自行改成 MSVC 链接）。

### Linux + NASM

```bash
git switch linux_nasm
cd linux_nasm
make test
```

### Linux + GAS

```bash
git switch linux_gas
cd linux_gas
make test
```

Linux 分支可以直接在 WSL 里构建。

## 目录结构（以 `win_nasm` 为例）

```text
win_nasm/
├── README.md
├── build.ps1
├── include/
│   └── tbox.h
├── src/
│   └── tbox.asm
└── tests/
    └── test.c
```

## 备注

- 容器只保存 `void *`，不管理元素生命周期；哈希表会复制并释放自己的字符串键。
- 代码以教学/对比为目的，重点展示 ABI、栈对齐、影子空间和汇编语法差异。
- 测试覆盖插入、删除、扩容、覆盖、越界、空容器等边界情况。

## License

MIT
