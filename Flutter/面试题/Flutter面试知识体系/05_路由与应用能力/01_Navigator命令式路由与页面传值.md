# Navigator 命令式路由与页面传值

## 一句话结论

Navigator 维护 Route 栈：`push` 把页面压栈，`pop` 出栈并可返回结果。简单移动端流程使用命令式路由直观可靠；页面输入优先通过类型明确的构造函数传递，返回值通过 `Future<T?>` 接收。

> 课程对应：`_11_router_manager` 中的普通跳转、命名路由、参数、返回值和未知路由。

## 1. 路由栈

```text
push Detail             pop(result)
Home ───────▶ Home/Detail ───────▶ Home
```

```dart
final result = await Navigator.of(context).push<String>(
  MaterialPageRoute(
    builder: (_) => const DetailPage(productId: 'p100'),
  ),
);

if (!context.mounted) return;
showMessage(result ?? '未选择');
```

详情页返回：

```dart
Navigator.of(context).pop('已收藏');
```

泛型应表达返回值类型，减少 dynamic 和强制转换。

## 2. 页面传参

优先构造函数：

```dart
class DetailPage extends StatelessWidget {
  const DetailPage({required this.productId, super.key});
  final String productId;
}
```

优点：编译期检查、依赖明确、易测试。若使用 `RouteSettings.arguments`，入口处必须集中校验类型，避免在页面深处强转失败。

通常只传 ID 或轻量不可变参数；详情数据由目标页面按 ID 获取，避免跨层传递巨大可变对象和过期数据。

## 3. 常用栈操作

- `push`：压入新路由。
- `pop`：弹出当前路由。
- `pushReplacement`：替换当前路由，如登录成功。
- `pushAndRemoveUntil`：压入并清理部分历史，如退出登录回入口。
- `popUntil`：回退到满足条件的已有路由。
- `maybePop` / `canPop`：尊重路由是否允许返回。

清栈是显著状态变化，应有明确产品语义，不能为了“返回首页”随意删除整个栈。

## 4. 命名路由

课程展示了 `routes`、`onGenerateRoute`、`onUnknownRoute`。它适合小型固定路由表：

```dart
MaterialApp(
  routes: {
    '/': (_) => const HomePage(),
    '/about': (_) => const AboutPage(),
  },
  onUnknownRoute: (_) => MaterialPageRoute(
    builder: (_) => const NotFoundPage(),
  ),
)
```

但复杂深链、Web URL、嵌套路由和重定向场景，官方更建议 Router 体系或路由包，而不是继续堆字符串命名路由。

## 5. 返回拦截与 PopScope

课程使用的 `WillPopScope` 已由 `PopScope` 取代，后者支持预测性返回手势：

```dart
PopScope<void>(
  canPop: !hasUnsavedChanges,
  onPopInvokedWithResult: (didPop, result) async {
    if (didPop) return;
    final leave = await confirmLeave(context);
    if (leave && context.mounted) Navigator.of(context).pop();
  },
  child: const EditView(),
)
```

不要在多个层级重复拦截返回；未保存表单应同时考虑系统返回、AppBar 返回和路由重定向。

## 6. 多 Navigator

底部 Tab 各自保留独立导航历史时，可为每个分支建立嵌套 Navigator。此时要明确：

- 返回键先弹当前分支还是退出应用；
- Dialog 应显示在根 Navigator 还是分支 Navigator；
- GlobalKey 生命周期；
- Deep Link 如何定位具体分支栈。

## 7. 高频面试题

### Q1：push 为什么能 await？

`push<T>` 返回 `Future<T?>`；当该 Route 被 pop 时，pop 传入的结果完成这个 Future。

### Q2：构造参数和 arguments 怎么选？

直接创建 Route 时优先构造参数，类型安全且依赖明确；统一路由表解析 URL/RouteSettings 时可集中解析 arguments，再转换成类型化页面参数。

### Q3：WillPopScope 为什么不再推荐？

现代 Android 预测性返回需要提前知道是否允许返回；PopScope 提供 `canPop` 和返回结果回调，更符合当前导航机制。

## 易错点与自测

- await 路由后不检查 context.mounted。
- routeName 重复；课程 About 和 Detail 就存在相同字符串风险。
- arguments 到处 dynamic 强转。
- 无意清空导航栈。
- [ ] 能写出传参和带结果返回。
- [ ] 能说明 replacement、removeUntil 的语义。
- [ ] 能用 PopScope 处理未保存表单。

## 关联课程与官方资料

- 小马哥：`_11_router_manager`
- [PopScope API](https://api.flutter.dev/flutter/widgets/PopScope-class.html)

