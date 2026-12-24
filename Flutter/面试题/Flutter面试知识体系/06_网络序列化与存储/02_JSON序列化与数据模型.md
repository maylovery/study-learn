# JSON 序列化与数据模型

## 一句话结论

JSON 是不可信的动态边界，进入应用后应尽快转换成不可变、类型明确的模型。小项目可手写 `fromJson/toJson`；中大型项目优先代码生成，减少字段拼写、嵌套转换和空值处理错误。

> 课程对应：豆瓣 `home_model.dart` 与 `HomeRequest.requestMovieList`。

## 1. 手写模型

```dart
class Movie {
  const Movie({required this.id, required this.title, required this.rating});

  final String id;
  final String title;
  final double rating;

  factory Movie.fromJson(Map<String, dynamic> json) {
    return Movie(
      id: json['id'] as String,
      title: json['title'] as String? ?? '未命名',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'rating': rating,
  };
}
```

数字字段不要直接假定 double；JSON 解析后可能是 int，用 `num.toDouble()` 更稳健。

## 2. 课程 Model 的问题

- 非空字段没有现代空安全初始化。
- 深层 `json['images']['medium']` 缺字段时直接崩溃。
- `directors[0]` 假设数组非空。
- 全局 counter 生成 rank，使模型解析带副作用且分页会错位。
- 可变字段过多，状态变化难追踪。

rank 应由服务端、列表下标或明确业务层计算，不应依赖全局解析计数器。

## 3. 代码生成

```dart
@JsonSerializable()
class User {
  const User({required this.id, required this.name});

  final String id;
  @JsonKey(name: 'display_name')
  final String name;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
  Map<String, dynamic> toJson() => _$UserToJson(this);
}
```

生成方式适合模型多、嵌套复杂的项目；需把生成步骤加入开发和 CI 流程，并决定生成文件是否提交仓库。

## 4. DTO 与领域模型

接口 DTO 不一定等于业务模型：

```text
MovieDto（接口字段、允许缺失）
  → 校验/转换
Movie（业务不变量、类型严格）
```

当后端结构频繁变化或领域逻辑复杂时分离两者；简单 CRUD 不必机械增加一层。

## 5. 解析失败策略

- 核心字段缺失：返回格式错误，不构造无效对象。
- 可选展示字段缺失：提供合理默认值。
- 列表单项异常：根据产品决定整页失败还是跳过并上报。
- 保留安全的错误路径信息，但不要把敏感原始响应完整上报。

大响应的 JSON 解码/模型转换可能阻塞 UI Isolate，应在 Profile 中验证；确有卡顿再移到其他 Isolate，并衡量传输成本。

## 6. 高频面试题

### Q1：为什么 Flutter 不常用运行时反射做 JSON？

运行时反射会妨碍 tree shaking 和包体优化，因此常使用手写或编译期代码生成。

### Q2：Map<String, dynamic> 为什么不应传到 UI？

字段名和类型错误只能运行时发现，缺少补全，也让接口结构渗透各层。模型把动态边界集中在解析处。

### Q3：所有 JSON 都放 Isolate 解析吗？

不需要。小响应切换 Isolate 的创建/传输成本可能更高；用 Profile 数据判断，大列表或复杂转换确实掉帧时再迁移。

## 易错点与自测

- `int` 强转为 double。
- 深层字段无空值/类型保护。
- 解析函数修改全局状态。
- 把默认值用于本应报错的核心字段。
- [ ] 能写出安全的 fromJson。
- [ ] 能说明 DTO 与领域模型何时分离。
- [ ] 能制定字段缺失策略。

## 关联课程与官方资料

- 小马哥：`douban/model/home_model.dart`
- [JSON and serialization](https://docs.flutter.dev/data-and-backend/serialization/json)

