---
title: 前端基础2
date: 2018-12-1 09:39:00
categories: 
- 面试   
tags:    
- 面试
---


### js

- 1.JS的typeof 会返回什么数据类型 -> (object| number|function|boolen|undefind)
- 判断一个字符串中出现的次数最多的字符，统计这个次数
```js
test1(){
    var str = 'asdfssaaasasasasaa'; var json = {};
    for (var i = 0; i < str.length; i++) {
        if(!json[str.charAt(i)]){
            json[str.charAt(i)] = 1;
        }else{
            json[str.charAt(i)]++;
        } 
    };
    var iMax = 0;
    var iIndex = '';
    for(var i in json){
        if(json[i]>iMax){
            iMax = json[i];
            iIndex = i;
        } 
    }
    alert('出现次数最多的是:'+iIndex+'出现'+iMax+'次');
}
```
- 写一个获取非行间样式的函数

```JS
getStyle(obj,attr,value) {
    if(!value) {
        if(obj.currentStyle) { //ie
            return obj.currentStyle(attr); 
        }else{  //标准浏览器
            obj.getComputedStyle(attr,false);
        }
    }else {
        obj.style[attr] = value;
    }
}
```
- 闭包是什么，有什么特性，对页面有什么影响
  - 闭包是能读取其他函数内部变量的函数
  - [会延长函数变量的声明周期](http://blog.csdn.net/gaoshanwudi/article/details/7355794 ) 
- JSONP 的原理 为什么不是真正的Ajax
  - jsonp 只是动态创建script标签，回调函数
  - Ajax 是页面无刷新请求数据操作 
- JS的本地对象，内置对象 宿主对象
  - 本地对象可以new实例化的 array obj regexp
  - 内置对象 不可以实例化 的，gload math 等
  - 宿主对象 BOM对象 document window等
- Window.location.search 返回什么？(返回问好后面的，?number1&page=2&id=2111)
- Window.location.hash返回的是什么？(#后面的锚点`http://www.sina.com/getage?#age` 中的`#age`)
- 阻止冒泡函数 兼容W3C 和IE
```js
stopPropagation(e) {
    e = e || window.event;
    if(e.stopPropagation) { //W3C阻止冒泡方法 
        e.stopPropagation();
    } else {
        e.cancelBubble = true; //IE阻止冒泡方法
    } 
}
```
- 对象和函数的log

```JS
unction  f1(){
    var  tmp  =  1;
    this.x = 3;
    console.log(tmp);      //A
    console.log(this.x);   //B
}
var  obj  =  new  f1();  //1
console.log(obj.x)          //2
console.log(f1());     //3
    
// 1 构造函数，内部的this 就是f1 ,log:1,3
// 2 创建的实例：log:3
// 3. 简单的一个函数：this是window，JS特性是向外层去找，所以log: 1 3 undefined
```
- 函数的作用域问题：

```JS
function changeObjectProperty (o) {
        o.siteUrl = "http://www.csser.com/"; 
        o = new Object();
        o.siteUrl = "http://www.popcg.com/";
}
var CSSer = new Object();
changeObjectProperty(CSSer);
console.log(CSSer.siteUrl); //

/*
如果 CSSer 参数是按引用传递的，那么结果应该是 "http://www.popcg.com/"，但实际结果却仍是"http://www.csser.com/"。
事实是这 样的:在函数内部修改了引用类型值的参数，该参数值的原始引用保持不变。我们可 以把参数想象成局部变量，当参数被重写时，这个变量引用的就是一个局部变量，局 部变量的生存期仅限于函数执行的过程中，函数执行完毕，局部变量即被销毁以释放 内存。
(补充:内部环境可以通过作用域链访问所有的外部环境中的变量对象，但 外部环境无法访问内部环境。每个环境都可以向上搜索作用域链，以查询变量和函数 名，反之向下则不能。)
*/
```
- JS 加减运算 
  - `alert('5'+3)`  数字和字符串加 转换为字符串格式 
  - alert('5'-3)   字符串和数字减 转换为Number类型
- 为什不能定义1PX 的div 容器
  - IE6这个问题是默认行高造成的，解决：`overflow:hidden`  `zoom:0.08` `line-height:1px`
- 闭包函数运行log
```JS
function  foo(){
    foo.a = function(){
        alert(1)
    };
    this.a = function(){
        alert(2)
    };
    a = function(){
        alert(3)
    };
    var a = function(){
        alert(4)
    };
};
foo.prototype.a = function(){
    alert(5)
}; 
foo.a = function(){
    alert(6)
};
foo.a(); //6
var obj = new foo();
obj.a(); //2
foo.a(); //1
```
- 匹配输入的字符：第一个必须是字母或下划线开头，后面的是字母数字或者下划线构成，长度5-20 `/^[a-zA-Z_][a-zA-Z0-9_]{4,19}/`
-  html添加事件的几种方法 `onclick` `attachEvent` `addEventListener`
-  BOM的对象？
  - `Window` 是JS的最顶层 其他BOM对象都是Window的属性
  - `doucument` 文档对象
  - `location` 浏览器的当前URL 
  - `navigation` 浏览器本身信息
  - `screen` 客户端屏幕信息
  - `history` 浏览器访问历史信息 
- JS中的简单继承 `Call`方法
```
function textCallAction() {
    function Parent(name, money){
        this.name  =  name;
        this.money  =  money;
        this.info  =  function(){
            console.log('姓名: '+this.name+' 钱: '+ this.money);
        } 
    }
   
    //定义孩子类
    function Children(name){
        Parent.call(this, name); //继承 姓名属性，不要钱。 
        this.info = function(){
            console.log('姓名: '+this.name);
        } 
    }
    //实例化类
    var per = new Parent('parent', 800000000000);
    var chi = new Children('child');
    per.info();  // 查询自己有方法
    chi.info();  // 查询自己有方法，如果没有向父类查询
}
```
- `bind()` `live()` `delegate()` 的区别？
  - `bind` 绑定事件，对新添加的事件不起作用，方法用于将一个处理成语附加到每个匹配事件上并返回Jquery 对象
  - `live` 方法将一个时间处理程序附加到与当前选择器匹配到所有的元素的制定事件上并返回JQuery对象
  - `delegate` 放大基于一组特定的根元素将处理程序附加到匹配选择器的所有元素的一个或者多个事件上
- typeof [1,2] 返回的object | 返回的类型有 boolen string number object function undefined
- Link 和import的区别
  - 用途：Link是Html标签  除了加载CSS 外，还可以定义RSS的其他事物，@import 属于CSS范畴 只能加载CSS
  - 载入时机：Link引用CSS时，在页面载入的时候加载，@import 网页完全载入之后加载
  - 兼容性问题：Link时html标签，无兼容性问题 @import时CSS2.1提出来的，低版本无法兼容
  - 改变样式：Link支持用JS控制DOM去改变样式 @import不支持
- Window.onload 和Window.ready的区别？
  - Load需要图片和包含的文件都在加进来之后执行
  - ready是不包含图片和非文字的 文档结构准备好就执行 DOM结构绘制完成之后就执行
- 如何优化代码
  - 代码重用
  - 避免使用全局变量
  - 拆分函数 -> 避免函数过于臃肿单一职责
  - 适当的注释 尤其是复杂的业务逻辑和计算逻辑 应写出业务逻辑的具体过程
  - 内存管理，闭包的变量的释放  
- 文本域当按下`enter` 键时，不换行，而是换成`{{enter}}`
```JS
function replaceTextEnterKey(){
    var dom = document.getElementsByTagName('textarea')
    dom.onkeyup = function (e){
        e.preventDefault()        //为了阻止 enter 键的默认换行效果
        if(e.keycode == 'enter键码'){
            dom.value+="{{enter}}";
        }
    }
}
```
- 用原声的JS实现Jquer的Post/get 请求 以及跨域问题
```JS
占位置：
POST：
GET：
跨域配置
```
- web 前端性能优化 优化思路？
  - 网络资源 ：设置缓存 减少Http请求 
  - 本地资源：多个小图配置程精灵图，
  - 加载进度 JS 循环引用 重复代码合并抽取 没用的图片定期删除 减小包体积
- reayonly 与disable的区别
  - readonly 只针对inputtext / passwodd 和textarea 有效
  - 而disable 对于所有的表单元素都有效，当表单元素使用了disable之后，当把表单提交的时候，元素值不会传递出去
  - readonly 会将值传递出去
- 尽可能详尽的解释Ajax的工作原理
  - Ajax原理通过XMLHttpRequest对象来向服务器发异步请求 ，从服务器获得数据，然后通过JS来操作DOM来更新界面，
  - XMLHttpRequest时Ajax的核心机制，是IE5首先引入的，支持异步请求的技术， 
- JS同源策略: `域名 协议 端口` 相同
- 如何实现设计中用了非标准的字体?
- HTTP 协议中GET 金和POST有什么区别，分别使用什么场景 使用场景：
  - get 传送的数据长度有限制，post没有
  - get 通过url 传递 在浏览器地址栏可见，post在报文中传递
  - post一般用于表单提交
  - get一般用于简单的数据查询，严格要求不那么高的场景
- HTTP状态码 【200 302 304 403 404 500】分别表示什么
  - 200请求成功
  - 302临时重定向 客户端应当继续原有的地址发送以后的请求，只有在cache-control 或Expirse中进行了指定的情况下这个相应才是可缓存的
  - 304如果客户端 发送了一个带条件的GET请求并且被允许，而内容没有改变，304响应禁止包含消息体 因此消息头后以第一个空行结尾
  - 403 服务器拒绝执行
  - 404 请求失败，请求的资源未在服务器上发现
  - 500 服务器遇到了一个未曾预料的状况，导致无法完成对请求的处理，一般出现在服务器端代码出现错误

- HTTP协议中，header信息里面 -> 怎么控制页面失效时间？ `last-modified` `cache-control` `Expires`
  - `Last-Modified` 文档最后修改的时间 客户可以通过If-Modified-Since请求头提供一个日期，该请求将被视为一个条件GET，只有改动时间迟于指定时间的文档才会返回，否则返回一个304(Not Modified)状态 Last-Modified也可以通过setDateHeader 方法来设置
  - `Expires` 应该在什么时候认为文档过期，从而不再缓存它

- 优化常用的优化WEB页面加载速度的方法(从网络请求 CSS JS 服务器等)
- JS中实现一个map
```JS
function testMap(){
        Array.prototype.map2=function(callback){
            for (var i = 0; i < this.length; i++) {
                this[i]=callback(this[i]);
            } 
        };
        var temq = [{name:'1'},{name:'2'},{name:'3'},{name:'4'}]
        temq.map2(obj=> obj2.name)
        var nameStr = temq.map2(function (amodel) {
            return amodel.name
        })
    }
```
- 如何获取对象A的所有属性(可枚举的，不可枚举的，不包括继承来的属性)
```JS
Object.keys——IE9+
//或者使用 for...in 并过滤出继承的属性 
for(o in obj){
	if(obj.hasOwnproperty(o)){
		//把 o 这个属性放入到一个数组中 }
	}
```
- 三种弹框的单词三种弹框的功能 【alert confirm prompt】
- console.log(8 | 1) -> log:9
- JS数组添加，删除 排序 方法有哪些
```JS
Array.contact() //拼接数组
Array.join()    // 用，拼接 
Array.length    // 数组长度
Array.pop()     //尾部删除并返回数组的最后一个元素
Array.push()    尾部给添加元素
Array.shift()   头部移除
Array.unshift() 头部插入
Array.splice()   删除位置，长度
Array.slice()   返回数组的一部分
Array.reverse() 反转
Array.sort()    排序 函数或箭头函数
Array.toString()    转换为字符串
Array.toLocaleString()  将数组 转换成局部字符串
```
- JS中callee 和 caller的作用区别
  - caller :返回一个函数的引用 该函数调用了当前函数`fn.caller()`
  - callee 返回正在被执行的function 函数 ，也就是指定的function对象的上下文 `arguments.callee` 
- 在JS中什么是伪数组？如何将伪数组转化为数组
  - 伪数组(类数组) 无法调用length，但可以通过for遍历，典型的函数是arguments 还有使用getElementsByTagName,document.childNodes 等返回的Nodeist都是伪数组
- 立即执行函数/闭包
```JS
setImmedFunc(){
    (function test(){
        var a,b=5;
        console.log(typeof a);
        console.log(typeof b);
    })();
    console.log(typeof a);
    console.log(typeof b);
}
// number number undefined number
```
- 运算符之间的操作
```JS 
var a;
var b = a * 0; 
if (b == b) {
    console.log(b * 2 + "2" - 0 + 4);
} else {
    console.log(!b * 2 + "2" - 0 + 4);
}
// 26

---------------------------------------

<script> 
    var a = 1;
</script>
<script>
    var a;
    var b = a * 0;
    if (b == b) {    //b=0
        console.log(b * 2 + "2" - 0 + 4);
    } else {
        console.log(!b * 2 + "2" - 0 + 4);
    }
    //6
</script>
```
![屏幕快照 2018-12-09 上午10.25.38](/images/%E5%B1%8F%E5%B9%95%E5%BF%AB%E7%85%A7%202018-12-09%20%E4%B8%8A%E5%8D%8810.25.38.png?30)

- `btn.addEvenetListener()`

```JS
var btn = document.getElementById('btn'); var handler = {
    id: '_eventHandler',
    exec: function(){
        alert(this.id);
    }
}
btn.addEventListener('click', handler.exec);
```
- 原型链继承

```JS
var obj = {
    proto: {a:1,b:2}
}; 
function F(){};
F.prototype = obj.proto;
var f = new F();
    
obj.proto.c = 3;
obj.proto = {a:-1, b:-2};
alert(f.a);//1
alert(f.c);//3

delete F.prototype['a'];
alert(f.a);//undefined
alert(obj.proto.a);//-1

添加属性会继承，父影响子，子不影响父
```
- 写出函数DateDemo()
```JS
 function DateDemo(){
    var d, s="今天日期是:"; d = new Date();
    s += (d.getMonth() + 1) + "/"; s += d.getDate() + "/"; s += d.getFullYear();
    return s;
}
console.log(DateDemo())
```
### HTML5 CSS3

### 算法
- 农场买了一只羊，第一年是小羊，第二年底生一只，第三年不生，第四年底再生一只，第 五年死掉
- 写出代码对下列数组去重并从大到小排列 {5,2,3,6,8,6,5,4,7,1,9}先去重再排序
- `约瑟夫环` 已知 n 个人(以编号 1，2，3...分别表示)围坐在一张圆桌周围。从编号为k的人开始报数，数到m的那个人出列;他的下一个人又从1开始报数，数到m的那个人又出列;依此规律重复下去，直到圆桌周围的人全部 出列
- 有 1 到 10w 这个 10w 个数，去除 2 个并打乱次序，如何找出那两个数?
- 请写一个正则表达式:要求最短 6 位数，最长 20 位，阿拉伯数和英文字 母(不区分大小写)组成`^(?=.*\d)(?=.*[a-z])(?=.*[A-Z])[a-zA-Z\d]{6,20}$`
- 统计 1 到 400 亿之间的自然数中含有多少个 1?比如 1-21 中，有` 1、10、11、12、13、14、15、16、17、18、19、20、21` 这么多自然数有 13 个 1
- 删除与某个字符相邻且相同的字符，比如 fdaffdaaklfjklja 字符串处理
之后成为“fdafdaklfjklja”
- 请写出一个程序，在页面加载完成后动态创建一个 form 表 单，并在里面添加一个 input 对象并给它任意赋值后义 post 方式 提交到:http://127.0.0.1/save.php
- 用 JavaScript 实现冒泡排序。数据为 23、45、18、37、92、13、24



### Jquery
- $.ajax()常用的参数有哪些
- 用post请求并带有发送数据的和返回数据的样例 
- jQuery 的 slideUp 动画 ，如果目标元素是被外部事件驱动, 当鼠标快速地连续触发外部元素事件, 动画会滞后的反复执行， 该如何处理呢?

### JS高级
### JS流行框架
### 移动开发
### Node.js
### 前端概括性问题


