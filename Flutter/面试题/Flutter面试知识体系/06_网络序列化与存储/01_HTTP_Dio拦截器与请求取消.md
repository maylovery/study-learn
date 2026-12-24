# HTTP、Dio、拦截器与请求取消

## 一句话结论

网络层应统一管理客户端配置、认证、日志、错误映射和序列化，但保持业务 API 类型化。Dio 实例和全局拦截器通常初始化一次；请求应支持超时、取消、幂等与生命周期管理，不能把原始 dynamic 响应直接传到 UI。

> 课程对应：`_06_service/config.dart`、`http_request.dart`、`home_request.dart`。

## 1. 推荐分层

```text
UI / ViewModel
  → Repository（业务数据语义）
    → RemoteDataSource / API（接口定义）
      → HttpClient（Dio、认证、错误映射）
```

课程把配置、通用 request、HomeRequest 分开，方向正确；需要修正的是每次 request 都向静态 Dio 添加拦截器，会造成重复执行和潜在内存增长。

## 2. 客户端只初始化一次

```dart
class ApiClient {
  ApiClient({required String baseUrl})
      : dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
        )) {
    dio.interceptors.addAll([
      AuthInterceptor(),
      ErrorMappingInterceptor(),
      LogInterceptor(responseBody: false),
    ]);
  }

  final Dio dio;
}
```

日志拦截器应放最后，生产环境避免输出 Token、Cookie、手机号和完整响应体。

## 3. 类型化请求

```dart
Future<List<Movie>> fetchMovies({
  required int start,
  CancelToken? cancelToken,
}) async {
  final response = await dio.get<Map<String, dynamic>>(
    '/movies',
    queryParameters: {'start': start, 'count': 20},
    cancelToken: cancelToken,
  );
  final json = response.data ?? const {};
  final items = json['subjects'] as List<dynamic>? ?? const [];
  return items
      .map((item) => Movie.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);
}
```

业务层接收 `List<Movie>`，不依赖 Dio Response 或 Map 结构，便于测试和替换网络实现。

## 4. 拦截器职责

- Request：添加认证头、追踪 ID、语言和版本。
- Response：统一解包或刷新缓存元数据。
- Error：把 DioException 映射为领域错误。
- QueuedInterceptor：Token 刷新等必须串行的临界流程。

拦截器不是万能业务层。接口特定字段、页面提示和业务跳转不应全部塞进全局拦截器。

## 5. Token 刷新

```text
请求收到 401
  → 若已有刷新任务，等待同一个 Future
  → 否则只发起一次 refresh
  → 更新 Token
  → 重放允许重试的原请求
```

要防止并发刷新风暴、无限重试和刷新接口自身再次触发刷新。非幂等请求重放必须谨慎。

## 6. 请求取消

```dart
final cancelToken = CancelToken();

Future<void> load() async {
  try {
    await api.fetchMovies(start: 0, cancelToken: cancelToken);
  } on DioException catch (error) {
    if (CancelToken.isCancel(error)) return;
    rethrow;
  }
}

@override
void dispose() {
  cancelToken.cancel('page disposed');
  super.dispose();
}
```

取消能减少无效解析和回调，但服务端可能已经收到请求；涉及写操作不能把客户端取消等同于服务端回滚。

## 7. 错误分类

至少区分：取消、连接/解析、超时、HTTP 状态、业务错误、数据格式错误。UI 应依赖稳定领域错误，而不是到处判断 DioException.type。

## 8. 高频面试题

### Q1：为什么不能每次请求创建/添加全局拦截器？

连接配置难统一，拦截器可能累积并重复执行；客户端应按作用域复用，全局拦截器初始化一次，请求差异通过 Options 等参数传入。

### Q2：超时与取消有什么区别？

超时是等待超过限制后失败；取消是调用方主动终止关注/传输。二者都不必然撤销服务端已经执行的操作。

### Q3：GET 可以自动重试，POST 呢？

GET 通常幂等，适合有限重试；POST 是否安全取决于业务。支付、下单等需幂等键和服务端保证，不能客户端盲重放。

## 易错点与自测

- 重复添加拦截器。
- UI 直接依赖 DioException 和 dynamic。
- 日志泄露认证信息。
- Token 刷新并发风暴。
- 页面销毁后请求继续回调。
- [ ] 能设计网络分层。
- [ ] 能说明一次安全 Token 刷新流程。
- [ ] 能区分取消、超时和服务端回滚。

## 关联课程与官方资料

- 小马哥：`_06_service`
- [Dio package](https://pub.dev/packages/dio)

