# 盒子助手 · iStoreOS 版 [![bilibili](https://img.shields.io/badge/B站·教程-A0AABC?style=flat&logo=bilibili&logoColor=fff&labelColor=FB7299&color=3a3a44)](https://www.bilibili.com/video/BV1EU1DzrE8x)

盒子助手装在 iStoreOS上，浏览器打开网页即可管理
局域网内的 Android 盒子 / 电视，电脑上不用装任何东西。

- 📦 装应用：把手机/电脑上的 .apk / .xapk / .apkm 直接装进盒子（支持批量，自动按盒子架构把关，装错版本会当场提醒）
- 🗂 管应用：看已装列表，启动 / 强制停止 / 卸载 / 清除数据，系统应用可禁用
- 🎮 当遥控器：方向键、返回、主页、菜单、音量、电源、播放/快进退、流媒体 info 键
- ⌨️ ADB 终端 + 截图 + 重启，含完整设备信息（型号、CPU、内存、存储占用等）
- 🔗 支持无线调试的盒子或者电视无线配对+连接并固定端口

## 在 iStoreOS 安装

[**在Release中下载ipk或apk**](https://github.com/wukongdaily/boxadb-istoreos/releases)，在 **iStore 商店**：iStore → 手动安装 → 上传 .apk 或者 .ipk

装完在 LuCI「服务 ▸ 盒子助手」打开。

## 截图
[<img src="screenshot/screenshot.jpg" width="1080" alt="盒子助手界面">](https://raw.githubusercontent.com/wukongdaily/boxadb-istoreos/main/screenshot/screenshot.jpg)

## 使用前提：[运行时环境](https://github.com/wukongdaily/boxadb-istoreos/wiki)

盒子助手的后端（桥）是一个 Node.js 程序，负责网页与盒子之间的数据转发，以及 Android 无线配对（SPAKE2 + TLS-PSK，浏览器无法完成）。因此需要 **Node.js 24 运行时** 才能工作——请先在 **iStore 商店**准备好「运行时环境」：

1. iStore 商店 → 安装「运行时环境」
2. 打开它 → 设置一个存储位置（建议选开机自动挂载的磁盘）
3. 运行环境 → 添加 **Node.js 24**

准备好后回到盒子助手即可使用；未准备时，界面会分层引导（缺插件 / 缺 Node.js 分别指向不同去处）。[详见 Wiki「使用前提：运行时环境」。](https://github.com/wukongdaily/boxadb-istoreos/wiki)

## 相关项目

界面与桌面 / 网页版「盒子助手」是同一套前端，按场景二选一：

- **[boxadb（桌面 / 网页版）](https://github.com/wukongdaily/boxadb)** —— 任何电脑开本地桥，浏览器直接访问 <https://wukongdaily.github.io/boxadb/>，还支持 WebUSB 数据线直连
- **[boxadb-fnos（飞牛版）](https://github.com/wukongdaily/boxadb-fnos)** —— 盒子助手跑在飞牛 NAS 上、经统一网关与登录态同源，手机在客厅也能开网页连盒子
- **[boxadb-ugos（绿联版）](https://github.com/wukongdaily/boxadb-ugos)** —— 盒子助手跑在绿联 NAS 上、经统一网关与登录态同源，手机在客厅也能开网页连盒子
- **[boxadb（Docker版）](https://hub.docker.com/r/wukongdaily/boxadb)** —— 盒子助手跑在任何NAS或软路由上、手机在客厅也能开网页连盒子。
- **boxadb-istoreos（本项目 · iStoreOS 版）** —— 盒子助手跑在 iStoreOS 路由器上

## 第三方组件致谢

- **[@yume-chan/ya-webadb (Tango)](https://github.com/yume-chan/ya-webadb)** —— ADB 协议引擎（Simon Chan，MIT）
- **[xterm.js](https://xtermjs.org/)** —— 浏览器终端（MIT）
- **[fflate](https://github.com/101arrowz/fflate)** —— APK/XAPK 解包（MIT）
- **[ADBKeyBoard](https://github.com/senzhk/ADBKeyBoard)** —— 文本输入功能随附安装到盒子的输入法（GPL-2.0，源码与许可证见包内 `assets/ADBKeyboard-GPL-2.0.txt`、`ADBKeyboard-NOTICE.txt`）

## 许可

[MIT](LICENSE)

## ❤️ 想赞助作者 ☕️
<a href="https://wkdaily.cpolar.cn/01" target="_blank">
  <img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png"
       alt="Buy Me A Coffee"
       style="width:15%; height:auto;">
</a>


