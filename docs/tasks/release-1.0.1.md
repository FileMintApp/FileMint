# FileMint 1.0.1（36）发布记录

[正式版](https://github.com/FileMintApp/FileMint/releases/tag/v1.0.1) 于北京时间 2026-12-21 09:29:38 公开为 Latest，在线更新可用。标签 `v1.0.1` 指向 `94865b9a9c45e4bbc86d480c773107c2be54bef6`。公开接口返回的 Release ID 为 `490574944`，双语正文与标签中的版本章节一致。

## 验证结果

- 本机 arm64 macOS 27.2.1、Xcode 27.2 执行 `make release-local` 通过。519 个核心测试、40 个图片测试、5 个 CLI 场景及其余离线检查、Release 构建和签名验证通过。
- Apple 已接受公证请求 `8089a27e-9f61-40be-b99a-1bbc0b5c50cf`。DMG 和 ZIP 内应用的票据均已装订并验证。两个归档的应用代码哈希相同。
- [源码 CI](https://github.com/FileMintApp/FileMint/actions/runs/50706647406) 通过 macOS 15 和 26 arm64 测试及无签名构建。[草稿验证](https://github.com/FileMintApp/FileMint/actions/runs/50707664319) 通过。未在本机下载远端安装包做字节比较。
- 官网[构建](https://github.com/FileMintApp/FileMint/actions/runs/50707756982)和[部署](https://github.com/FileMintApp/FileMint/actions/runs/50707852692)通过，Pages 产物为 `17398802549`。已回读中英文首页。
- 官方 Homebrew [Cask 提交](https://github.com/FileMintApp/homebrew-tap/commit/a39502c05e56a3bab594ee4406e535aeeca932ee)及其 [CI](https://github.com/FileMintApp/homebrew-tap/actions/runs/50708023125) 已验证。上述 Actions 均为第 1 次运行。
- `make publish-local` 正常退出，`build/FileMint-1.0.1.publication.json` 记录完整分发成功。日志保存在 `build/publish-1.0.1.noindex.7IuRE2/`。

## 公开文件与本地 SHA-256

| 安装包 | 字节数 | SHA-256 |
| --- | ---: | --- |
| FileMint-1.0.1.dmg | 13,349,096 | `797b368a8409d4b9d2053eedad2017e81ed5b704f80bc71e2ee59164a1dfb8ba` |
| FileMint-1.0.1.zip | 12,132,831 | `d6eb8daafffd5d8a8aef08cb165abe2fef92d6a219fe5609928865e01a8dcca3` |

另有 `FileMint-1.0.1.dmg.sha256`、`FileMint-1.0.1.zip.sha256`、`appcast.xml` 和 `appcast-zip.xml`。

本次未替换安装版，未实测旧版升级、安装版 Finder 回调、干净或受管设备安装、Homebrew 安装与升级或 macOS 13/14 运行行为。
