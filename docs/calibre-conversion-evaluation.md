# calibre 转换复用评估

对应待办 A2，目标边界见[内部文档 v1](internal-document-profile.md)。
2026-11-20 已完成 macOS 自建样本的 CLI 与 Python API 验证；A2 完成。
它证明接口可复用，不代表正式部署或其他格式通过验收，不据此开放新导入格式。
后续 [A7 格式矩阵与首批样本](calibre-input-matrix.md) 已验证 RTF／DOCX／ODT
经过 calibre 和 Fbooks 清洗进入同一内部文档，仍未开放产品入口。

## 接口选择

首期评估固定 calibre **9.18.0**，不把官网最新版本作为自动升级依赖。
推荐先以独立 `ebook-convert` 进程对接；输出路径无扩展名时生成 OEB 目录。
CLI 的参数、退出码和输出文件是契约，Python 私有对象不跨 Dart／Python 进程。

管线为输入插件 → OEBBook → 结构与 CSS 等 transforms → 输出插件。
`--debug-pipeline` 的 input、parsed、structure、processed 目录可用于区分
输入解析、预处理、结构探测与最终输出。OEB 仍是 manifest／spine／目录、
XHTML、CSS 和资源，不是 Fbooks 的 `FlowBlock`，不能直接作为阅读器长期输入。

`calibre-debug script.py -- args` 可以在其完整运行时中访问 `Plumber`、
输入／输出插件和 `OEBBook`，适合实验及定制输出。仅复制 Python 文件或
安装同名 PyPI 包不能替代 calibre 运行时；内部 API 与构造参数须随版本验证。
首期不复制其源码到 Flutter，也不编写自定义 calibre 输出插件。

## 可复现验证

运行命令（执行文件使用隔离安装的实际绝对路径）：

```bash
python3 tool/probe_calibre_conversion.py \
  --executable /path/to/ebook-convert \
  --debug-executable /path/to/calibre-debug
```

主探针只使用标准 Python 库；API 子探针在 calibre 运行时内执行。每次新建
临时目录，并设置独立配置、缓存和临时目录；不读取正式书库或用户插件配置。
自建样本含两章、目录、中文、粗体、列表、本地图片、跨章锚点
链接，以及 grid／transform／渐变等边界外样式与脚本标签。探针输出 JSON、
阶段文件和日志，原件 SHA-256 在转换前后比较，另以损坏 EPUB 核对错误退出。
该工具不是安全沙箱；只允许用于自建样本，未知来源输入在正式接入前须经过
包校验、运行隔离、预算和输出复验，不能照搬实验执行方式。

验证分工：探针实际运行只覆盖外部契约成功＋错误；后续 Fbooks 归约分支
使用轻依赖单测，不为每个样式启动一次 calibre。尚未运行的移动原生、
Windows／Linux 和正式书籍迁移不得写成通过。

## 平台执行位置

| 平台／方案 | 结论与首期安排 |
| --- | --- |
| macOS 桌面 | 在隔离目录调用官方运行时做实验；正式沙箱应用能否启动外部程序、分发与签名须另验，不直接修改宿主工程 |
| Windows／Linux 桌面 | 官方支持桌面运行时；本轮无原生环境，不宣称已验证；沿用可替换的外部进程边界 |
| Android／iOS 本地 | 官方 calibre 不直接运行于手机／平板；不把 Python、Qt 和原生模块简单打入 Flutter，不承诺全量离线格式支持 |
| 移动端离线 EPUB | A3 可复用现有 Dart 解析／清洗能力输出相同内部模型；该路径的能力须独立验证，不声称已经运行 calibre |
| 桌面转换后传入 | 是可行部署候选；须保留原件、来源映射、转换版本和资源封装，产物协议及导入验收属于 A4 |
| 自托管转换服务 | 历史候选；2026-12-14 用户决定不加入 RTF／DOCX／ODT，不为其引入后端，本轮新增原型已撤销 |

采用同一内部模型不要求每个平台运行同一输入引擎。首个 EPUB 闭环不依赖
用户安装 calibre；复用评估用于确定其作为桌面／扩展格式输入前端的价值。
如果 calibre 会改变章节文件名或正文，必须保存输入到输出的追溯；不能以输出
文件名直接替换旧 `epub:路径#锚点` 身份。正式切换仍依赖 A5。

## 依赖、浏览器与许可

- calibre 为 GPLv3 项目，含 Python 和 C／C++ 代码，完整安装包含原生库和
  Qt 等运行组件；不能按纯 Python 依赖估算分发和维护成本。
- CLI 无界面运行不等于所有输入／输出都没有浏览器依赖。EPUB→OEB 的
  管线与 PDF 输出、网页获取、查看器分别评估；不因单一样本未启动浏览器
  就承诺所有格式可删除 QtWebEngine。Fbooks 阅读器继续不嵌入 WebView。
- 官方 9.18.0 macOS DMG 为 **406181327 字节**，SHA-256 为
  `b4b8000433b6e4d0fdfb3bd0283cd76b7525c65daf5af027ec4dc1e629ef3d0c`，
  与官方 GitHub 资产摘要一致。临时副本实测占用 1433884 KiB（约 1.37 GiB）。
  QtWebEngineCore.framework 约 458 MiB；这不是移动端可裁剪引擎体积。
- 源码复制、链接或捆绑分发须落实 GPLv3 对应的通知、许可与源码提供义务；
  独立 CLI 边界是工程隔离选择，不能据此宣称免除许可责任。首期不随应用
  分发 calibre，不因调研结果改变 Fbooks 许可或引入用户安装依赖。
- 格式参照 calibre 原生输入列表及子类型限制；DRM 不支持，PRC／PDB 等
  容器并非所有子类型可转换。A7 应按样本和插件能力逐批验收。

## 实际证据与后续边界

- CLI 成功退出 0，损坏 EPUB 退出 1；input、parsed、structure、processed
  四阶段均存在。两个 spine 项顺序保留，五个正文标记各出现一次，中文、
  一张图片与跨章锚点链接保留，原件 SHA-256 不变。OEB 输出七个文件共 4354 字节。
- `calibre-debug` 实际运行 `Plumber.run()` 得到 `EPUBInput`、`OEBOutput`、
  `OEBBook`，spine 与 CLI 输出一致。该样本执行后 `sys.modules` 未加载
  QtWebEngine 模块，但完整运行时包含这些库；不推断其他插件可移除浏览器依赖。
- OEB 输出仍有一个 script 标签，grid、rotate 和 linear-gradient 仍在 CSS 中。
  这是复用结论的关键证据：calibre 负责输入与转换，Fbooks 另做安全清洗及有限归约。
- 历史 8.16.0 官方下载带宽不足；切换官方当前分发入口后固定使用 9.18.0，
  分段下载后按官方 SHA-256 校验，再只读挂载并复制到临时目录运行，未安装到 Applications。
- 本机 `codesign --verify --deep --strict` 对只读原镜像内应用和临时副本均报告
  invalid signature，原因未确认；未改签名或移除系统属性。CLI 实验可运行，
  但不能据此认可正式分发签名；macOS 正式部署还须完成签名和沙箱能力验收。
- 不将 OEB 当作已清洗安全产物；Fbooks 仍需转换到内部树、校验路径与资源、
  报告降级，并保护旧正文、目录和锚点身份。

结论：A3 首个离线 EPUB 闭环使用现有 Dart 输入解析和清洗能力，避免为手机
引入桌面运行时或联网要求；calibre 以可替换的桌面输入前端候选保留到 A7。
首期不依赖其输出文件名维持用户旧定位，不把完整 OEB 直接交给阅读器。

## 上游依据

- [官方开发文档与项目复用](https://manual.calibre-ebook.com/develop.html#using-calibre-in-your-projects)
- [CLI 输出路径与选项](https://manual.calibre-ebook.com/generated/en/ebook-convert.html)
- [9.18.0 Plumber](https://github.com/kovidgoyal/calibre/blob/v9.18.0/src/calibre/ebooks/conversion/plumber.py)
- [9.18.0 OEB 输出](https://github.com/kovidgoyal/calibre/blob/v9.18.0/src/calibre/ebooks/conversion/plugins/oeb_output.py)
- [固定版本官方发布目录](https://download.calibre-ebook.com/9.18.0/)
- [本次运行时及摘要](https://github.com/kovidgoyal/calibre/releases/tag/v9.18.0)
- [原生格式及子类型](https://manual.calibre-ebook.com/faq.html#what-formats-does-calibre-support-conversion-to-from)
- [Android 执行边界](https://calibre-ebook.com/download_android)／[iOS 执行边界](https://calibre-ebook.com/download_ios)
