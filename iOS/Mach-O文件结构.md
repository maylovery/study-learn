# Mach-O 文件及结构

Mach-O 全称是 **Mach Object**，是 Apple 系统使用的二进制文件格式。

可以把 `.app` 理解成一个文件夹，里面装着图片、配置文件、Framework 等内容；其中真正存放机器指令、能被系统加载执行的那个主程序，就是 Mach-O 文件。动态库、Framework 里的二进制以及编译产生的 `.o` 文件，也可以采用 Mach-O 格式。

Mach-O 整体可以理解为：

```text
Mach-O
├── Header
├── Load Commands
└── Data
    ├── __TEXT Segment
    │   ├── __text Section
    │   ├── __cstring Section
    │   ├── __const Section
    │   └── Swift、OC 元数据
    ├── __DATA_CONST Segment
    ├── __DATA Segment
    └── __LINKEDIT Segment
```

## 1. Header：文件的基本信息

Header 就像 Mach-O 的身份证，放在文件最前面，主要记录：

```text
这是一个什么类型的文件
适用于什么 CPU 架构
有多少条 Load Command
Load Command 总共有多大
文件包含哪些特性
```

例如：

```text
magic       Mach-O 格式标识
cputype     arm64、x86_64 等架构
filetype    可执行文件、动态库、目标文件等
ncmds       Load Command 数量
sizeofcmds  Load Command 总大小
flags       文件特性
```

系统先读取 Header，才能知道接下来应该怎么解析这个文件。

## 2. Load Commands：加载说明书

Load Commands 可以理解成给系统和 `dyld` 的加载说明书。它本身通常不存放业务代码，而是说明其他内容在哪里、应该怎么加载。

它会描述：

- 有哪些 Segment，需要映射到内存的什么位置；
- 程序依赖哪些动态库；
- 程序入口在哪里；
- UUID 是什么；
- 符号表、动态链接信息和代码签名在哪里。

常见命令包括：

```text
LC_SEGMENT_64        描述一个 Segment
LC_LOAD_DYLIB        需要加载哪个动态库
LC_MAIN              程序入口
LC_UUID              当前二进制的 UUID
LC_CODE_SIGNATURE    代码签名的位置
LC_FUNCTION_STARTS   函数起始地址信息
```

## 3. Segment：按内存权限划分的大区域

Segment 是 Mach-O 中比较大的区域。程序运行时，系统会按照 Load Commands 的描述，把这些区域映射到进程的虚拟内存。

### `__TEXT`

主要保存只读内容和可执行代码，通常是“可读、可执行、不可写”。

其中常见的 Section 有：

```text
__TEXT,__text       编译后的机器指令
__TEXT,__cstring    C 字符串
__TEXT,__const      只读常量
__TEXT,__swift5_*   Swift 类型、协议、字段和反射信息
```

例如：

```text
__swift5_types
__swift5_proto
__swift5_fieldmd
__swift5_reflstr
```

这些都是 `__TEXT` Segment 里的不同 Section。

### `__DATA`、`__DATA_CONST`

主要存放全局变量、静态变量、指针和其他运行时需要的数据。

大致可以理解为：

```text
__DATA_CONST    加载和修正后通常保持只读的数据
__DATA          运行期间可能被修改的数据
```

### `__LINKEDIT`

保存链接器和动态加载器需要的信息，例如：

```text
符号表
字符串表
导出符号信息
重定位和动态绑定信息
代码签名
```

这些内容主要供链接器、`dyld`、崩溃符号化工具等使用，一般不属于业务代码。

## 4. Segment 和 Section 的区别

可以把它们理解成“大仓库”和“仓库里的货架”：“大仓库”负责内存映射和访问权限，“货架”负责对具体数据进行分类。

```text
__TEXT                  Segment
├── __text              机器指令
├── __cstring           字符串
├── __const             常量
└── __swift5_types      Swift 类型描述信息
```

完整名称通常写成：

```text
__TEXT,__text
__TEXT,__cstring
__TEXT,__swift5_types
```

## 5. Mach-O 是怎样运行起来的

系统启动 App 时，大致会经历：

```text
读取 Mach-O Header
→ 解析 Load Commands
→ 把各个 Segment 映射进虚拟内存
→ dyld 加载依赖的动态库
→ 完成符号绑定和地址修正
→ 跳到程序入口开始执行
```

可以这样口语化概括：

> Mach-O 是 Apple 平台的可执行二进制格式。它前面有 Header，用来说明文件类型和架构；接着是 Load Commands，告诉系统怎么加载；后面是实际数据，按照 Segment 和 Section 分类存放。`__TEXT` 主要放机器指令和只读数据，`__DATA` 放运行时可能修改的数据，`__LINKEDIT` 放符号和动态链接信息。系统和 dyld 读取这些结构，把程序映射到内存，然后开始执行。

## 6. 常用查看命令

```bash
# 判断文件类型和架构
file 可执行文件

# 查看 Header
otool -hv 可执行文件

# 查看 Load Commands、Segments 和 Sections
otool -l 可执行文件

# 查看符号
nm 可执行文件

# 查看各 Segment 和 Section 的体积
size -m 可执行文件
```

## 参考资料

- [Apple XNU：mach-o/loader.h](https://github.com/apple-oss-distributions/xnu/blob/main/EXTERNAL_HEADERS/mach-o/loader.h)
- [Apple：Overview of the Mach-O Executable Format](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/CodeFootprint/Articles/MachOOverview.html)
