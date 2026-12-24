# Key-Value、文件与数据库

## 一句话结论

存储选型取决于数据结构、查询方式、安全性和生命周期：少量偏好用 Key-Value，完整文件/二进制用文件系统，结构化可查询数据用数据库，敏感凭证使用平台安全存储。状态管理内存不是持久化。

## 1. 选型表

| 场景 | 方案 |
| --- | --- |
| 主题、首次启动、简单开关 | Key-Value / shared_preferences |
| JSON 导出、下载文件、图片 | 文件系统 + path_provider |
| 离线列表、关联查询、分页 | SQLite/数据库 |
| Token、密钥 | Keychain/Keystore 封装的安全存储 |
| 大型临时响应 | 有边界的磁盘缓存 |

SharedPreferences 不适合大对象、复杂查询、强事务或敏感明文。

## 2. Key-Value 的分层

```text
ThemeViewModel
  → SettingsRepository
    → KeyValueStore
```

UI 不直接散落字符串 key。Repository 统一默认值、迁移和数据语义：

```dart
class SettingsRepository {
  SettingsRepository(this.store);
  final KeyValueStore store;

  Future<bool> loadDarkMode() => store.getBool('dark_mode', fallback: false);
  Future<void> saveDarkMode(bool value) => store.setBool('dark_mode', value);
}
```

## 3. 文件存储

不要硬编码系统路径。通过 path_provider 获取平台允许的目录，并区分：文档、缓存、临时目录。

安全写入可采用：写临时文件 → flush/close → 原子替换目标文件，避免崩溃时只留下半个 JSON。并发读写同一文件要串行化。

缓存目录内容可能被系统清理，不能存用户唯一数据。

## 4. 数据库

数据库适合：结构化记录、条件查询、排序分页、索引、事务和数据关联。

设计关注：

- 主键和唯一约束；
- 查询对应索引；
- schema version 与迁移；
- 事务边界；
- Repository 隔离 SQL；
- 数据库操作避免阻塞 UI；
- 测试迁移和回滚策略。

不要把 API JSON 原样塞入一个字符串列就宣称完成离线数据库设计。

## 5. 敏感数据

普通 Key-Value 和数据库文件默认不等于加密。Token 应使用系统 Keychain/Keystore 对应的安全存储；密码通常不应在客户端保存。日志、备份、截图和剪贴板也可能泄露敏感信息。

客户端任何密钥都可能被提取，真正的服务端机密不能打包进 App。

## 6. 数据迁移

版本升级时存储结构可能变化：

```text
v1 → v2：增加字段/默认值
v2 → v3：拆表、建索引、转换旧值
```

迁移必须可测试、按顺序执行、失败可诊断。破坏性清库只适用于明确允许丢失的缓存，不适用于用户数据。

## 7. 高频面试题

### Q1：SharedPreferences 能保存登录 Token 吗？

功能上能保存字符串，但安全性不足。认证凭证应使用平台安全存储，并结合过期、刷新、撤销和日志脱敏。

### Q2：文件和数据库怎么选？

整体读写的文档/二进制适合文件；需要按字段查询、排序、分页、关联和事务的数据适合数据库。

### Q3：为什么 UI 不直接操作存储插件？

Repository 抽象能集中 key/schema、默认值、迁移和错误处理，也方便测试与替换实现。

## 易错点与自测

- 敏感信息明文存储。
- 硬编码文件路径。
- 无数据库版本迁移。
- 把缓存当唯一数据源。
- [ ] 能为四种数据选择存储。
- [ ] 能说明一次数据库迁移策略。
- [ ] 能区分缓存目录与文档目录。

## 官方资料

- [Flutter persistence cookbook](https://docs.flutter.dev/cookbook/persistence)

