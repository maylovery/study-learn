---
title: 前端面试基本分析1
date: 2018-12-1 08:39:00
categories: 
- 面试   
tags:    
- 面试
---

> 流程

- 模拟一面
 - 面试技巧 页面布局类
 - CSS盒模型 DOM事件类
 - HTTP协议类 原型链类
 - 面向对象类 通信类
 - 前端安全类 前端算法类 
- 模拟二面
 - 面试技巧
 - 渲染机制类
 - JS运行机制类
 - 页面性能
 - 错误监控
- 模拟三面
 - 面试技巧
 - 业务能力
 - 团队协作能力
 - 带人能力
- 模拟终面
 - 面试技巧
 - 职业竞争力
 - 职业规划


> 公司招聘 职位描述分析
 
- 京东
    - 负责PC端和移动端相关的前端开发工作
    - 负责APP H5 开发，完成界面和后端交互开发
    - 与后端工程师协作 调试数据接口
    - 负责前端组件库的建立 
    - 负责对现有系统的优化与重构
    - 精通HTML5 特性，了解最新的HTML5最新规范，能用HTML5特性构建移动WebAPP
    - 熟悉当前流行的JavaScript 类库，熟悉 JavaScript面向对象编程方法
    - 熟悉Web标准  对表现与数据分离 HTML 至少熟悉一种前端MVC框架 并有实战经验
    - 具有前端架构分析与设计能力，习惯于OOP开发方式
    - 熟悉Web前沿技术和新技术调研
    - 了解CSS预编译语言 sass less等
    - 熟悉web构建工具 Grunt Glub 能够自己搭建前端构建环境
    - 有服务端开发者经验者优先

- 查看公司网站 所包含技术点
    - `<meta>` 标签
    - `<link>` dns-prefetch 图片/静态资源预解析
    - `<script>` async src 异步加载Js文件
- Font 字体文件

> 前端技术栈

 - jQuery
 - Vue 
 - React
 - Node.js
 - Anguarl
 - Sass
 - less
 - Grunt
 - Gulp
 - npm
 - webpack
 - browserify

> 简历阶段 
 
 - 概况  
   - 描述 简洁明了
 - 技能 
   - 专业技能，技能点全面 5-10条
 - 经历
  - 公司 - 项目 - 技能点 - 所做贡献 - 成长收获

> 一面

- 页面布局  请写出三栏布局 两边宽度100px 中间自适应 
  - 5种解决方案： (浮动/绝对定位/table/flex/grid) 各自优缺点
  - 三栏 上中下如何布局 两栏 上下，左右如何布局（固定一个部分）
  - Html标签语义化，页面布局，CSS基础，思维灵活多找哪个解决方案，代码规范
- CSS盒模型
- DOM事件
- HTTP协议
- 面向对象
- 原型链
- 通信
- 安全
- 算法

> 三栏布局技术实现

+ 1.浮动 左右浮动固定宽度，中间自适应 缺点：高度不固定会溢出边界
![屏幕快照 2018-11-27 上午6.55.59](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-27%20%E4%B8%8A%E5%8D%886.55.59.png?200x)


+ 2.绝对定位 左中右三个模块都绝对定位，中间这只距左右的距离 。自适应
![屏幕快照 2018-11-27 上午6.56.43](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-27%20%E4%B8%8A%E5%8D%886.56.43.png?200x)


+ 3.flexBox布局 设置父试图 `display:flex` .左右设置固定宽度  中间设置`flex:1`
 ![屏幕快照 2018-11-27 上午6.57.44](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-27%20%E4%B8%8A%E5%8D%886.57.44.png?200x)

+ 4.表格布局 父控件100% display:table .左中右子空间设置dispaly:table-cell ；之后左右设置固定宽度。中间自适应拉伸
![屏幕快照 2018-11-27 上午6.59.10](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-27%20%E4%B8%8A%E5%8D%886.59.10.png?200x)

+ 5.grid布局 父识图设置100%； display:grid; grid-template-rows:100px;grid-template-columns:300px auto 300px
   ![屏幕快照 2018-11-27 上午6.59.57](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-27%20%E4%B8%8A%E5%8D%886.59.57.png?200x)

> CSS盒模型

- 基本概念 标准模型| IE模型 ；区别：宽度计算
```JS
IE模型 width = contentW + paddding + boder
```
- CSS如何设置两种模型 
```CSS
box-sizing:content-box | border-box;
```

- JS如何获取盒模型对应的宽和高 
    ```JS
    dom.style.width/height     //只取行间样式设置 可以set设置
    dom.currentStyle.width/height  //ALl可取 IE下 未设置取默认值
    dom.getComputedStyle(dom).width/height // All可取
    dom.getBoundingClientRect().widht/height
    
    dom.getComputedStyle是一个可以获取当前元素所有最终使用的CSS属性值。`var style = window.getComputedStyle("元素", "伪类");`
    
    `getBoundingClientRect`用于获得页面中某个元素的左，上，右和下分别相对浏览器视窗的位置 可以用来判断是否在屏幕上显示
    
    ```
 
- 根据盒模型解释边距重叠
  - 垂直边距 
  - 正正/负负值 取绝对值大的(20,10) => 20
  - 一正一负取两个值的绝对值相加(20,-10) => 30
 
- BFC解决方案
```JS
设置父试图的overflow:
overflow:hidden | auto
BFC 内子元素即使是float 也会参与高度计算
```

> DOM 事件类

```
- DOM事件模型
- DOM事件流
- 描述DOM事件捕获的具体流程
- Event对象的常见应用
- 自定义事件
```

- DOM 事件模型

```JS
DOM0 element.onclick=function(){}
DOM2 element.addEventListener('click',function(){})
DOM3 element.addeventListener('keyup',function(){})
```
- DOM事件流  分三个阶段：捕获阶段，目标阶段，事件冒泡阶段
 - 事件冒泡：点击了一个button 向所有的父级一层一层上去传递，为事件冒泡
 - 事件捕获：发生和冒泡顺序相反，window -> doucument -> body -> sectionOne -> button
 - window点击事件更改为使用事件捕获模式。(`addEventListener`最后一个参数，为true则代表使用事件捕获模式，false则表示使用事件冒泡模式。 
 ```JS
     window.addEventListener('click', function() {
      console.log('4. You click window');
    }, true);
 ```
 - 事件冒泡阶段是可以被阻止的：`stopPropagation`
 ```JS
 button.addEventListener('click', function(event) {
  // event为事件对象
  console.log('1. You click Button');
  event.stopPropagation();
  console.log('Stop Propagation!');
}, false);
 ```
- Event对象常见的应用
 
```JS
event.preventDefault() // 阻止事件的默认动作
event.stopPropagation() // 阻止冒泡 阻止后续的监听
event.stopImmediatePropagation() // 阻止冒泡 包括本身
event.currentTarget // 监听事件者
event.target // 事件的真正发出者
```

- 自定义事件 
  - new Event('eventName') 
  - abutton.addEventListener('',function(){})
  - abuton.dispatchEvent(aevent)

```JS
var eve = new Event('aeventName')
adiv.addEventListener('aeventName',function(){
    console.log('test cuntomerEvent')
})
adiv.dispatchEvent(eve)

```

> HTTP协议类 特点：简单快速|灵活|无连接|无状态

- 报文的组成部分 (请求行 请求头 空行 请求体) | (状态行 相应头 空行 响应体)
- HTTP方法 ： GET获取资源/POST传输资源/PUT更新资源/DELETE删除资源/HEAD获得报文首部 
- GET/POST的区别
 - `回退` get返回不刷新界面 / post会重新请求
 - `URL收藏` get可以被收藏 / post不可以
 - `主动缓存` get可以被缓存 / post要主动手动设置缓存
 - `编码` get 只支持URL编码 / post支持多种
 - `浏览记录参数` get完整保留 / post参数不会被保留
 - `长度限制` get参数长度是限制的 / post没有限制
 -  `参数数据类型` get只接受ASCII字符 /  post无限制
 -  `安全性`  get不安全参数暴露 不能传递敏感信息
 -  `参数位置` get参数在URL / post在body里
- HTTP状态码
 - 1XX：指示信息 - 表示请求已接收，继续处理
 - 2XX：成功 - 表示请求已被成功接收
 - 3XX：重定向 - 要完成请求必须进行更近一步的操作
 - 4XX：客户端错误 - 请求右语法错误或请求无法实现
 - 5XX：服务器错误 - 服务器未能实现合法的请求

- 持久链接 Keep-Alive。
 - HTTP协议采用请求-应答模式，普通模式每个应答 客户端和服务器都要新建一个链接，完成之后立即断开链接
 - 实用Keep-Alive模式时 客户端-服务端的连接持续有效，当有对服务器其他请求，避免新建或重新建立连接
- 管线化
 - 管线化机制是通过持久化连接完成，仅Http 1.1 支持
 - 只有GET/HEAD请求可以进行管线化，POST有所限制
 - 初次建立连接不启动管线机制，因为服务器不一定支持http1.1的协议
 - 管线化不影响应到来的顺序，请求1，请求2，请求3，响应1，响应2，响应3
 - Http1.1 要求服务器支持管线化，不是要求服务器端对相应进行管线化的处理，只是要求 管线化的请求 不处理失败。就是支持处理管线化的请求，不要求对相应消息管线化
 - 开启管线化可能并不会带来大幅度的性能提升，而且很多服务器和代理程序对管线化支持并不好，因此Chrome/Firefox 默认不开启管线化支持


> 原型链


- 原型 构造函数 实例 原型链 的关系
 
![屏幕快照 2018-12-02 下午10.36.52](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-12-02%20%E4%B8%8B%E5%8D%8810.36.52.png)

- instanceof 的原理
![屏幕快照 2018-12-02 下午10.40.31](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-12-02%20%E4%B8%8B%E5%8D%8810.40.31.png)

- new运算符原理
![屏幕快照 2018-12-02 下午10.41.29](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-12-02%20%E4%B8%8B%E5%8D%8810.41.29.png)

- 代码类似如下
![屏幕快照 2018-11-28 上午6.42.28](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-28%20%E4%B8%8A%E5%8D%886.42.28.png)


>  类的声明-实例 | 类的继承(如何实现，继承的几种方式)

- 借助构造函数实现继承
  
    ```Swift
      function Parent1(){
        this.name = 'parent1'
      }
      Parent1.prototype.say = function () {
        console.log('test say')
      }
      
      function Child1(){
        Parent1.call(this);  // apply
        this.type = 'child1'
      }
      问题：
      只继承了父类的属性，没有继承父类的原型属性和方法
    ```

- 2:借助原型链实现继承

    ```JS
    function Parent2(){
        this.name = 'parent2'
    }
    function Child2(){
        this.type = 'child2'
    }
    Child2.prototype = Parent2.prototype
    缺点：继承了原型，但是实例属性没有继承
```
- 3:(1/2)组合方式

    ```JS 
    function Parent3(){
        this.name = 'parent3'
    }
    function Child3(){
        Parent3.call(this)
        this.type = 'child3'
    } 
    Child3.prototype = Parent3.prototype
    构造器是父类的构造器
    ```
- 4组合方式优化：
   ```JS
    function Parent4(){
        this.name = 'parent4'
    }
    function Child4(){
        Parent3.call(this)
        this.type = 'child4'
    } 
    Child4.prototype = Object.create(Parent4.prototype)
    Child4.prototype.constructor = Child4
   ```

> 同源策略及限制

- 前后端如何通信
  - 同源策略限制从一个源加载的文档或脚本如何与另一个源的资源进行交互；是用于隔离潜在恶意文件中国呢的关键的安全机制
  - Cookie LocalStorage IndexDB无法读取；DOM无法获得；AJAX请求不能发送 
  - 通过：Ajax;WebScoket;CORS; 
- 如何创建Ajax
  - XMLHttpRequest 对象的工作流程
  - 兼容性处理
  - 事件的触发条件
  - 事件的触发顺序 
- 跨域通信的几种方式 
  - jsonp
  ![屏幕快照 2018-11-29 上午6.56.42](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%886.56.42.png)
  
  - hash
  ![屏幕快照 2018-11-29 上午6.58.12](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%886.58.12.png)
  - postmessage
  ![屏幕快照 2018-11-29 上午6.58.25](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%886.58.25.png)
  - webScoket
  ![屏幕快照 2018-11-29 上午6.59.16](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%886.59.16.png)
  - CORS
   ![屏幕快照 2018-11-29 上午7.00.19](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%887.00.19.png)

- 安全类
  - CSRF 跨站请求伪造 cross-site-request-forgery 引诱点击
  - XSS 跨域脚本攻击 cross-site-scripting (攻击原理 防御措施) 
  - CSRF的防御措施 Token验证| Referer 验证 | 隐藏令牌
  
- 算法类
  - 排序(快速排序/选择排序/希尔排序)
  - 堆栈/队列/链表
  - 递归
  - 波兰式和逆波兰式


> 渲染机制/运行机制/页面性能/错误监控 

- 渲染机制 DOCTYPE->浏览器渲染过程->重排Reflow->重绘Repaint->布局Layout
  ![屏幕快照 2018-11-29 上午7.06.43](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%887.06.43.png)
  
  ![屏幕快照 2018-11-29 上午7.07.35](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%887.07.35.png)

  ![屏幕快照 2018-11-29 上午7.07.59](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%887.07.59.png)

- JS运行机制 单线程 / 任务队列 / EventLoop
  - 打印A，死循环不会输出B，单线程 编译主文档之后才会走异步队列
  ![屏幕快照 2018-11-29 上午7.09.27](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8A%E5%8D%887.09.27.png)
  
  - 输入4 个 4 
  ![屏幕快照 2018-11-29 下午9.13.57](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8B%E5%8D%889.13.57.png)

- JS异步任务 `setTimeout` 和 `setInterval` | DOM事件 | ES6的Promise   

- 理解哪些语句会放入异步任务队列
- 理解语句放入异步任务队列的时机

> 页面性能类

- 提升性能的 方法有哪些
  - 资源压缩合并 减少HTT请求
  - 非核心资源异步加载|异步加载的方式 | 异步加载的区别
  - 使用CDN
  - 预解析DNS 
- 异步加载的方式： 动态脚本加载|defer| async
  - defer会在HTML解析完成之后才会执行 如果多个按加载的顺序执行
  - async 加载完成之后立即执行 如果是多个执行顺序和加载顺序无关。加载完成时间 看async的资源多少
- 缓存的分类 强缓存|协商缓存
  - 强缓存 (Expiree Cache-Control)
  - 协商缓存(Last-modified if-Moldified-Since Etag if-None-Match)

> 错误监控类(错误的分类|错误的捕获方式|上报错误的基本原理)

- 错误的分类分两种：即时运行错误代码错误 资源加载错误
- 运行错误的捕获方式：`try catch` | `window.onerror`
- 资源加载错误的捕获方式`object.onerror` | `peformance.getEntries()` | `Error`时间捕获
- 跨域JS运行错误的捕获处理? 错误信息`Script error` 处理：1.在script标签中增加crossorigin 2设置JS资源响应头Access-Control-Allow-Origin
- 上报错误的基本原理：采用Ajax通信的方式上报 2采用Image 对象上报
  ![屏幕快照 2018-11-29 下午9.42.51](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-11-29%20%E4%B8%8B%E5%8D%889.42.51.png)

> 其他总结：

- 业务能力 团对协作能力 事务推动能力 待人能力 其他能力  
- https://s-delivery12.mxdcontent.net/d/su5w3hr/r9zka06mscs9olbyjt6p548qdyg2vo0?ab=1&r=https%3A%2F%2Fhpjav.tv%2Fdownload%2F%3Fhost%3Dmixdrop%26vid%3Dd3d37636f6e4a74613553336