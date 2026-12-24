#### 逆向原理

- SSH、OpenSSH区别
- SSL、OpenSSL区别
- 动态库共享缓存（dyld shared cache）
- Mach-O的基本结构

#### 数字签名

- 常见的对称密码算法有 （DES / 3DES / AES）

- 公钥密码算法是（RSA）

- 混合密码-加密解密流程

```objective-c
Alice >>>>> Bob
发送过程，加密过程
1.Bob先生成一对公钥、私钥
2.Bob把公钥共享给Alice
3.Alice随机生成一个会话密钥（临时密钥）
4.Alice用会话密钥加密需要发送的消息（使用的是对称密码加密）
5.Alice用Bob的公钥加密会话密钥（使用的是公钥密码加密，也就是非对称密码加密）
6.Alice把第4、5步的加密结果，一并发送给Bob

接收过程，解密过程
1.Bob利用自己的私钥解密会话密钥（使用的是公钥密码解密，也就是非对称密码解密）
2.Bob利用会话密钥解密发送过来的消息（使用的是对称密码解密）
```

- .certSigningRequest、.cer、.mobileprovision文件究竟里面包含了什么？有何用处？

```
生成CertificateSigningRequest.certSigningRequest文件
获得ios_development.cer\ios_distribution.cer证书文件
注册device、添加App ID
获得*.mobileprovision文件
```

- 用汇编描述一下函数调用堆栈情况
- 

