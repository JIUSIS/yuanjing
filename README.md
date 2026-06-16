# Yuanjing

Yuanjing 是一个面向 PCBETA / 远景论坛的 Flutter 原生客户端。项目目标是用原生页面重做论坛浏览、帖子阅读、消息、个人中心和发帖回帖体验，不使用 WebView 套壳。

## 功能概览

- 论坛首页：解析论坛分区和板块列表，支持下拉刷新。
- 板块页：原生帖子列表、置顶识别、公告横幅、加载更多、发帖入口。
- 帖子页：原生楼层卡片、作者头像、彩色用户名/标题、图片内联展示、链接识别、倒序/正序评论、回到顶部、回复入口。
- 投票帖：解析投票选项、投票结果、百分比和票数，并以原生卡片展示。
- 作者主页：解析公开空间资料、访问统计、资料字段、最近主题和主页入口。
- 搜索：论坛页右上角搜索，支持帖子/用户切换。
- 信息页：整合消息、全部提醒、私人消息、公共消息和发送消息。
- 我的页：账号信息、积分概览、资料明细和资料修改入口。
- 登录与会话：解析 Discuz 登录表单，使用本地安全存储保存会话 Cookie。
- 发帖/回帖/私信：解析对应表单并原生提交。

## 技术栈

- Flutter / Dart
- Material 3 原生界面
- `http` 请求与 Cookie 管理
- `html` 解析 Discuz 页面
- `flutter_widget_from_html_core` 渲染帖子正文片段
- `cached_network_image` 与 `flutter_svg` 渲染头像和图片
- `flutter_secure_storage` 保存会话数据

## 运行

```bash
flutter pub get
flutter run
```

Android debug 包：

```bash
flutter build apk --debug
```

测试与检查：

```bash
flutter analyze
flutter test
```

## 项目结构

```text
lib/
  core/       常量、主题、URL 工具
  models/     论坛、帖子、消息、账户等数据模型
  screens/    原生页面
  services/   HTTP 客户端、Cookie、Discuz 解析和仓库层
  widgets/    通用卡片、头像、帖子卡、异步状态等组件
test/         解析器、仓库层、页面和 URL 工具测试
android/      Android 平台工程
```

## 说明

本项目只保存客户端源码，不包含抓包文件、Cookie、密码、formhash 或其他账号敏感数据。论坛页面结构可能随站点更新而变化，解析逻辑需要随实际页面继续维护。
