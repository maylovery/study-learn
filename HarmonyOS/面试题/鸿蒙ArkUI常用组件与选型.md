# 鸿蒙 ArkUI 常用组件与选型

> 面试目标：不只列组件名，还要能解释组件负责什么、什么时候使用，以及列表、导航和多端适配中的注意事项。

## 一、先建立整体分类

ArkUI 常用组件可以分成以下几类：

| 分类 | 常用组件 |
|---|---|
| 基础展示 | `Text`、`Image`、`Divider`、`Blank`、`Badge` |
| 线性与层叠布局 | `Row`、`Column`、`Flex`、`Stack`、`RelativeContainer` |
| 栅格与分栏 | `GridRow`、`GridCol`、`SideBarContainer`、`RowSplit`、`ColumnSplit` |
| 滚动与长列表 | `Scroll`、`List`、`ListItem`、`ListItemGroup`、`Grid`、`WaterFlow` |
| 导航与切换 | `Navigation`、`NavDestination`、`Tabs`、`TabContent` |
| 输入与选择 | `TextInput`、`TextArea`、`Search`、`Button`、`Checkbox`、`Radio`、`Toggle`、`Select`、`Slider` |
| 轮播与刷新 | `Swiper`、`Refresh`、`LoadingProgress`、`Progress` |
| 弹窗与浮层 | `AlertDialog`、`CustomDialog`、`bindSheet`、`bindMenu`、`bindPopup` |
| 图片与音视频 | `Image`、`ImageAnimator`、`Video` |
| Web 与原生渲染 | `Web`、`XComponent`、`Canvas`、`NodeContainer` |
| 绘制 | `Canvas`、`Circle`、`Rect`、`Path`、`Shape` |

新项目通常使用 **ArkTS 声明式开发范式 + Stage 模型**。ArkUI 组件由状态驱动刷新，不应像传统命令式 UI 一样到处直接查找并修改控件。

## 二、基础展示组件

### 1. Text

用于普通文本展示，常用能力包括字体、颜色、最大行数、溢出方式、文本选择等。

```ts
Text('融媒体客户端')
  .fontSize(20)
  .fontWeight(FontWeight.Bold)
  .fontColor('#1F2329')
  .maxLines(1)
  .textOverflow({ overflow: TextOverflow.Ellipsis })
```

注意动态字体和多语言环境下文本长度变化，不要只按中文固定宽度设计。

### 2. Image

用于显示本地资源、网络图片、PixelMap 等。

```ts
Image($r('app.media.cover'))
  .width(120)
  .height(80)
  .objectFit(ImageFit.Cover)
  .borderRadius(8)
```

信息流中应注意：

- 按显示尺寸加载图片，避免大图直接解码；
- 设置占位图和失败图；
- Cell 复用时校验 URL 或任务标识，避免图片串位；
- 控制内存缓存、磁盘缓存和并发请求数量。

### 3. Divider、Blank、Badge

- `Divider`：分割线；
- `Blank`：在 Row/Column 中占据剩余空间，类似弹性占位；
- `Badge`：角标、未读数或状态提示。

```ts
Row() {
  Text('消息')
  Blank()
  Badge({ count: 8 }) {
    Image($r('app.media.message'))
      .width(24)
      .height(24)
  }
}
```

## 三、布局组件

### 1. Row 和 Column

- `Row`：子组件按水平方向排列；
- `Column`：子组件按垂直方向排列。

```ts
Row({ space: 12 }) {
  Image($r('app.media.avatar'))
    .width(44)
    .height(44)
    .borderRadius(22)

  Column({ space: 4 }) {
    Text('用户名').fontWeight(FontWeight.Medium)
    Text('消息摘要').fontColor('#8A8F99')
  }
  .alignItems(HorizontalAlign.Start)
  .layoutWeight(1)
}
.width('100%')
.padding(16)
```

面试中要能说明 `justifyContent` 控制主轴排列，`alignItems` 控制交叉轴对齐。

### 2. Flex

适用于需要换行、方向切换及更灵活主轴/交叉轴控制的布局，概念接近 CSS Flexbox。

```ts
Flex({
  direction: FlexDirection.Row,
  wrap: FlexWrap.Wrap,
  justifyContent: FlexAlign.Start
}) {
  ForEach(this.tags, (tag: string) => {
    Text(tag).padding({ left: 10, right: 10, top: 6, bottom: 6 })
  })
}
```

### 3. Stack

用于层叠布局，例如图片上覆盖标题、播放按钮和渐变蒙层。

```ts
Stack({ alignContent: Alignment.Center }) {
  Image(this.cover).width('100%').height(220).objectFit(ImageFit.Cover)
  Image($r('app.media.play')).width(48).height(48)
}
```

### 4. RelativeContainer

适合组件之间存在明确锚点关系的复杂布局。相比层层嵌套 Row/Column，可以减少布局层级，但约束 ID 和依赖关系必须清晰，避免循环依赖。

### 5. GridRow 和 GridCol

这是响应式栅格布局组件，适合根据窗口断点改变栏目跨度。手机、平板、折叠屏和分屏场景应优先根据**当前窗口宽度**适配，而不是判断设备型号。

```ts
GridRow({ columns: { sm: 4, md: 8, lg: 12 }, gutter: 16 }) {
  GridCol({ span: { sm: 4, md: 3, lg: 3 } }) {
    ChannelList()
  }

  GridCol({ span: { sm: 4, md: 5, lg: 6 } }) {
    FeedList()
  }

  GridCol({ span: { sm: 0, md: 0, lg: 3 } }) {
    RecommendPanel()
  }
}
```

## 四、滚动、列表与网格

### 1. Scroll

`Scroll` 让一个子组件整体滚动，适合内容数量有限的详情页、表单页。

```ts
Scroll() {
  Column() {
    ArticleHeader()
    ArticleBody()
    CommentSummary()
  }
}
```

不要用 `Scroll + Column + ForEach` 承载超长信息流，因为所有子组件可能一次性创建，内存和首屏构建成本较高。

### 2. List、ListItem、ListItemGroup

`List` 适合长列表和信息流；配合 `LazyForEach` 实现按需创建。

```ts
List({ space: 10 }) {
  LazyForEach(this.dataSource, (item: FeedItem) => {
    ListItem() {
      FeedCard({ item: item })
    }
  }, (item: FeedItem) => item.id)
}
.cachedCount(3)
.onReachEnd(() => this.loadNextPage())
```

关键点：

- 为数据提供稳定且唯一的 key；
- 不要使用会变化的 index 作为业务唯一标识；
- 控制预加载数量，不能认为越大越流畅；
- Cell 离屏时停止动画、视频和无效网络任务；
- 分组列表使用 `ListItemGroup`；
- 下拉刷新可配合 `Refresh`。

### 3. Grid、GridItem

适用于宫格、频道卡片、图片墙等规则网格。

```ts
Grid() {
  LazyForEach(this.dataSource, (item: Channel) => {
    GridItem() {
      ChannelCard({ item: item })
    }
  }, (item: Channel) => item.id)
}
.columnsTemplate('repeat(auto-fill, 160vp)')
.columnsGap(12)
.rowsGap(12)
```

### 4. WaterFlow、FlowItem

适用于不同高度卡片组成的瀑布流，如图文社区或发现页。使用时要关注图片高度计算、滚动位置恢复以及数据变化导致的布局跳动。

## 五、导航和页面切换

### 1. Navigation 和 NavDestination

新项目推荐使用 `Navigation` 管理页面栈，具体业务页面使用 `NavDestination`。它支持标题栏、工具栏、路由栈、转场以及单栏/双栏适配，比旧式 `router` 更适合多设备应用。

```ts
@Entry
@Component
struct MainPage {
  pathStack: NavPathStack = new NavPathStack()

  @Builder
  pageMap(name: string, param: object) {
    if (name === 'article') {
      ArticlePage({ articleId: (param as ArticleParam).id })
    }
  }

  build() {
    Navigation(this.pathStack) {
      FeedPage({
        onOpenArticle: (id: string) => {
          this.pathStack.pushPath({ name: 'article', param: { id: id } })
        }
      })
    }
    .navDestination(this.pageMap)
    .mode(NavigationMode.Auto)
    .title('推荐')
  }
}
```

`NavigationMode.Auto` 可以根据条件在单栏和双栏间适配。业务状态不应绑死在某一种页面形式中：手机上详情可能是 push，展开屏上可能显示在右侧 pane，但选中的 `articleId` 应是同一份状态。

### 2. Tabs 和 TabContent

适用于首页底部标签或大屏侧边标签。

```ts
Tabs({ barPosition: BarPosition.End }) {
  TabContent() { FeedPage() }.tabBar('推荐')
  TabContent() { VideoPage() }.tabBar('视频')
  TabContent() { MessagePage() }.tabBar('消息')
  TabContent() { ProfilePage() }.tabBar('我的')
}
```

注意页面可见性：不可见 Tab 中的动画、Timer、定位和视频不应继续空跑。底部栏切换与页面栈跳转是两种不同层次的导航，不要全部混入一个扁平路由栈。

### 3. SideBarContainer

用于侧边栏和内容区结构，适合平板或宽屏应用。三栏布局可由 `Navigation + SideBarContainer` 组合实现。

## 六、输入和选择组件

### 1. TextInput、TextArea、Search

- `TextInput`：单行输入；
- `TextArea`：多行输入；
- `Search`：搜索框及搜索交互。

```ts
TextInput({ placeholder: '请输入手机号', text: this.phone })
  .type(InputType.PhoneNumber)
  .maxLength(11)
  .onChange((value: string) => this.phone = value)
```

注意输入校验、键盘类型、焦点管理、敏感信息展示、粘贴内容及提交时二次校验。客户端校验只改善体验，真正的安全校验必须在服务端完成。

### 2. Button

用于主要操作和点击交互。提交类按钮需防止重复点击，并结合 loading、禁用状态和接口幂等设计。

### 3. Checkbox、Radio、Toggle

- `Checkbox`：多个选项可同时选择；
- `Radio`：一组选项中单选；
- `Toggle`：开关状态。

### 4. Select、Slider、Picker

- `Select`：下拉选择；
- `Slider`：连续或分段数值调整；
- `TextPicker`、`DatePicker`、`TimePicker`：滚轮选择文本、日期和时间。

## 七、刷新、轮播和进度

### 1. Swiper

用于 Banner、图片轮播和页面滑动切换。

```ts
Swiper() {
  ForEach(this.banners, (item: BannerItem) => {
    Image(item.imageUrl)
      .width('100%')
      .height(180)
      .objectFit(ImageFit.Cover)
  }, (item: BannerItem) => item.id)
}
.autoPlay(true)
.interval(4000)
.loop(true)
```

页面不可见时应暂停自动轮播；不要让多个不可见 Swiper 同时执行动画。

### 2. Refresh

用于包裹可滚动组件并提供下拉刷新。需要明确区分：刷新第一页、加载下一页、空态和失败重试。

### 3. Progress 和 LoadingProgress

- `Progress`：展示确定或不确定进度；
- `LoadingProgress`：常用于小型加载指示。

## 八、弹窗与浮层

常见能力包括：

- `AlertDialog`：系统风格确认弹窗；
- `CustomDialog`：自定义弹窗；
- `bindSheet`：半模态面板；
- `bindMenu`：菜单；
- `bindPopup`：气泡提示。

选型原则：

- 需要用户明确确认的危险操作使用 Dialog；
- 需要承载更多操作或内容的临时页面使用 Sheet；
- 与某个控件相关的少量选项使用 Menu；
- 简短解释使用 Popup/Toast 类即时反馈。

弹窗不是独立业务系统。登录态、请求状态和表单数据应由上层状态管理，避免关闭弹窗后状态丢失或重复提交。

## 九、媒体、Web 和底层渲染

### 1. Video

`Video` 可用于一般视频播放。复杂短视频和直播业务通常还需要播放器控制层管理：播放器实例、预加载、缓存、前后台、音频焦点、列表可见性和播放状态。

```text
UI组件
  ↓
PlaybackCoordinator
  ↓
PlayerPool（当前、前一个、后一个）
  ↓
系统播放器或音视频 SDK
```

### 2. Web

用于展示 Web 内容，通常配合 `WebviewController`。安全注意事项：

- 只允许可信 URL 或域名；
- JSBridge 使用方法白名单；
- 对来源、参数和登录态进行校验；
- 敏感操作二次鉴权；
- 限制文件访问、跳转和下载能力；
- 页面销毁时解除回调和资源引用。

### 3. XComponent

`XComponent` 为图形、游戏、相机、视频或 C/C++ 原生渲染提供承载表面，适合对接 Native/NDK、OpenGL ES、Vulkan 等场景。

面试中可以这样区分：

```text
普通声明式 UI → ArkUI 基础组件
自定义 2D 绘制 → Canvas
底层图形/Native 渲染表面 → XComponent
网页内容 → Web
```

### 4. Canvas 与 Shape

- `Canvas`：通过绘制上下文执行自定义绘制；
- `Circle`、`Rect`、`Path` 等 Shape：声明式描述简单矢量图形。

复杂自绘时应避免每帧重复创建大量对象和执行昂贵计算。

## 十、渲染控制不是普通组件，但必须会

### 1. ForEach 和 LazyForEach

- `ForEach`：适合数量有限的数据；
- `LazyForEach`：适合 List/Grid 等大数据容器，按需创建。

二者需要稳定 key，key 影响节点复用和局部更新。不要把“用了 LazyForEach”直接等同于性能一定好，Cell 本身的布局、图片和状态设计仍然重要。

### 2. if/else

状态变化时可以切换组件子树。频繁切换复杂子树会带来创建和销毁成本；如果只是显隐，也要结合是否需要保留状态和资源决定使用条件渲染还是可见性控制。

### 3. 自定义组件与 Builder

- `@Component`：封装带状态、生命周期和完整结构的可复用组件；
- `@Builder`：抽取局部 UI 构建逻辑；
- `@BuilderParam`：把 UI 构建能力作为参数传入；
- `AttributeModifier`/Modifier：复用属性与行为组合。

业务上应按职责拆组件，而不是为了减少一个 build 文件把每几行代码都抽成组件。

## 十一、融媒体业务常见组合

### 1. 信息流首页

```text
Navigation
└── Tabs
    └── Refresh
        └── List + LazyForEach
            └── ListItem
                └── Row / Column / Stack / Image / Text
```

### 2. 短视频上下滑

```text
Navigation
└── Swiper 或纵向分页容器
    └── Stack
        ├── 视频渲染视图
        ├── 渐变蒙层
        ├── 作者和标题
        └── 点赞、评论、分享按钮
```

播放器实例和播放状态不应完全绑定到每一个 Cell，最好由页面级协调器统一管理。

### 3. IM 会话列表

```text
Navigation
└── List + LazyForEach
    └── ListItem
        ├── Image（头像）
        ├── Column（名称、摘要）
        ├── Text（时间）
        └── Badge（未读数）
```

消息详情页还需要倒序加载历史消息、保持滚动锚点、控制图片和语音资源，以及只更新发生变化的消息项。

### 4. 平板/折叠屏

```text
Navigation(Auto)
├── 左侧：频道或列表
└── 右侧：详情
```

更宽窗口可组合：

```text
SideBarContainer + Navigation
├── 频道栏
├── 信息流
└── 详情区
```

布局切换应由断点和窗口宽度驱动，窗口变窄后双栏可以回到单栏，但选中项、详情 ID、视频进度等业务状态应继续保留。

## 十二、面试快速回答

> ArkUI 常用组件主要分为基础展示、布局、滚动列表、导航、输入、弹窗、媒体和自绘几类。常见布局使用 Row、Column、Flex、Stack，响应式页面用 GridRow、GridCol 和 SideBarContainer；长列表优先用 List 或 Grid 配合 LazyForEach，而不是 Scroll 套大量子节点；页面导航推荐 Navigation 和 NavDestination，Tabs 负责一级栏目切换；媒体场景会用 Image、Video，复杂 Native 渲染用 XComponent，Web 内容使用 Web。手机、平板、折叠屏和分屏适配以当前窗口尺寸和断点为依据，Navigation Auto 可以帮助完成单双栏切换，但业务状态应独立于具体布局。

## 十三、最容易追问的组件差异

### Scroll 和 List

- `Scroll`：一个子树整体滚动，适合数量有限的内容；
- `List`：列表语义明确，可配合懒加载和列表项复用优化，适合大量同类数据。

### ForEach 和 LazyForEach

- `ForEach`：通常一次构建数据对应的节点；
- `LazyForEach`：按需提供节点，适合长列表，但需要实现数据源通知和稳定 key。

### Row/Column 和 Flex

- `Row/Column`：线性布局简单直接；
- `Flex`：需要换行、方向和弹性分配时更合适。

### Grid 和 GridRow/GridCol

- `Grid`：用于展示重复网格数据，本身也可滚动；
- `GridRow/GridCol`：用于页面级响应式栅格和栏目跨度，不是同一个用途。

### Navigation 和 router

- `router`：传统页面级路由；
- `Navigation`：组件化路由容器，暴露路由栈，支持更丰富的生命周期、转场、拦截和单双栏适配；新业务优先考虑 Navigation。

### Video 和 XComponent

- `Video`：使用 ArkUI 提供的普通视频能力；
- `XComponent`：给自研渲染、Native 播放器或图形引擎提供底层表面，灵活但接入和生命周期管理更复杂。

## 参考资料

- [ArkUI 简介](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/arkui-overview/)
- [ArkTS UI 开发概述](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/arkts-ui-development-overview/)
- [组件导航和页面路由概述](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-v5/arkts-navigation-introduction-V5/)
- [多设备组件布局最佳实践](https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-multi-device-component-layout/)
