---
title: 前端基础1
date: 2018-12-1 08:39:00
categories: 
- 面试   
tags:    
- 面试
---

### HTML/CSS
- 浏览器内核？
  - IE/Trident
  - FireFox / gecko
  - Chrome / webKit->Blink
  - Safari / WebKit
  - Opera / 之前是presto -> Blink
- Doctype? 
 - 在<html>标签之前 告知浏览器使用那种文档
- Quirks 模式是什么？Standards模式区别
 - 如果有条件采用CSS之后更好的模式，如果没有写，兼容之前的布局方式
 - 区别 ：
   ```
    盒模型 / 标准下内容宽高；Quirks下IE的包括padding border
    设置行内元素宽高 / 标准下设置不会生效；quriks 下会设置宽高
    设置百分比的高度 / 标准下高度是内容决定的，如果父元素没有设置百分比高度，字元素设置百分比是无效的；quirks下设置生效
    margin：0 auto / 标准下可以元素居中，quirks下不能居中
   ```
- div+css 布局和table布局有什么区别
  - 改版方便
  - 页面加载快 结构化清晰，页面显示简洁
  - 表现与数据结构分离
  - 易于优化，搜索引擎更友好。
- img alt 和title的区别 strong和em的区别
  - alt 用在显示不出来图片的时候占位文字
  - title 是鼠标悬浮img时的说明文字 IE下当没有设置title会把alt作为title提示 
  - strong 强调 加粗，重要性
  - en 斜体 强调
- 渐进增强/优雅降级
  - Progressive Enhancement针对低版本保证最基本功能，再适配低版本 进行效果交互能用户体验
  - Graceful Degradation 一开始完整功能，再针对低版本浏览器进行兼容
  - 区别： 优雅降级往回看，向低版本兼容。渐进增强向前看，兼容最新的的功能。
- 为什么利用多个域名来存储网站资源会更有效
  - CDN 缓存更方便
  - 突破浏览器并发限制
  - 节约cookie带宽
  - 节约主域名的连接数，优化页面相应速度
  - 防止不必要的安全问题
- 网页标准和标准制定机构重要性的理解
- Cookie SessionStorage LocalStorage 区别
  - SessionStorage session中的数据 这些数据 只有在同一个会话中的页面才能访问，并当会话结束随之销毁，会话级别的存储。
  - LocalStorage 持久化的本地存储 除非主动删除数据，否则永远不会过期 
  - Cookie 大小受限制，并且每次请求新页面Cookie都会被发送过去，这样无形中浪费带宽，还需要制定作用域，不可以跨域。
  - WebStorage 是作为本地存储用的，有API setItem getItem removeItem clear 等。
  - Cookie 作用是与服务器进行交互，作为HTTP规范的一部分存在。
- src 和 href 的区别
  - `src source <script>` 中指向的资源替换当前元素，会加载编译资源之后再向下进行
  - href 网络资源位置，和<link> 配合使用，指向的一个地址，会并行加载，编译当前文档之后再编辑指向的资源位置
- 网页制作的图片格式 
  - PNG-8/PNG-24/JPEG/GIF/SVG
  - Webp 谷歌的图片格式，是JPEG的60%，节省空间和网络资源 
- 微格式？
  - 是一种让机器可读的语义话词汇的集合，是结构化数据的开放标准，是特殊应用而制定的特殊格式。
  - 优点：将只能数据添加到网页上，让网站内容再搜索引擎结果界面可以显示额外的提示， 

<hr>   

- 从用户刷新网页开始，一次JS请求一般情况那些缓存？
  - DNS缓存 CDN缓存 浏览器缓存 服务器缓存
- 大型电商网站大量的图片，加载很慢，有哪些方法优化？
  - 能用font字体替代一些icon图片
  - 使用精灵图 取代小而多的一类图片
  - 图片懒加载，先加载显露出来的，上拉加载的时候再加载
  - 如果有幻灯片，只加载第一张和后一张，点击之后再加载后面的
  - CSS图片，使用CSSsprite SVGsprite Iconfont Base64等技术
  - 如果图片过大，使用特殊编码压缩图片
  - 有限加载缩略图，再加载高清图片
  - 所需小图，优先服务器压缩后的小图。
- HTML结构的语义化
  - 丢掉CSS样式后也能显示页面结构 有默认的CSS
  - 搜索引擎注重语义标记 
  - W3C 有标准，减少差异化东西，方便开发和维护，提高开发效率，实现模块开发
- 做好SEO考虑？
  - 合理标签的使用
  - Meta标签优化，title Description Keywords Author Category Language
- DOM 设置它的CSS样式
  - 内部样式/内联样式/外部样式  | 标签内部/`<style>`标签内 / 引入的外部样式<link> 

- CSS哪些选择器
  - 派生选择器(标签选择器) 权重1
  - id选择器      ID权重100
  - 类属性选择器   class权重10
  - 属性选择器  ::hover
  - 后代选择器 div .text .span 空格隔开 权重相加(1+10+10) 
  - 群组选择器 p,div,#a{} 或的关系，是多个目标一起设置
- 使一个元素不显示？ CSS里可以用哪些属性定义
  - display:none
  - visibility:hidden
  - 这只宽高为0 ; z-index:-100 ; 透明度设置为0 
- 超链接访问过后hover样式就不出现了，问题？ 如何让解决？
  - LVHA(link;visted;hover;active)
- 什么是CSS Hack 针对不同的浏览器写不能的CSS
    ```js
    _background-color:white; /*ie6*/
    +background-color:white; /*ie7*/
    background-color:white\9;/*ie9*/
    background-color:white; /*剩下的就是IE8 */
    ```

<hr>     

- rgba() 和opacity 的透明效果有什么不同？ | 元素内的所有的内容的透明度
- CSS让文字在垂直和水平方向上的重叠的两个属性是什么？
   - 垂直方向line-height
   - 水平方向letter-spacing 
   - letter-spacting 可以消除 inline-block的换行符空格间隙问题 
- 垂直居中一个浮动元素
 ```CSS
    /* 垂直居中一个浮动元素 方法一:已知元素的高宽 */
	.div1{
	  position: absolute;
	  width: 100px;
	  height: 100px;
	
	  left: 50%;
	  top: 50%;
	  margin-left: -50px;
	  margin-top: -50px;
	}
	 /* 垂直居中一个浮动元素 方法二:未知元素的高宽  */
	.div2{
	  position: absolute; 
	  top: 0px;
	  bottom: 0px;
	  left: 0px;
	  bottom: 0px; 
	}
	 /* 垂直居中一个<img>? */
	.imageContainer {
	    display: table-cell;
	    text-align: center;
	    vertical-align: middle;
	}
 ```
- px 和 em的区别
  - px 是固定值，em值不是固定的，并且会继承父级元素的大小
  - 浏览器的默认字体是16px = 1em . 12px = 0.75em 
- 描述一个reset的CSS文件如何使用？ normalize.css? 不同之处？
  - 重置样式，恢复默认样式 不同的浏览器有不同的默认样式，先进行初始化统一样式
  - normalize.css 没有充值所有的样式，仅提供了一套合理的默认样式。
- Sass Less 是什么？ 为什么使用？
  - 是CSS预处理 是CSS的一种抽象 是一种特殊的语法语言编译成CSS
  - less是一种动态样式 变量继承运算函数等。
  - 结构清晰，便于扩展; 可以封装对浏览器差异的重复处理; 轻松实现多继承; 完全兼容CSS代码向下兼容 
- dispaly:none 和 visibility:hidden的区别是什么？
  - display 隐藏空间不占位置
  - visibility 隐藏，保留空间位置 
- CSS的<link> 和@import 的区别
  - link 是html标签;import 是CSS提供
  - 页面加载时候，link 会异步同时加载，@import 引入的CSS会在页面加载完成才引入CSS
  - @import只有在IE5之上才会被识别，link不存在浏览器兼容性问题
  - Link 优先级权重大于@import
- 盒子模型 content /padding/border/margin
- 为什么初始化样式？
  - 由于浏览器兼容问题，不同的浏览器对标签默认样式不同，会造成不同浏览器之间的差异化显示
  - 但是初始化CSS会对搜索引擎优化造成小影响 
- BFC是什么？(块级格式化上下文)
  - 一个创建了新的BFC盒子是独立布局的，盒子内元素的布局不会影响盒子外面的元素，在同一个BFC的两个相邻的盒子在垂直方向发生margin 重叠的问题
  - BFC是值浏览器中创建了一个独立的渲染区域，该区域所有的元素布局不会影响到区域外元素的布局，这个渲染区域只对块级元素起作用 

<hr>   

- IE的双边距bug，解决：加入dispaly:inline
- html常见的兼容性问题 
  - 双边距问题 使用dispaly
  - 3像素问题 display:inline -3px
  - 超链接hover点击失效 LVHA 
  - IE z-index 问题 父级 display:relative
  - PNG透明 使用JS修改
  - Min-height最小高度 !important
  - select 在ie6下遮盖 使用iframe
  - 为什么没有办法定义1px的宽度问题 (IE6默认行高造成的， over:hidden;zoom:0.08;line-height:1px)
  - IE5-8 不支持opacity 
    ```CSS 
    .opacity{
    opacity: 0.4;
    filter: alpha(opacity = 60); /*IE5-7*/
    -ms-filter: "progid:DXImageTransform.Microsoft.Alpha(Opacity=60)"; /*IE8*/ 
    }
    ```
   
  - IE6 不支持PNG透明背景 IE6 下使用Gif 图片 
- 浏览器的内核分别是什么，经常遇到的浏览器兼容性哪些？原因，解决方法？常用hack技巧
  - PNG 24图片显示出现背景，做成PNG8
  - 个浏览器不同的margin padding 加全局的*{padding,magging:0}
  - IE6双边距的问题
- display的值和各自的作用，position的值；relative absolute 定位原点是什么
  - block/inline-block/grid/table/table-cell
  - absolute/relative/fixed/static/inherit
  - inherit 规定从父元素继承position属性的值
- absolute的containing block 计算方式跟正常流有什么区别
 - 若此元素为inline元素 则containing block 为能都包含这个元素生成的第一个和最后一个inline box 的padding bxo
- position 和 display/ margin collapse /overflow / float 这些特性相互叠加会怎样？

<hr>   

### JS基础
- typeof 返回值是？
  - Object/number/function/boolen/undefine/string 
- 举例3种强制转换 2种隐式转换
  - 强制转换 perseInt Number() parseFloat 
  - 隐式转换 == ; 
  ```js
  1 == '1' //true
  null == undefine // true
  ```
- splite() 和 join() 的区别 | 字符串分割为数组 数组合并为字符串
- pop() push() unshift() shift() | 尾部添加 微不删除 头部添加 头部删除
- 事件绑定和普通事件的区别？
  - 事件绑定 是把事件注册到具体的元素上；普通事件指的是可以用来注册的事件 
  - `div1.onclick`如果给同一个元素绑定了两次或者多次相同的类型的事件,之前绑定的事件会被覆盖;不支持DOM事件流
  - IE9之后 `addEventListener` 绑定了多次，所有的都会触发 ；支持DOM事件流 ；绑定的函数名参数不带on
  - IE9 之前是 `attachEvent/detachEvent` 这种方式只支持事件冒泡不支持事件捕获
- IE和DOM 事件流的区别
  - 执行顺序不一样/参数不一样/事件加不加on/this指向问题
  - IE9之前 attachEvent('onclick',function(){})
  - IE9之后 addEventListener('click',function(){})
- IE和标准下有哪些兼容性写法
```js
var ev = ev || window.event
document.documentElement.clienWidth || document.body.clientWidth
var target = ev.srcElement || ev.target
```
  
<hr> 

- call 和 apply 的区别
  - 都是用了一个本不属于一个对象的方法，让这个对象去执行
  - toString.call([],1,2,3)
  - toString.apply([],[1,2,3])
  - Object.call(this,obj1,obj2,obj3)
  - Object.apply(this,arguments)  
  - call 参数传分散可以多个，apply 传一个参数的集合
- B继承A的方法
  - 构造函数继承;原型链继承;以上两种方式的组合
  

- 事件委托是什么？
  - 复合W3C标准的事件绑定，利用事件冒泡的原理，让自己所触发的事件，让他的父元素代替执行，delegate 
- 闭包是什么，有什么特性，对页面有什么影响
  - 闭包就是能够读取其他函数内部变量的函数，(匿名函数就是闭包?)
  - 缺点：滥用闭包会引起内存泄漏，因为闭包引入的外部的变量都永远不会被释放，所有应该再必要的时候，释放这个闭包函数
- 如何阻止事件冒泡和默认事件
 - eve.stopPropagation || event.cancelBubble = true(IE9之前)
 - 阻止默认事件：在点击事件内return false || eve.preventDefault
- 添加 删除 替换 插入某个节点的方法
  - eleme.appendChild(). //追加
  - eleme.removeChild()。// 删除
  - eleme.replaceChild() // 替换
  - eleme.insertBefore() // 在之前插入 原声JS不提供insertAfter()
- javascript的本地对象，内置对象 宿主对象
  - 本地对象 Array Obj regep 等可以使用 new 实例化
  - 内置对象为gload Math等不可以实例化的
  - 宿主为浏览器自带的document window 等 
- document load 和 document ready 的区别
  - document.onload 是结构样式加载完成之后才执行
  - window.onload 是结构样式加载之后，还要执行完所有的样式 图片等资源文件全部加载完之后才会调用 window.onload 
- '==' 和 '===' 的区别
  - `==` 会隐式转换 
  - `===` 会先判断左右两边的数据类型 如果数据类型不一致直接return false ，之后才进行值的比较 
- javascript的同源策略
   - 同一源:主机名 协议 端口号的组合。 
   - 麻烦：Ajax 不在0:http协议的默认端口；同域名下请求无法实现
   - 可以通过jsonp 来解决
- 编写一个数组去重的方法
   - for循环判断
   - 利用set去重特性 

<hr> 

- JS是一门什么样的语言，有哪些特点？
   - 面向对象/动态语言/ 运行环境在浏览器中运行 
-  JS的数据类型？
  - 基本数据类型:String|Boolen|Number|undefine|Null|Object
  - 引用数据类型:Array|Date|Function|RegExp
  - 如何判断数据类型
    ```
    1判断是否有数组的性质。splice() ；不能确定保证
    2instanceof 在某些低版本中不适用
    3isArray() 保证兼容性是最好的方法
    toString.call(18) // [object Number]
    toString.call('') // [object String]
    toString.call(/[0-9][10]/) // [object RegExp]
      
    if(typeof Array.isArray === 'undefine'){
    	Array.isArray = function(agr) {
    	  return Object.prototype.toString.call(arg) === '[object Array]'
    	}
    }   
    ```
    
- 希望获取页面所有的checkbox怎么做

```js
var domlist = document.getElementsByTagName('input')
var checkArr = []
var len = domlist.length
while效率会比for循环更高？
while(len--){
	if(domlict[len].type === 'checkbox'){
		checkArr.push(domlict[len])
	}
}
```

- 设置一个ID为‘ttt’ 的div 内容为'xxxxxx',背景色为‘#234’

```
var divDom = document.getElementById('ttt')
divDom.innerHtml = 'xxxxxxx'
divDom.style.color = '#234'
```

- 点击一个DOM的时候，希望执行一个函数，如何做？
   - 1.直接在DOM里绑定事件 `<div onclik='test()' ></div>` 
  - 2.在JS里面绑定 `divDom.onclick = test`
  - 3.通过事件添加绑定`addEventListener('click',test)`
- JS的事件流模型
  - 事件冒泡 内而外
  - 目标阶段
   - 事件捕捉 外向里
- `undefined` 会在以下三种情况下产生
  - 变量定义了还没有被复制
  - 想要获取一个对象不存在属性和方法
   - 一个数组中没有被赋值的元素  
   - typeof null 返回的是Object
- 类型转换的判断相等

```
undefined == null // true
1 == true         // true
0 == false        // true
0 == ''           // true
NaN == Nan        // false
[] ==  false      // true
[] != ![]         // true
对于0 空字符串判断 建议用 === 

var foo = '11' + 2 - '1'
console.log(foo)
console.log(typeof foo)

112 -1 = 111   类型是Number
```

- 引用类型指针拷贝 一个值修改，其他引用的值都做改变
- 已知有字符串 foo=”get-element-by-id”,写一个 function 将其转化成驼峰表示法” getElementById”。 | splice('-') ;charAt(0).toUpperCase()
- 输出今天的日期 以YYYY-MM-DD的方式

```js
var d = new Date();
// 获取年，getFullYear()返回 4 位的数字
var year = d.getFullYear();
// 获取月，月份比较特殊，0 是 1 月，11 是 12 月
var month = d.getMonth() + 1;
// 变成两位
month = month < 10 ? '0' + month : month;
// 获取日
var day = d.getDate();
day = day < 10 ? '0' + day : day;
alert(year + '-' + month + '-' + day);
```
- 将字符串”<tr><td>{$id}</td><td>{$name}</td></tr>”中的{$id}替换 成 10，{$name}替换成 Tony (使用正则表达式)

```js
 "<tr><td>{$id}</td><td>{$id}_{$name}</td></tr>".replace(/{\$id}/g, '10').replace(/{\$name}/g, 'Tony');
```

<hr> 

- `foo = foo || bar` 是什么意思？ 短路表达式 swift 给默认值

- 变量声明提升 > 函数声明与变量声明会被 JavaScript 引擎隐式地提升到当前作用域的顶部，但是只提升名 称不会提升赋值部分。

```
var foo = 1;
function(){
    console.log(foo);
    var foo = 2;
    console.log(foo);
}
// 输出 undefine 和 2 代码相当于:
var foo = 1;
function(){
  var foo;
  console.log(foo); //undefined foo = 2;
  console.log(foo); // 2;
}
```
- JS 实现随机选取10-100 的数据，存到一个数组，并排序

```
// 用 js 实现随机选取 10–100 之间的 10 个数字，存入一个数组，并排序
function random(start,end) {
    var ichose = end - start + 1
    return Math.floor(Math.random() * ichose + start)
}
var iArry = []
for (let i = 0; i  < 10; i++) {
     var tem1 = random(10,100)
     iArry.push(tem1)
}
iArry.sort()
```
- 把两个数组合并，并删除第二个元素。

```
// 把两个数组合并，并删除第二个元素。
var arr1 = [1,2,3,4,5]
var arr2 = [1,2,3,4,5]
var arr3 = arr1.concat(arr2) // 合并之后返回一个新值
arr3.splice(1,1) // 在原值的基础上做操作
```

- 怎样添加、移除、移动、复制、创建和查找节点(原生JS)
  - 创建新节点 creatDocumentFragement | creatElement | creatTextNode
  - 添加移除替换插入 appendChild() removeChild() replaceChild() inserBefor()
  - 查找 getElementsByTagName() | getElementByName | getElementById()
- 从网址‘http://item.taobao.com/item.htm?a=1&b=2&c=&d=xxx&e’取出参数返回一个json结构

```js
   var urls = 'http://item.taobao.com/item.htm?a=1&b=2&c=&d=xxx&e'
    var urlStr = urls.splice('?')[0]
    var mapS = urls.splice('?')[1].splice('&') // 'a=1','b=2','c=','d=xxx','e='
    var result = []
    for (let i = 0; i < mapS.length; i++) {
        const aelement = array[i];
        var akey = aelement.splice('=')[0]
        var avalue =  aelement.splice('=')[1]
        var tempEle = {
            akey:avalue
        }
        result.push(tempEle)
    }
    return result;
```
- 正则表达式构造函数 `var reg = new RegExp('xxx')` 与字面量`var reg = //` 有什么不同。匹配邮箱的正则表达式？
  - 当适用RegExp() 构造函数的时候，不仅需要转义引号('\'表示) 而且是需要双反斜杠‘\\’使用正则表达式字面亮效率更高
   
  ```js
  var regMail = /^[a-zA-Z0-9_-]+@([a-zA-Z0-9_-])+((.[a-zA-Z0-9_-]{2,3}){1,2})$/
  ```

<hr> 

- js事件处理器在线程空闲之前不会运行？如何让让下面代码输出1，2，3

```js
for (let i = 1; i <= 3; i++) {
	 setTimeout(() => {
	     console.log(i)
	 }, 1000);
}
// 加入异步队列是遍历的时候，执行异步队列的时候，是for循环结束之后再执行setTimeout `输出 3 3 3` 
// 如果要输出 1 2 3 需要修改成立即执行函数
for (let i = 1; i <= 3; i++) {
    //  setTimeout(() => {
    //      console.log(i)
    //  }, 1000);

     setTimeout((function (a) {
         console.log(a)
     })(i),0);
}
```
- 写一个函数，清除字符串前后的空格 `trim()` 

```js
function trimString(){
    if (!String.prototype.trim) {
        String.prototype.trim = function (){
            return this.replace(/^\s+/,'').replace(/\s+$/,'')
        }
        //\s 匹配空白字符:回车、换行、制表符 tab 空格
    }
}
var testfunc = '\t  djhfg djkf d '
console.log(testfunc.trim())
```

- js中的callee 和caller的区别 斐波那契数列 生兔子
  - caller 返回了一个函数的调用，该函数调用了当前函数
  - calle 是返回正在被执行的function 函数，也就是指定的function 对象的正文 
  
  ```
  	// caller calee 的区别
    function test3(){
         //典型的斐波那契数列
        var result=[];
        function fn(n){
            if(n==1){ 
                return 1;
            }else if(n==2){
                return 1;
            }else{
                if(result[n]){
                    return result[n];
                }else{
                    //argument.callee()表示 fn() 
                    result[n]=arguments.callee(n-1)+arguments.callee(n-2)
                    return result[n];
                } 
            }
        }
    }
  ```
- JS的一个 `++a`和`a++`

```
 function test4(){
    var a=10, b=20 , c=30;
    ++a;  // a:11
    a++;  // a:12
    e=++a+(++b)+(c++)+a++;
    // a:13 + 21 + 30 + 13 = 77
    // 结束之后 a:14
    alert(e);
}
```
- 写一个函数，返回今天的日期

```
 function test5(){
    var d, s="今天日期是:";
    d = new Date();
    s += d.getMonth() + "/"; //(month:0-11 +1?)
    s += d.getDate() + "/"; 
    s += d.getFullYear(); 
    return s;
}
```
- 数组`reverse()`运用 reverse 方法颠倒数组中元素的位置，并返回该数组的引用

```
function test6(){
    var arr1 = [1,3,5] // 0,1,2
    arr1[4]= 'z'        // arr1: [1,3,5,undefine,'z']
    var arr2 = arr1.reverse() // arr2:['z',undefine,5,3,1]  arr1:['z',undefine,5,3,1] 
    var arr3 = arr1.concat(arr2) 
    console.log(arr3)  // arr3 ['z',,5,3,1,'z',,5,3,1]
}
```

- 补充按钮事件的函数，确认用户是否退出当前页面，确认之后关闭窗口：

```Html
<input type="button" value="关闭窗口" onclick="closeWin()" />

<script type="text/javascript">
function closeWin(){
	if(confirm("确认要退出吗")){
		window.close()
	}
}
</script>
```

<hr> 

- 写出简单描述 html 标签(不带属性的开始标签和结束标签)的正则表达式 / 并将以下字符串中的 html 标签去除掉

```js
var str = “<div>这里是 div<p>里面的段落</p></div>”;
var reg = /<\/?\w+\/?>/gi
str.replace(reg,'');
```

- 根据下拉列表的选项变化，更新图片的显示

```html
<body>
	<img id="pic" src="img.jpg" width="200" height="200">
	<select id='sel'>
		<option value="img1">xxxx</option>
		<option value="img2">xxxx</option>
		<option value="img3">xxx</option>
		<option value="img4">xxx</option>
	</select>
<body/>
<script>
	function showImg(oSel){
		var str = oSle.value
		document.getElementById("pic").src = str + '.jpg'
	}
</script>
```

- BOM 常用的4个对象 并列举window对象的常用方法至少5个？
  - window document location screen history navigator 
  - Alert() confirm() prompt() open() close()
- JS 如何实现继承
  - 原型链继承 借用构造函数继承 组合继承 寄生式继承 寄生组合继承 
- JS对象创建的几种方式
  - 工厂模式 构造函数模式 原型模式 混合构造函数原型模式 动态原型方式 

- `iframe`的优缺点
  - 优点：解决加载缓慢的第三方内容图标和广告等的加载问题 Security sandBox 并行加载脚本
  - 缺点：iframe会阻塞主页面的unload事件 | 即时内容为空，加载也需要时间 | 没有语义
- 

- Cookie 的弊端 
  - 长度限制 每个doming 最多20条cookie ；每个cookie 长度不能超过4K
  - 安全性 有可能被拦截，原样转发cookie 就可以达到目的
  - 有些状态不可能保留在客户端，需要计算的属性存储在服务器端
- JS延迟加载的方式有哪些
  - defer/async 区别？
  - 动态加载DOM方式(创建script，插入到DOM中，加载完毕后callBack)
  - 按需异步加载JS 
- 哪些操作会造成内存泄漏
  - 内存泄漏是对象释放后，内存地址还是占用着
  - 垃圾回收机制，引用计数为0的时候， 
















