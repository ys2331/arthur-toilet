# arthur厕所

独立 app，与《娅娅小屋》完全分离：独立包名 `com.yuan.arthurtoilet`、独立图标、独立数据。
只做四件事：看视频、看漫画、看小说、磁力搜索。

## v1.0（2026-12-28）

- 四入口：视频 / 漫画 / 小说 / 磁力，源导入（JSON）零预置，装好是空的，源由 arthur 自己导入。
- 磁力搜索：搜索源 0magnet 地址由 arthur 在「设置」里填模板（`{keyword}` 占位），
  默认留空未配置；通用 HTML 解析 magnet 链接，单点结果弹底部菜单：
  迅雷下载（thunder:// 跳转，失败回退 magnet）/ 查看详情 / 复制磁力链接。
- 应用锁：PIN 设置/修改/关闭，加盐 SHA-256 哈希存储；启动与回前台锁定；
  最近任务预览 FLAG_SECURE 模糊（toilet flavor 按包名判断）。
- 历史：顶栏「最近看过」聚合视频/漫画/小说最近记录；书架在漫画/小说入口内。
- 零预置验证：打包时排除 `assets/source-pack/`，APK 内 source-pack 资产为 0；
  默认源种子在厕所版不运行，示例书不种。

## 仓库说明

本仓库只放厕所版相关文件与说明（规格见 SPEC.md，源包由 WorkBuddy 提 PR 到
`source-pack/`）。引擎代码本体在小屋工程以 toilet flavor 构建
（`flutter build apk --release --flavor toilet --dart-define=TOILET_BUILD=true`），
这里同步厕所专属文件：`lib/pages/toilet_*.dart`、`lib/services/toilet_services.dart`、
对应测试。不要把整个小屋代码搬进来。

## 未验（真机为准）

- 真机迅雷跳转、应用锁回前台锁定、FLAG_SECURE 预览模糊；
- 真实源导入后的搜索/播放/阅读全链路（源不经 Muse 的手）。
