> 基础

#### 1.Swift成为了一门静态语言？ 从那些地方体现静态？

- 是一门静态语言 变量类型必须先声明； 强类型语言 int/float/string 不可以隐式转换
- 编译器必须获得所有类和函数信息

- 编译期: Let类型修饰的变量无法再被修改，结构体编译时 内存大小就已经被固定

#### 2.为什么Swift编译很慢？

- 因为Swift在编译的时候做了很多事情，所以消耗时间比较多是正常的。如对类型的分析等。

#### 3.为什么Swift相比较OC会更快？

- 编译器 Whole Module Optimizations 机制的全局优化、更多的栈内存分配、更少的引用计数、更多的静态、协议类型的使用等都是Swift比OC更快的原因。

#### 4.Swift 编译流程 Clang LLVM 

- （code->AST语法数->SIL->SIL->IR LLVM代码 ->Assembly汇编->Executable二进制可执行）
- =>类型检查 词法分析 转为抽象语法书 AST
- =>担保优化 语法诊断 转为SIL Swift中间语言
- =>继续进行ARC 范型 析构 正式的SIL
- => 生成IR代码 如果设置了bitcode 生成 .bc文件
- => 后端编译 汇编文件 =>  fat 二进制 mach-o文件  => 链接 => thin 二进制架构

#### 5.生成语法书命令

- 生成语法树: swiftc -dump-ast main.swift
- 生成SIL: swiftc -emit-sil main.swift
- 生成LLVM IR代码: swiftc -emit-ir main.swift -o main.ll
- 生成汇编代码: swiftc -emit-assembly main.swift -o main.s

```
-dump-ast              解析和类型检查源文件 & 转换成 AST
-dump-parse            解析源文件 & 转换成 AST  
-emit-assembly         生成汇编文件
-emit-bc               生成 LLVM Bitcode 文件
-emit-executable       生成已链接的可执行文件
-emit-imported-modules 生成已导入的库
-emit-ir               生成 LLVM IR 文件
-emit-library          生成已连接的库
-emit-object           生成目标文件
-emit-silgen           生成 raw SIL 文件（第一个阶段）
-emit-sil              生成 canonical SIL 文件（第2个阶段）
-index-file            为源文件生成索引数据
-print-ast             解析和类型检查源文件 & 转换成更简约的格式更好的 AST
-typecheck             解析和类型检查源文件
```



#### 6.汇编语言 内存赋值/取内存地址/jmp指令/常用的寄存器及用途 rax rip rbp

- 读寄存器 register read/x
- 写寄存器 register write rax 0
- 取内存地址  x/3xw 0x000010
- 写内存值 memory write 0x000010 10

- 跳转函数地址 jump  0x000010

- rax 存储 函数的返回值

  rai rsi  存储 函数地址

- rip 存储 一直指下一个汇编指令地址 
- rbp rsp  存储 函数参数 入栈 出栈

#### 7.LLDB的常用指令

- 执行表达式 expression self?.cblStatus = .closed
- 跳过一行 thread jump --by 1

- 跳过跳进函数  thread step-in、step、s

#### 8.一个函数最多多少个可变参数？ 为什么？最多又支持多少个参数？

- （_ numbers:Int...） 只能有一个可变参数
- 参数的最多个数 取决于 寄存器的个数 ？ 

#### 9.可选项的本质？自动闭包--空合并运算符

- 枚举 wrap some
- 自动闭包--空合并运算符 ``??``

```swift
public enum Optional<Wrapped> : ExpressibleByNilLiteral { 
    case none
    case some(Wrapped)
    public init(_ some: Wrapped) 
}
```

#### 10.闭包是什么？

- 一个函数及其捕获的变量/常量 组成的上下文 叫做闭包
- 闭包捕获值？ 捕获什么值？（全局变量/全局常量/  局部常量 /局部值类型变量 / 局部引用类型变量）
- weak/strong/__block / 循环引用/ 相互循环引用/大环循环引用/ `__block` 引起的循环引用

#### 11.尾随闭包？ 逃逸闭包？ 自动闭包？ 

- 尾随闭包，闭包作为作为最后一个参数
- @escaping

- @autoclosure

#### 12.空合并运算符 如果前面的条件是ture 会调用??之后的函数吗？ 为什么？

- 不会调用 自动闭包 延迟调用

#### 13.用过自定义下标？在那些场合？

- Extension Array 判断某个items类型下的数据越界提前判定处理
- Report类 有数组变量，支持下标支持获取内部数组变量的值

#### 14.struct enum 支持继承吗？ 为什么？

- 不支持 因为是值类型 内存空间固定 没有特殊的指针或存储空间 用来指向父类数据 

#### 15.struct enum 支持extension吗？

- 可以 支持添加方法 和计算属性存储在方法列表内，存储的是虚函数表地址，extension 的方法加入到内 不改变原内存结构

#### 16.Any AnyObject的区别？

- Any 任何类型 任意类型：枚举 结构体 类  函数
- AnyObject 可以代表任意“类”类型 Class

#### 17.AnyClass self, Self, x.self, x.Type 的区别？ 使用场景？

- AnyClass AnyObject的类型，是AnyClass
- self 当前实例

- Self 当前类型 返回值
- X.self是一个元类型(metadata)的指针，metadata存放着类型相关信息; 属于X.Type类型

- x.Type

```swift

class Person {}
class Student : Person {}
var perType: Person.Type = Person.self 
var stuType: Student.Type = Student.self 
perType = Student.self

var anyType: AnyObject.Type = Person.self 
anyType = Student.self

public typealias AnyClass = AnyObject.Type 
var anyType2: AnyClass = Person.self 
anyType2 = Student.self

var per = Person()
var perType = type(of: per) // Person.self 
print(Person.self == type(of: per)) // true
```

#### 18.如何实现 可选协议方法

- extension协议 实现协议默认方法
- @objc optional

#### 19.不透明类型与协议类型作为返回值的区别？

- 不透明类型只能返回一种类型
- 协议类型可以返回遵守协议的不同类

```swift
// 解决方案1:使用泛型
func get<T : Runnable>(_ type: Int) -> T {
  if type == 0 {
    return Person() as! T
  }
  return Car() as! T
}
var r1: Person = get(0)
var r2: Car = get(1)

// 解决方案2:使用some关键字声明一个不透明类型
func get(_ type: Int) -> some Runnable { Car() }
var r1 = get(0)
var r2 = get(1)
// some限制只能返回一种类型
```

#### 20.简述Swift两段式初始化？ 如何确保内存安全？

- 子类属性初始化之后再调用父类的初始化
- 父类初始话完成之后 才能给父类的属性赋值

- 分配内存空间 存储子类变量，父类的变量
- 1.初始化所有存储属性
  - 外层调用指定\便捷初始化器
  - 分配内存给实例，但未初始化
  - 指定初始化器确保当前类定义的存储属性都初始化
  - 指定初始化器调用父类的初始化器，不断向上调用，形成初始化器链
- 2.设置新的存储属性值
  - 从顶部初始化器往下，链中的每一个指定初始化器都有机会进一步定制实例
  - 初始化器现在能够使用self(访问、修改它的属性，调用它的实例方法等等) 
  - 最终，链中任何便捷初始化器都有机会定制实例以及使用self
- 指定初始化器必须保证在调用父类初始化器之前，其所在类定义的所有存储属性都要初始化完成
- 指定初始化器必须先调用父类初始化器，然后才能为继承的属性设置新值
- 便捷初始化器必须先调用同类中的其它初始化器，然后再为任意属性设置新值
- 初始化器在第1阶段初始化完成之前，不能调用任何实例方法、不能读取任何实例属性的值，也不能引用self 
  -  直到第1阶段结束，实例才算完全合法

#### 21.访问级别？open/public区别，private/file private区别？

- open 访问frame work   可以被模块外的重写继承
- public  访问frame work 不可以被模块外重写集成

- internal 不访问frame work 默认的访问级别
- filePrivate 在同文件内访问

- private 只能在定义作用域内 同类extension中

#### 22.程序内存分区地址讲解简单画一下？

低地址---高地址

- 代码段 _text 存储编译的code，函数代码等
  - 编译生成的代码； 代码中用到的字符串符号，符号表等
- 常量区 字符串 常量 const 修饰
  - __TEXT.__const
- 全局区  存储全局的变量 常量等
  - _DATA_data
  - _DATA_common

- 堆区是通过new & malloc分配空间，不连续，类似链表
  - 函数内部 var t = MyClass() 是如何存储的？
    - 存储 t 的地址在栈区，指向的地址 是堆区
- 栈区 局部变量 函数参数，上下文等
  - 栈区存放局部变量和函数运行时的上下文
  - 如果是 let 修饰 如 `let age: Int = 10`  字面量
  - 栈溢出 函数 for 循环过大， 递归

```
#include <stdio.h>

int age; 			// 全局未初始化区 _DATA_common 未初始化的高 
int a = 10; 	// 全局已初始化区 _DATA_data
int main(int argc, const char * argv[]) {
    printf(a);  // 
    return 0;
}

--------高
栈
----
堆
----
全局区 未初始化区 _DATA_common
全局区 已初始化区 _DATA_data
----
常量区  __TEXT.__const
--------低
```



#### 23.继承--子类/父类为何不能定义相同的方法名

- 子类方法列表存储了父类方法地址，如果再定义同名方法，内存空间存储会冲突

#### 24.继承--子类父类的方法调用原理，与OC 的区别

- OC isa 指针 super指针查找
- swift 是在子类内存空间中 存储父类的方法地址

#### 25. 协议作为参数，如何做到实际不同对象调用相同的方法？

- 当对象 遵守了协议后，底层会 自动生成一个协议函数表（**PWT）** 都会调用

#### 26.@objc 关键字的意义？

- `@objc`标记的函数可以暴露给OC使用

#### 27.@dynamic关键字的意义？

- `dynamic`修饰的函数具有动态的特性，可以使用`@_dynamicReplacement(for:)`动态修改方法实现

```swift
class JClass {
    dynamic func a() {print("a")}
}
extension JClass{
    @_dynamicReplacement(for:a)
    func b() {print("b")}
}
var t = JClass()
t.a()
```

- ##### dynamic+@objc+NSObject 转为了objc-msgSend

#### 28.Swift 如何实现 KVC/KVO？

- KVO 属性需要加上 @objc dynamic。 不加会如何
  - 不加@objc 监听到会crash
  - 不加dynamic 不会执行set方法 ，监听不到变化
- KVC  setvalue: forkey:

#### 29.extension中可以添加属性吗？ 存储属性？ 计算属性？

- 可以添加属性，计算属性，存储属性都可以

#### 30.Swift extension 如何 添加存储属性？

- 关联属性

```swift
static var identifier: String = "identifier"
public var identifier: String {
  private struct AssociatedKey {
  }
  get {
      return objc_getAssociatedObject(self, &identifier.identifier) as? String ?? ""
  }
  set {
      objc_setAssociatedObject(self, &identifier,  newValue, .OBJC_ASSOCIATION_COPY_NONATOMIC)
  }
}
```

#### 31.Swift内的指针类型？ 定义指针，通过对象指针访问属性？

- UnsafePointer<Pointee> 类似于 const Pointee * 
- UnsafeMutablePointer<Pointee> 类似于 Pointee *
- UnsafeRawPointer 类似于 const void *
- UnsafeMutableRawPointer 类似于 void *

```swift
var age = 10
func test1(_ ptr: UnsafeMutablePointer<Int>) {
  ptr.pointee += 10
}
func test2(_ ptr: UnsafePointer<Int>) { 
  print(ptr.pointee)
}

test1(&age)
test2(&age) // 20
print(age) // 20

var age = 10
func test3(_ ptr: UnsafeMutableRawPointer) {
    ptr.storeBytes(of: 20, as: Int.self) 
}
func test4(_ ptr: UnsafeRawPointer) { 
    print(ptr.load(as: Int.self))
}
test3(&age)
test4(&age) // 20
print(age) // 20
```

- 拿到对象的指针

```swift
var age = 11
var ptr1 = withUnsafeMutablePointer(to: &age) { $0 }
var ptr2 = withUnsafePointer(to: &age) { $0 }
ptr1.pointee = 22
print(ptr2.pointee) // 22

var ptr3 = withUnsafeMutablePointer(to: &age) { UnsafeMutableRawPointer($0) }
var ptr4 = withUnsafePointer(to: &age) { UnsafeRawPointer($0) }
ptr3.storeBytes(of: 33, as: Int.self)
print(ptr4.load(as: Int.self)) // 33

class Person {}
var person = Person()
var ptr = withUnsafePointer(to: &person) { UnsafeRawPointer($0) }
var heapPtr = UnsafeRawPointer(bitPattern: ptr.load(as: UInt.self))
print(heapPtr!)


```

- 创建对象指针 创建完成之销毁

```swift
class Person {
  var age: Int
  var name: String
  init(age: Int, name: String) {
    self.age = age
    self.name = name
  }
  deinit { print(name, "deinit") } 
}

var ptr = UnsafeMutablePointer<Person>.allocate(capacity: 3) 
ptr.initialize(to: Person(age: 10, name: "Jack"))
(ptr + 1).initialize(to: Person(age: 11, name: "Rose")) 
(ptr + 2).initialize(to: Person(age: 12, name: "Kate"))
// Jack deinit
// Rose deinit
// Kate deinit 
ptr.deinitialize(count: 3) 
ptr.deallocate()
```

- **指针之间的转换** 

```
unsafeBitCast(person, to: UnsafeRawPointer.self) 
```

#### 32.高阶函数？ curry化？

- Filter, Reduce, Map, flatmap, compactMap
- 高阶函数就是把另一个函数或者闭包当做参数并且返回值

#### 33.map flatMap compactMap的区别？

- map 闭包返回值  又包了一层数组
- flatMap  闭包返回一个集合，返回时拿出元素组成数组。降维
- compactMap  在迭代完集合中的每个元素的映射操作后，返回一个非空的数组

```swift
func map<T>(_ transform: (Int) throws -> T) rethrows -> [T]

func flatMap<SegmentOfResult>(_ transform: (Int) throws -> SegmentOfResult) rethrows -> [SegmentOfResult.Element] where SegmentOfResult : Sequence

func compactMap<ElementOfResult>(_ transform: (Int) throws -> ElementOfResult?) rethrows -> [ElementOfResult]
```

#### 34.OOP / POP 优缺点？ 项目中是如何用到的？

- OOP 面向对象
- POP 面向协议 结合Alamofire RxSwift SDWebImage

#### 35.Swift 的Dictionary 是线程安全的吗？ 你是如何做到保证多线程访问不Crash的？

- 不安全，使用线程锁 `.queue.sync(flags: .barrier)`;
- Alamofire  Protected.swift 
  - os_unfair_lock_lock / os_unfair_lock_unlock

#### 36.Swift锁 有哪些？ 谁的性能最高？分别用在什么场合？

```

性能从高到低排序
os_unfair_lock  自旋锁
OSSpinLock 自旋锁 会出现优先级反转
dispatch_semaphore  信号量
pthread_mutex 自旋锁 会处于休眠状态 sdWebimage downloadProgress 的是
dispatch_queue(DISPATCH_QUEUE_SERIAL) 串行队列
NSLock
NSCondition
pthread_mutex(recursive)
NSRecursiveLock
NSConditionLock
@synchronized
atomic

pthread_rwlock：读写锁
dispatch_barrier_async：异步栅栏调用

什么情况使用自旋锁比较划算？
预计线程等待锁的时间很短
加锁的代码（临界区）经常被调用，但竞争情况很少发生
CPU资源不紧张
多核处理器

什么情况使用互斥锁比较划算？
预计线程等待锁的时间较长
单核处理器
临界区有IO操作
临界区代码复杂或者循环量大
临界区竞争非常激烈
```



```
xcrun swift -version
swift -version 
```



> 进阶

#### 枚举-原始值关联值的内存大小 实际用到的大小/ 对齐方式 / 分配的内存大小

- 原始值 无类型 / 有类型 都是1个字节存储，最多可以存储 255 个，
  - 超过时 再创建一个字节  
- 原始值 == 后面的字符串  会从代码段 `__ctring` 中
  -  rawValue 调用函数 拿到 返回
- 关联值  
  - 下面实际每个Case 用到的大小是9个，内存对齐时Double 8个，实际分配是16；

```swift
enum Shape {
    case circle(radious:Double)
    case rectangle(width:Double)
}
print(MemoryLayout<Shape>.stride) //内存对齐到8的整数倍 16
print(MemoryLayout<Shape>.size) //实际大小包括Double类型占用8字节 case占用1字节
```



#### 枚举-关联值原始值的内存结构？关联Class类型/协议/嵌套枚举/都有的情况下？

- 只有关联值的存储结构

- 关联值时Class

- 关联值时协议

- 关联值时它自己 嵌套类型

  ```swift
  /*
  内存对齐8,实际大小8，1个字节 转为地址，指向地址 4个字节 
  - 1metadata 2引用计数 3存储的值 4区分是哪个case
  */ 
  indirect enum List<T> {
      case end
      case node(T,next:List<T>)
  }
  // node2 11, .end
  // node1 10，node2
  var node2 = List<Int>.node(11, next: List<Int>.end)
  var node1 = List<Int>.node(10, next: node2)
  -------------------------------------------
  print(MemoryLayout<List<Int>>.stride)
  print(MemoryLayout<List<Int>>.size)
  
  // po withUnsafePointer(to: &a0, { print( $0) })
  //memory read 0x00007ffeeeccffe8
  ```

- 关联分析

  ```swift
  enum A {
      case a0(a:Int8) （1）
      case a1(a:Int8, b:Int, c:Int16) （1，8， 2）
  }
  print(MemoryLayout<A>.size)          // 18
  print(MemoryLayout<A>.stride)				 // 24
  -------------------------------------------
  enum A {
      case a0(a:Int)  // 8
      case a1(a:Int8,b:Int,c:Int16)  // 1，8，2
  }
  print(MemoryLayout<A>.size)        // 19
  print(MemoryLayout<A>.stride)      // 24
  
  
  enum Test{
       case enum1(t1:Int)
       case enum2(t1:Int8,t2:Int16,t3:Int)
       case enum3(t1:Int8,t2:Int,t3:Int16,t4:Int32)
       case enum4(t1:Int8,t2:Int,t3:Int16,t4:Int,t5:Int8,t6:String)
    /*
    8 => 8
    2 6 8  => 2 + 2 => 2 + 2 + 4 + 8 = 16
    1 8 2 4 => 8,8,2 => 8,8,4,4 = 24
    1 8 2 8 1 16 => 8,8,2 => 8,8,8,8,1 => 8,8,8,8,8,16 => 56
    */
  }
  
  -------------------------------------------
  enum A {
  		//1
      case a0(a:Int8) 
      // 1+1=2
      case a1(a:Int8,b:Int8) 
      //1+2+8 => 2+6+8=16
      case a2(a:Int8,b:Int16,c:Int) 
      // 1+4+8 => 4+4+8=16
      case a3(a:Int8,b:Int32,c:Int) 
  }
  var a0 = A.a0(a: 1) 					 // 第1 位有值 剩下的填充0
  var a1 = A.a1(a: 1, b: 2) 		 // 第1,2位有值，剩下的是0
  var a2 = A.a2(a: 1, b: 2,c: 3) // 第1,3-4,9-16位有值，剩下的是0
  var a3 = A.a3(a: 1, b: 2,c: 3) // 第1，5-8位，9-16有值，剩下的是0
  
  print(MemoryLayout<A>.size)    // 最少需要16 + 1
  print(MemoryLayout<A>.stride)
  
  -------------------------------------------
  enum A {
  	  //1
      case a0(a:Int8) 
      // 1+1=2
      case a1(a:Int8,b:Int8) 
      //1+2+8，=> 2+6+8=16
      case a2(a:Int8,b:Int16,c:Int) 
      //1+2+8 => 2+6+8=16
      case a3(a:Int8,b:Int16,c:Int) 
  }
  
  
  var a0 = A.a0(a: 1)						 // 1
  var a1 = A.a1(a: 1, b: 2)			 // 1,2
  var a2 = A.a2(a: 1, b: 2,c: 3) // 1,3-4, 9-16
  var a3 = A.a3(a: 1, b: 2,c: 4) // 1,3-4, 9-16
  ===> 5-8都用不上 可以用作标记位，16位够用
  /*
  第8位 8个字节 0000 0000
  var a0 = A.a0(a: 1)             // 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
  var a1 = A.a1(a: 1, b: 2)       // 01 02 00 00 00 00 00 40 00 00 00 00 00 00 00 00
  var a2 = A.a2(a: 1, b: 2, c: 3) // 01 00 02 00 00 00 00 80 03 00 00 00 00 00 00 00
  var a3 = A.a3(a: 1, b: 2, c: 4) // 01 00 02 00 00 00 00 c0 04 00 00 00 00 00 00 00
  
  //a0: 00=> 0000 0000
  //a1: 40=> 0100 0000
  //a2: 80=> 1000 0000
  //a3: c0=> 1100 0000
  //a4: 60=> 0110 0000?
  */
  print(MemoryLayout<A>.size)  // 16
  print(MemoryLayout<A>.stride) // 16
  
  > 前面n-1个参数所占字节的和要为第n个参数所占用字节或8字节的最小正整数倍
  > 将所有扩充位取交集为空，那么枚举的case就需要另外开辟一个字节存储，也就需要+1
  ```

- 嵌套枚举

  - 嵌套的枚举无关联类型，并且只有一个参数的时候，内存布局和枚举的个数相关   1个字节位优化
    - 一个字节可以存储256个值，枚举A的3个case占用了2个二进制位，还剩6个二进制位最多可以存储64个值，我们验证一下B中有64个case的情况，这个时候应该还是1字节，不需要+1

  ```swift
  enum A {
    enum B {
      case b1
      case b2
      case b3
    }
    case a1(a:B)
    case a2(a:B)
    case a3(a:B)
  }
  var a = A.a2(a: .b2) // 0x41
  /*
  当B有3个   var a = A.a2(a: .b2)  0x41: 0100 0001 a2，b2
  当B有64个  var a = A.a2(a: .b64) 0x7f: 0111 1111 a2, b64 后6位存储B值
  当B有65个  var a = A.a2(a: .b65) 0x00 c0: 0000 0000 1100 0000 ;a2, b65
  当B有65个  var a = A.a3(a: .b65) 0x01 40: 0000 0001 0100 0000 ;a3, b65 后7位存储B 
  */
  ```

  - 多个参数

    ```swift
    enum A {
      enum B {
        case b1
        case b2
        case b3
      }
      case a1(a:B,b:B)
      case a2(a:B,b:B)
      case a3(a:B,b:B)
    } 
    var = A.a2(a: .b65,b: .b65) // 0x 40C0
    
    /*
    当B有64个  A.a2(a: .b65, b: .b65) 
    	0x40 C0: 0100 0000 1100 0000; a2, b65, b65 ; 第2-7存储参数a 后7位存储参数b值, 第1,8 01 一起代表枚举a2的值
    
    
    */
    
    ```

- 不同类型参数

  ```swift
  enum A {
      enum B {
          case b1
          case b2
          ...
          case b65
      }
      
      enum C {
          case c1
          case c2
          case c3
          case c4
          case c5
          case c6
          case c7
          case c8
      }
      case a1(a:B,b:C)
      case a2(a:B,b:C)
      // case a2(a:B,b:B) //这里第二个参数改为枚举B类型
      case a3(a:B,b:C)
      case a4(a:B,b:C)
      case a5(a:B,b:C)
      case a6(a:B,b:C)
      case a7(a:B,b:C)
      case a8(a:B,b:C)
  }
  var a = A.a8(a: .b65,b: .c7) // 0x e640
  print(MemoryLayout<A>.size) // 2
  print(MemoryLayout<A>.stride) // 2
  print("end")
  /*
  枚举A 有8项 0-7 3位可以描述 
  参数a有64个枚举值需要占7位； 参数b 有8项 0-7 3位可以描述 
  
  var a = A.a8(a: .b65, b: .c7)  0x e640  
  	1110 0110 0100 0000 ； 1-3 位 111代表a8; 110 代表c7; 后7位 代表b65
  
  如果讲 case a2(a:B,b:B) 参数b 类型修改为B 需要占用7位； 7 + 7 + 3 > 2 * 8 扩充1个字节 
  此时：
  var a = A.a8(a: .b65,b: .c7) 0x 0186c0 分3类 7，7，3； a8 3位, b65 7位, c7 7位
  0x0186c0 0000 0001 1000 0110 1 100 0000 
  				 0000 00011 0000110 1 1000000
  */
  ```

  

- 计算枚举中case大小的规则：前面n-1个参数所占二进制位的和要为第n个参数所占用二进制位或64位的最小正整数倍

  ```swift
  enum A{
      enum B { // 2位
          case b1
          case b2
          case b3
          case b4
      }
       case a1(t1:Int)  // 
       case a2(t1:Int8, t2:B,   t3:Int)
       case a3(t1:Int8, t2:Int, t3:B,    t4:Int32)
       case a4(t1:Int8, t2:Int, t3:Int16,t4:Int, t5:B,  t6:String)
  }
  /*
  a1  64位  8字节
  a2  8 + 2 + 64		 => 64 + 64 = 16字节
  a3  8 64 2 32 		=> 64 + 64 + 64 + 32 = 28
  a4  8 64 16 64 2 128 =>  64 + 64 + 64 + 64 + 64 + 128 = 40 + 16 = 56
  */
  print(MemoryLayout<A>.size)
  print(MemoryLayout<A>.stride)
  ```

  

#### 枚举为什么不可以定义存储属性？

- 枚举地址存储的是枚举值，关联值等，没有空间存储存储属性，计算属性 是方法，硬编码地址，符号表绑定，也不需要占用美枚举的内存空间

#### 结构体的内存布局？

- **结构体中的函数都是静态调用的**，程序编译完成之后函数地址就已经确定了，不需要去查找函数地址

#### 为什么加了mutation 就可以修改 结构体值了？

- push方法中`self`是常量`let`修饰的，修改`items`相当于修改结构体本身
- 查看SIL，加上 mutation这时`self`成了`var`修饰的引用类型  传的self 是inout 修饰

#### copy on write 的原理是什么？

- ref

#### Lazy的原理？ Lazy 修饰变量 和正常的结构体 内存大小区别？ 

- 为什么会比正常的多处8个字节？ 多1个字节标记是否创建，内存对齐多出8个
- 变更可选类型 根据是否创建值  底层解包
- dispatch once；线程安全只生成一次，get/ set 方法自动解包

```swift
class JClass {
    lazy var age:Int = 18
}
print(class_getInstanceSize(JClass.self)) // 32
metadata占8字节，refcount占8字节，Int类型占8字节应该是24字节，多出来的8字节怎么回事儿呢?
- 可以观察到age属性占了8字节，另外开辟了1字节用来标记延迟存储属性age是否被访问过，1表示未被访问过，值为空，0表示被访问过，有值
```

#### Swift-String的内存结构？ 定义时长度大于小于16，append之后长度超过16时又存储在哪里？后8个字节指向存储字符的地址吗？

- 长度小于16时

  ```
  var str1 = "0123456789ABCDE"
  print(Mems.memStr(ofVal: &str1))
  /*
   输出：
   0x3736353433323130
   0xef45444342413938
   */
  ```

- 长度大于16时  前8个字节存储字符串长度，后8个字节，存储是地址，指向实际值在常量区地址，

  - rax = rdi(0x100007610) + 0x7fffffffffffffe0 = 0x80000001000075F0
  - 真实地址 是 0x80000001000075F0 - 0x7fffffffffffffe0  = 0x1000075D0 
    - 相当于 0x80000001000075f0 - 0x20 = 偏移 32个字节

  ```swift
  var str1 = "0123456789ABCDEF"
  print(MemoryLayout.size(ofValue: str1))
  // 输出：16
  print(Mems.memStr(ofVal: &str1))
  /*
   输出：
   0xd000000000000010
   0x80000001000075f0
   */
  ```

- 拼接小于16

  ```swift
  var str1 = "0123456789"
  print(Mems.memStr(ofVal: &str1)) // 输出：0x3736353433323130 0xea00000000003938
  str1.append("A")
  print(Mems.memStr(ofVal: &str1)) // 输出：0x3736353433323130 0xeb00000000413938
  ```

- 拼接长度大于16

   ```swift
  var str1 = "0123456789ABCDEF"
  print(Mems.memStr(ofVal: &str1)) // 输出：0xd000000000000010 0x80000001000075e0
  str1.append("G")
  print(Mems.memStr(ofVal: &str1)) // 输出：0xf000000000000011 0x000000010043f8a0
  ```

  

#### Swift-Array内存结构？

- 占用8个字节 是指针； 数组的表象是结构体，但其本质是引用类型。

- 指针偏移 4* 8 字节是数组内的真实内容，存储的具体指 或者存储的指针

- 第一段8个字节：存放着数组相关引用类型信息内存地址

- 第二段8个字节：数组的引用计数

- 第三段8个字节：数组的元素个数

- 第四段8个字节：数组的容量

  ```swift
  var arr = [1, 2, 3, 4]
  print(MemoryLayout.stride(ofValue: arr)) // 8
  
  print(Mems.memStr(ofRef: arr))
  /*
   0x00007fff8e5f54d8
   0x0000000200000002
   0x0000000000000004
   0x0000000000000008
   0x0000000000000001
   0x0000000000000002
   0x0000000000000003
   0x0000000000000004
   */
  ```

  - 数组的容量会自动扩容至元素个数的两倍，且是8的倍数。

#### 计算属性 占用类和结构体存储空间吗？ 存储在什么内存的什么区域？

- 不占用，存储在栈区 函数

#### 类型存储属性 存储位置内存哪个区域？

- 实例属性占用内存空间
- static let 类型的属性，不占用实例的空间，存储在全局区； 硬编码地址 直接访问

#### Static关键字 和Class关键字的区别？ final关键字有什么作用？为什么？

- static 
- class
- final class 但凡用 final 修饰的都不可继承，它可以修饰 属性、方法、类 使用 final 可以提高性能。使用 final 修饰可以避免系统的动态派发(Dynamic Dispatch)

#### Static关键字修饰全局变量初始化未使用时 存储在那个区？

- A全局初始化区； B全局未初始化区； C不存储

#### static let 怎么实现单例效果？ 全局 + swift-once

- 类型属性没有占用实例的空间
- 类型属性是通过**指针**访问的，这里的`once`方法其实就是`swift_once`方法，也就是这块全局空间只会被开辟一次，从SIL看到执行`getter`方法时才开辟的空间并存储初始值，注意**类型属性也必须有一个初始值**，也可以起到延迟加载的效果
- var 在全局区域内定义变量并初始化赋值为10， 并没有使用，存储在那个区域（全局初始化区/全局未初始化区）

#### 代码编译期 如何消除方法返回值未使用 而引起的黄色警告？

- discardResult

子类继承父类的内存分布，属性和方法的内存分布

- Swift extension种添加的方法 存储在那些地方 ，调用方法的机制是什么？ 动态派发还是静态派发？
- Class类型中 方法调用有几种方式（虚表 / 硬编码 / 消息转发/ 内联调用）四种机制，分别是什么时候用到
- 正常定义的方法是如何调用的，
- 加上@objc dynamic 又是如何调用的，
- extension中是如何调用的
- extension中只加@objc 方法是如何调用的？
- final class 下方法是如何调用的？
- 继承自OC UIKit的类，继承自UIKit的方法是如何调用的？ 新添加的一些方法又是如何调用的？比如configUI()
- 子类派生类可以重写Extension定义的方法吗？ 为什么？
- Swift消息调用不再传递Objc，只有方法参数，那是如何做到传递objc-isa的？ 
- 虚函数表函数调用索引是编译时确定的，通过虚函数表的索引拿到函数地址，call函数地址，那如何实现多态？
- Swift类成员（非自OC的类）是如何访问变量的？ OC的类是如何访问成员变量的？
- OC如何调用Swift类的方法，消息转发机制如何能调用虚函数表调用机制的？
- 打开 编译链接优化选项开关时Release下又是如何调用的？ 有如何作用？