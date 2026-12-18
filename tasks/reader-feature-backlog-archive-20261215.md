# 2026-12-15 整理前历史快照

> 本文保留整理前的完整记录，旧优先级和执行状态仅供追溯。
> 当前入口：[reader-feature-backlog.md](reader-feature-backlog.md)。
> 整理前原文（Git `ff17adf5` 中同名文件的归档正文）SHA-256：`d112665c2729612a70edc6ef5a35146958c786863d2c83a27d0a0a54e456aba5`。
>
> 本版仅整理锚点与链接。分隔线后正文的 SHA-256 为 `7ec9a14c7c7e4577e5c469529619c8d19c0f0f025cdcea743586ccb05effb5ff`。

---

# 阅读器剩余任务

更新：2026-12-15。本文是具体任务、验收细节和执行状态的唯一来源；阶段目标、
优先级及依赖见 [roadmap](../docs/roadmap.md)。原有待讨论、待环境和延期条件继续有效，
新增规划不等同于自动启动实现。完成记录见[历史归档](reader-feature-backlog-archive-20261209.md)。

已完成的 PERF-01／02、ANN-01、ANN-02、ANN-03、ANN-04 和 ANN-05 分别归档于[性能验收](../docs/validation/reader-performance-final-v8-20261210.json)
、[批注安全验收](../docs/validation/annotation-resolution-20261210.json)、[版本保留验收](../docs/validation/publication-versions-20261210.json)、[差异与批量迁移验收](../docs/validation/annotation-differences-20261210.json)、[CFI 互通验收](../docs/validation/epub-cfi-20261211.json)和[迁移恢复验收](../docs/annotation-migration-recovery.md)，下列仅保留未完成任务。

KAV-01 的[内置 Kavita 发现与连接验收](../docs/validation/kavita-discovery-20261211.json)已完成，
KAV-02 的[原件下载与离线恢复](../docs/validation/kavita-download-contract-20261211.json)已完成，
KAV-03 的[受控 CBZ 页流](../docs/validation/kavita-page-stream-20261211.json)已完成，
KAV-04 的[手动双向进度同步](../docs/validation/kavita-progress-sync-20261211.json)已完成，
KAV-05 的分层与代表原生流程已完成：[iPhone／平板](../docs/validation/kavita-mobile-native-20261211.json)、
[Redmi 真机](../docs/validation/kavita-android-native-20261212.json)，桌面及真实接口见 KAV-04。
Android 冷启动发现的零宽网格问题已修复，5884 项全量通过；初始两条未定因诊断及未覆盖范围保留在验收记录。

## P3：服务、书源及格式扩展

Kavita 已确认先做内置来源，后续插件系统形成后再评估抽离；其余项目按顺序选题。
新格式的执行位置等决策仍在实施前讨论；Mansou 后续阶段保留原 P3 优先级。

### Mansou 后续管理与外部书源插件

详细能力与失败恢复要求见[Mansou 管理待办](mansou-source-management.md)。

SRC-01 已完成安装、导入与订阅维护的[分层验证](../docs/validation/mansou-source-maintenance-20261212.json)
及[代表原生验收](../docs/validation/mansou-source-maintenance-native-20261212.json)：Android 手机／平板模拟尺寸、桌面宽窄窗口通过；
iOS 本轮未补、桌面系统截图及初始量具失败边界保留。下列仅保留后续阶段。

- [x] **SRC-02：Mansou 第三阶段**。按服务能力接入源账号、Cookie、动态设置及确认
  回调，区分服务器与源账号认证；需可用服务能力和隔离测试账号。已完成[能力与存储审计](../docs/validation/mansou-account-capability-audit-20261212.json)，
  已确认先补服务端认证加密再接登录；[加密实现与验收](../docs/validation/mansou-storage-encryption-20261212.json)已完成，并于 2026-12-13 [部署与冷启动核验](../docs/validation/mansou-storage-encryption-deployed-20261213.json)。757 条敏感记录已迁移；ComicWalker 初始化网络失败及既有未知源账号 500 保留为限制。客户端账号／Cookie／动态设置及回调[已实现并完成手机、平板模拟器代表验收](../docs/validation/mansou-source-accounts-20261213.json)，完整5941项测试通过；2026-12-14 已补[桌面宽窄窗口代表验收](../docs/validation/mansou-source-accounts-desktop-20261214.json)：登录、设置保存回读、回调取消、Cookie 元数据及确认退出通过，本项完成。系统窗口截图仍不可用，使用真实原生应用绘制帧；追加小说标签原生采样受前台守卫阻挡，保留组件证据，不扩称全部平台分支通过。
- [x] **SRC-03：外部书源插件**。明确配置协议、凭据、失败状态、可用性策略及运行时
  加载边界；现有内置适配器注册不算外部插件完成。2026-12-14 已确认[首期声明式 HTTP/JSON 方案](../docs/source-plugins.md)，
  可安装定义、权限确认、凭据隔离、目录／搜索及文件下载已实现，schema 18、备份恢复与全量5964项测试通过；[代表原生验收](../docs/validation/source-plugins-20261214.json)已完成：iPhone 模拟器安装／取消／下载及关闭服务后的新进程精确续读，iPad 模拟器横竖屏／搜索恢复／下载，桌面宽窄窗口／安装／下载通过。仅完成约定的首期声明式范围，脚本、签名／自动更新及原件历史修复限制保留。

### 新输入格式与漫画容器

2026-12-14 用户决定不加入 RTF／DOCX／ODT：使用频率低，不值得为此部署独立转换服务，
也不另行建设三格式的跨端本机解析。已有历史 calibre 输入矩阵与离线探针仅作研究资料保留，
见[格式评估](../docs/calibre-input-matrix.md)，不作为自动推进任务。

- [x] **FMT-01：输入转换方案评估已结束**。最终决定不引入这三种格式及其自托管服务；
  本轮新增的服务原型提交已通过 rebase drop，未提交的客户端接入也已移除。
- [x] **FMT-02：接入 RTF／DOCX／ODT（已取消）**。不开放导入或 OPDS 入口，
  不捆绑 calibre，不部署转换服务；仅在用户提出新需求时重新评估。
- [x] **FMT-03：评估结束，三种格式均暂缓。** 已完成[选型及三端验证](../docs/comic-container-evaluation.md)和
  [CBT／CBR 探针](../docs/validation/comic-container-evaluation-20261214.json)。
  CBR 旧 RAR 存储成员损坏漏检，CBT 可复用现有依赖，CB7 需额外解码器。
  按用户决定均不开放入口，有明确需求再评估。

### 远程文件来源

保持 P3，协议内按 SMB → WebDAV 推进，均先完成只读浏览、下载及离线阅读闭环。
目录和文件来源不默认具备书籍元数据、全局搜索或进度同步能力。

- [x] **SMB-01：客户端与范围确认**。采用 dart_smb2 0.5.2，Android、iOS、macOS，
  NTLM 账号认证，默认 SMB3 加密，手动兼容 SMB 2.1 签名。见[选型](../docs/smb-client-evaluation.md)
  和[独立探针](../docs/validation/smb-client-20261214.json)。
- [x] **SMB-02：只读浏览与离线导入**。已接入手动配置、安全存储、连接测试、目录浏览、
  单文件托管导入、传输取消与重试、路径及内容去重、同摘要缺失修复。
  [验收记录](../docs/validation/smb-import-20261214.json)包含真实 Samba 样本导入，
  移除来源后重新打开独立数据库并读取 EPUB 正文。不含自动发现、递归扫描和跨进程断点续传。
- [x] **SMB-03：失败恢复与平台验收**。覆盖认证失败、断网、取消、短读、重复导入及
  数据库拒绝写入后的清理与重试。真实 Samba 验证只读接口，Android 手机模拟器、
  iPad 模拟器和 macOS 用模拟共享验证目录浏览、导入及共享不可用时重启续读。
  [分层验收记录](../docs/validation/smb-recovery-20261214.json)包含页码、渲染颜色和下载次数。
- [x] **DAV-01：HTTPS WebDAV 只读接入**。支持系统信任证书和 Basic 账号或应用密码，
  逐层目录、单文件下载及离线托管。与 SMB 共用去重、取消、重试与修复流程，凭据分开。
  [验收记录](../docs/validation/webdav-20261214.json)覆盖本机 Apache HTTPS 契约、
  Android 手机模拟器、iPad 模拟器和 macOS 的模拟 HTTP 交互及重启续读。
  [兼容范围](../docs/architecture.md#webdav)列出路径、长度和版本检查限制。

### 其他来源扩展

- [ ] **ABS-01：Audiobookshelf 扩展**。认证、分页、搜索、整本多轨下载和离线续播已完成。
  - [x] [手动双向播放进度同步](../docs/validation/audiobookshelf-progress-20261214.json)。
    预览后按用户选择上传或采用，核对完整音轨、版本、凭据和进度，写入后回读，无自动重试。
  - [x] [ebookFile 配对](../docs/validation/audiobookshelf-ebook-20261214.json)。按需导入同条目的主电子书，
    两端详情可互相打开。阅读和播放独立续读，不按百分比推算位置。
  - [ ] 服务端播放会话（用户明确暂缓）。恢复前先确认是否上报收听历史、上报时机及离线恢复策略。

## P4：待环境与长期延期

### 设备、平台及文件提供方

- [ ] **ENV-01：第三方云盘／文档提供方**。环境可用后验证临时文件授权、分享和资源
  目录交接；保留 2026-11-18 的后移决定。
- [ ] **ENV-02：物理耳机与真实来电**。覆盖 TTS、本地有声书及 EPUB 配音的真实
  中断和恢复；保留 2026-11-18 的后移决定。
- [ ] **ENV-03：长期省电策略**。补三引擎长时间后台及厂商省电限制，随设备条件推进。
  2026-12-14 [预检与接电锁屏长测](../docs/validation/background-power-20261214.json)中，
  Redmi K70 Pro 修复发布版媒体图标缺失后，听书、EPUB 配音和系统朗读均连续锁屏超过 30 分钟，
  暂停后回读位置一致。iPhone 12 mini 听书通过。2026-12-15 [锁屏交接对照与长测](../docs/validation/ios-playback-handoff-20261215.json)
  复现停止后重新激活音频会话被拒绝（560557684），直接交接配音和朗读均通过短测。
  mini 系统朗读连续锁屏 31 分 8 秒。配音单项补测在第 17 段启动时失败，M4A 解码时长比
  声明终点短 50 毫秒。修复后同一样本从第 2 段自动播入第 17 段，连续锁屏 31 分 8 秒。
  两项暂停后回读位置均一致。两端三引擎接电锁屏长测已通过，仍需电池供电及省电模式验证，
  拔线前先确认进度推进。
- [ ] **ENV-04：Windows／Linux 原生运行**。有机器或 VM 后验证文件、字体、备份、
  Wi-Fi、阅读和媒体能力；保留无环境状态，不以其他平台结果替代。

### 远程协议与直接阅读

- [ ] **SFTP-01：SFTP 条件性评估**。有明确 SSH 文件服务器使用需求后，再评估
  跨平台客户端、密码／密钥管理和主机身份校验；范围以只读获取为起点。
- [ ] **FTP-01：FTP／FTPS 暂缓**。有现有高优先级协议无法覆盖的实际服务需求后
  再评审；FTP 的账号与内容明文风险、FTPS 的证书及控制／数据连接兼容成本需明确，
  不因协议常见而默认纳入支持。
- [ ] **REMOTE-01：远程直接阅读与同步评估**。只读下载闭环完成且有明确需求后，
  再评估 EPUB／CBZ 等格式的随机读取、缓存预算、远端内容变化、断网与取消恢复。
  远端写入或双向同步需另行确认权限、内容身份、位置映射、冲突与删除传播规则；
  跨设备同步仍由 LATER-02 统一规划，不作为 SMB／WebDAV 首期验收前置。

### 产品能力与复杂呈现

- [ ] **LATER-01：查词与翻译**。沿用暂缓决定，先讨论词典／Wikipedia／翻译服务、联网与离线、隐私
  和失败恢复范围，再复用既有选文及定位契约。
- [ ] **LATER-02：跨设备同步**。已有本地备份，继续降低优先级；先决定后端，再明确文件、进度、
  批注、书签与设置的同步、冲突、删除传播及离线恢复规则。
- [ ] **LATER-03：高级字体与 SVG／MathML 扩展**。有具体兼容样本及范围后推进，
  保留已有受控呈现和降级策略。
- [ ] **LATER-04：完整固定版式 EPUB**。继续后移，以纯 Flutter 自研呈现为基线，
  先约定预分页视口、绝对坐标和分阶段交付范围。
- [ ] **LATER-05：AI 内容问答**。当前里程碑之外；内容索引、引用与跳转、提供方、
  凭据、隐私及离线策略均待设计。
- [ ] **CJK-01：CJK 竖排文字排版**。保持最后优先级，先讨论后接入；明确作者声明与
  用户设置优先级、字形／标点、分页、翻页方向及稳定选区边界。

## 执行与验收约束

- 每次只选择有明确交付结果和结束条件的任务；新增规划不等同于已授权自动实施。
- 沿用现有格式专属 locator，保护原件、阅读记录及凭据，不以清库完成迁移或恢复。
- 外部服务写入限于隔离环境和自有样本；实现决策不改变当前默认阅读行为。
- 先做规则及失败恢复的最小充分验证；真实接口做契约冒烟，原生能力按实际平台补验。
- 完成后的简短结论进入验收记录，待办只保留剩余项；历史快照不用于判断当前状态。
