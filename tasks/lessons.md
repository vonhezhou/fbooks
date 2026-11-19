# Lessons

## 2026-11-19 — 显式正常样式不能用缺省值表达

- normal 必须传递可覆盖基准的 400；以 strong=false 后继承标题粗体无法完成重置。
  标记的所属字重与其内层文本分别保存。主题、字号等继续按已有用户偏好优先级执行。
- csslib 会在 Dart 样式构建中把小数字重强转整数；在共享清理入口按支持范围规范化，
  单独移除不支持的声明，覆盖真实 worker、相邻声明和计数规则身份，不能丢整份样式。
- 证明字重选择时加载同族普通／粗体 face 并比较真实字形；单 face 的缺重回退不能
  代替实际粗细对照。预览工具允许可选粗体字体，保留默认测试的可移植性。

## 2026-11-19 — 列表盒缩进与段落选择边界分别验证

- 默认列表的实际起侧内边距抵扣标记预留并替代旧累计深度缩进；裸 li 和内层
  p 的默认间距分别处理。嵌套间距祖先集合与项目符号层级祖先集合并不完全相同。
- RTL 实际选文包含前置无标点拉丁段落、跨层列表及正反拖动。Flutter 物理光标
  可与另一逻辑端点重合，垂直越界使用完整字符字形传递首尾，保持严格范围校验。
  Text 的渲染根可能是 MouseRegion 等代理，沿代理链定位主体段落，不能直接强转。

## 2026-11-19 — 默认样式以独立来源加入级联

- UA 普通默认值在作者之前参与同一声明展开／物理逻辑边比较，显式记录来源，
  不能在作者级联结束后用非零默认值补空，否则 initial、unset 和部分边覆盖会失真。
- 默认样式与初始值分别验证；作者通配选择器也能覆盖 UA 默认，继承保留原始
  逻辑属性以读取父方向对应的边。前置通过不等同于列表默认盒已接入。

## 2026-11-19 — 外置文字标记按完整字体宽度预留

- 图片标记的一 em 固定尺寸不能复用于文字编号。按实际字体、文字缩放和完整
  前后缀测量，并核对两位编号、补零长编号在左右两侧均完整可见。
- 零宽标记仍保留有效行高和基线；选文检查外加首行／续行对齐、固有尺寸及干布局。
  布局协议禁止测试在布局外直接调用 getDistanceToBaseline，使用公开干基线核对。
- Widget 外预先测量的文字宽度监听系统字体变化；用真实晚加载且字宽不同的字体
  验证正文起点与标记宽度同步变化，不能仅重复发送通知或更换字体名称。

## 2026-11-19 — 原始盒语义与文字样式分别保留

- 引用／列表中的 p 可以复用引用／列表文字样式，但仍拥有段落外边距。
  作者外边距只替代对应原始盒的默认留白，通用容器传递归属，内层段落保留自身间距。
- 根盒布局需要后代绘制范围时，各盒在自身布局期缓存边界；不要让祖先布局期间
  的 paintBounds getter 递归读取孙辈 size。覆盖干布局、负溢出与配置切换。

## 2026-11-19 — 负外边距区分流高度与文档可滚动范围

- 嵌套盒按折叠结果保留逻辑流高度，文档根的滚动／分页范围还需覆盖可见
  子内容的底边。验证末尾负边距、零高度嵌套盒和实际定位，不能只核对绘制截图。
- 接入作者外边距前核对既有阅读偏好覆盖：大于零的段间距覆盖 p 的底边，
  不与作者 margin 或原生文本 Padding 重复叠加。

## 2026-11-19 — 折叠间距与空块边框位置分开计算

- 相邻链分别累计最大正值和最小负值，不能先求和再与下一条折叠。空贯通块
  的边框起点按假设非零底边框计算，不能借用后续正文起点。
- 负外边距同时验证实际点击和绘制；零高度祖先可能在子组件收到事件前拒绝
  命中，组件级通过后仍要验证阅读器完整祖先链。背景与正文语义分别处理。

## 2026-11-19 — 标识符转义贯穿规则头、引用和打印

- 用同一 CSS token 消费器解析规则名、继承／回退和长简写引用，不能按空白拆开
  十六进制转义。解码后的结构字符再次安全序列化，不能直接拼入 CSS 规则头。
- 第三方解析器需要临时标识符时按源码位置恢复，覆盖普通同名标识符、字符串、
  URI 和行内样式；连续注释迭代处理，避免递归栈或非目标声明重复扫描。

## 2026-11-19 — 区分未知样式名称与无效 CSS 声明

- 未声明的合法 custom-ident 是有效引用，覆盖先前声明后再回退十进制；不能
  用已注册名称白名单做语法校验。自定义名称区分大小写，未知与大小写错配均验。
- 无效声明回归使用真实无效语法，如 list-style-type:url(...)；不能把合法未知
  名称标为无效样本，否则会把错误级联规则固化进测试。

## 2026-11-19 — extends 区分继承缺省和显式初始值

- 保留每个有效描述是否出现的信息；空前后缀、pad:0 和 range:auto 也是显式
  覆盖，不能用值是否为空判断继承。预定义样式共用数据及算法，逐类型对照表示。
- 继承环内参与者各自以十进制为父样式，保留自己的显式描述；环外子样式再继承
  已解析参与者，不能把环内其他成员的前后缀串入。复杂预定义的 auto 范围单独保留。

## 2026-11-19 — Flutter 测试共享构建产物串行执行

- 同一工作区的多条 flutter test 共用 native_assets 和 unit_test_assets，尤其
  依赖装配变化后不可并发启动。先完成定向／截图测试，再执行全量；遇到产物
  复制竞争先串行重跑，不盲目清理整个构建目录或把基础设施错误当成功能失败。

## 2026-11-19 — 自定义计数同时约束后缀与失败生成

- 作者指定的空后缀、无空格和多空格后缀都精确保留；布局不能再固定追加空格。
  旧 text 格式继续使用原分隔和规范坐标。带样式的独立正文夹具将样式放在正文外。
- 循环／固定编号的负数与极端起点不使用可能溢出的原生减法；使用 BigInt
  中间值。重复前检查输出预算，空符号不执行极大次数循环；回退图按实际访问
  检测循环，不把配置图存在环一概判作无效。

## 2026-11-19 — 新 CSS 规则核对整条清理链路

- 新 at-rule 接入前检查依赖解析器是否识别，验证导入、打印、重解析和规则顺序。
  临时改写仅用于 AST 适配，以源码位置恢复身份，不能凭普通选择器名称判断。
- 字符串与注释边界先于规则头识别；转义引号会触发现有解析器误判时，使用
  等价 CSS 转义并验证后续规则。规则保留与求值接入分别记录，不提前勾完功能。

## 2026-11-19 — 多语言截图核对实际字符覆盖

- 多语言编号的字符串和范围测试通过后，还要逐项检查实际字形。通用预览字体
  出现方框时，使用包含该字符集的字体重跑截图和交互，不能把缺字框算作绘制通过。
- 数词在有效范围检查后才取绝对值，避免最小整数溢出；越界回退保留原样式的
  后缀。规范负号前缀内的空格与布局统一提供的后缀间隔分别处理。

## 2026-11-19 — 书源配置卡片保留清晰间隔

- 设置内的书源管理列表，相邻卡片保持 16 个逻辑像素的垂直间距，避免卡片
  视觉拥挤；保持现有横向对齐，并核对手机、平板和桌面的明暗显示。

## 2026-11-19 — 持续推进不以单项提交结束

- 用户再次明确完成一项后继续下一项时，验证、文档同步和提交后立即重读剩余
  清单并执行下一项；阶段进展使用 commentary 汇报，不以阶段完成作为结束条件。

## 2026-11-19 — 无标记列表保留有效行框，不降低范围校验

- none 隐去可见标记，不移除列表项的选文行框槽；零宽槽仍保留 1em 行框高度。
  完全零尺寸槽会让 Flutter 的 RTL 英文混排跨段选区反向展开，不能用引文搜索
  修补不连续选文。先核对实际选中文字与原始偏移，再修复布局边界。
- 用真实字体与不同行高对照段落／字形矩形，证明行框槽不改变缩进或排版。
  编号新样式仅进入 decoration，旧 text 模式的标记正文与持久化坐标保持不变。
- 前导零的宽度包含负号；HTML 有序属性不套用到 ul。字母与罗马计数范围外按
  受控规则回退，不生成无界重复符号。

## 2026-11-19 — 复合逻辑边框按分量保留继承来源

- 同一物理边的 width/style/color 可以分别来自物理或逻辑声明；逐分量读取父级
  对应边，不能先合成单边再用同一来源继承。不可见父边仍按计算宽度零处理。
- 缓存的是未按元素映射的展开声明；每个匹配元素再根据方向参与级联，避免首个
  元素的方向污染同规则的其他元素。内边距与边框共用方向解析和两种根方向策略。

## 2026-11-19 — CSS 色值保留贯穿清理与投影，回退文字验证完整绘制

- 四位 CSS RGBA 不能经过旧式十六进制压缩；保留原词法的打印器同时用于
  EPUB 清理与最终级联，不能只修投影解析器。以真实 worker 组合样本验证 alpha。
- 边框继承读取父级计算宽度；none/hidden 的计算边宽为零，零宽不交给 Flutter
  的实线 hairline。透明无边框装饰不生成冗余容器。
- 固定 1em 图片标记的失败回退要验证完整多位编号、负数与罗马标记，不以控件
  存在代替完整绘制。回退文字缩放进原盒，保留选文与分页的几何边界。

## 2026-11-19 — 逻辑盒属性保留声明来源和动态根方向

- 逻辑边和物理边在同一个级联比较，不能先分别解析后固定覆盖。获胜声明保留
  展开后的属性名，逻辑 inherit 按父级逻辑方向取值，物理 inherit 取物理边。
- 章节加载时不固化用户可切换的根方向；保存两种根方向下的受控结果，排版时
  选择。正文方向与盒方向同时覆盖 initial／unset、大小写、无效声明与父子反向。

## 2026-11-19 — 受控盒长度延迟到实际排版解析

- 字号与百分比长度保留单位，排版时使用阅读字号和当前父盒宽度；不要在解析
  章节时固化像素值。垂直百分比也以父宽度为基准，标题 em 与 rem 分别处理。
- 块样式共用递归容器，背景覆盖内边距，子图片上限使用扣除内边距后的实际宽度。
  带空白空间的空盒不增加规范字符；默认格式与 body 阅读边距保持既有契约。

## 2026-11-19 — 装饰背景保留容器层级与正文交互

- 跨段背景用递归容器承载，不能复制成每段背景。分组正文和锚点须与扁平结果
  比对，空容器不增加正文块。
- 仅背景层忽略指针／语义，不把整组标为图像或禁止交互；保持正文的选文与分页
  遍历。提取共用绘制层时，同时回归正式 HTML 的 padding box 与边框像素。

## 2026-11-19 — 外置列表装饰绑定正文行框并验证真实解码

- 外置图片标记保留在同一段落行框内，通过行内锚点和逻辑侧空间绘制；不要
  将正文拆进独立 Row，避免 RTL 跨段拖选产生不连续文字。标记不进入正文坐标，
  无法映射时仍拒绝批注，不用引文搜索兜底。
- 图像截图先等待真实解码并检查 RawImage 帧，不能以控件存在和尺寸正确代替
  实际绘制。损坏图片另验回退，且回退前后保持装饰尺寸和旧范围。

## 2026-11-19 — MP4 编辑样本使用实际 movie 时基

- 生成 `elst` 样本前先读取 `mvhd` 时基，不假定一秒等于 1000 tick。媒体时基
  与 movie 时基分别处理，编辑段总时长同步更新章节轨及 movie 展示时长。
- 扩大 `moov` 前验证其相对媒体的位置；有界降级样本也必须有效且可解码，
  不能用结构损坏恰好触发空目录来证明不支持格式的安全行为。

## 2026-11-19 — 取消的设计核对不再成为交付前置条件

- 用户已取消逐页对照 Figma Make「PC 阅读软件」的任务；从清单和路线图移除，
  不再索取该项目链接、安排对照或据此阻塞后续交付。继续执行尺寸、主题和交互验证。

## 2026-11-19 — 连接配置归入设置，内容访问保留一级入口

- 已确认一级导航为「书库／书单／浏览／搜索／设置」，书源管理属于设置，浏览
  提供快捷管理入口。后续整理导航先复用此决定，不再引入独立书源 Tab 或隐藏设置。
- 书源卡片打开配置，OPDS／Audiobookshelf 内容由浏览访问，Mansou 按实际能力
  继续搜索。连接身份和安全凭据共用，配置修改与删除同时校验浏览上下文。

## 2026-11-19 — 书源配置与内容浏览各有入口

- 设计导航前先核对书源卡片的产品职责。Fbooks 的书源卡片用于连接配置，
  OPDS 等来源的日常内容访问由独立浏览 Tab 承接，搜索按来源实际能力提供。
- 整理入口时同时核对导入、传书、连接配置与目录浏览的归属；尚未确认的
  导航顺序和设置入口位置记录为待决策项，避免将建议写成已确定需求。

## 2026-11-19 — 批量书单修改保持事务与重试目标一致

- 多本书的成员变更使用仓储整批事务，不在 Widget 中逐本独立提交。将自动创建
  系统书单和依赖存在性检查纳入同一事务，后续写入失败时完整回滚。
- 读取失败时禁用编辑；写入失败保留原状态与明确目标，重试不要重新计算三态切换。
  删除书单显式原子清理成员关系，保留书籍。需要等待并捕获异常的异步回调必须
  保留 Future<void> 类型，不能用 VoidCallback 抹除返回值。
- 最近阅读验收写真实阅读进度时间；仅保存 Publication 元数据不能伪造续读历史。

## 2026-11-19 — 书源分发先验证注册与能力

- 统一目录以注册表选择适配器，缺失实现或不支持操作在外部 I/O 前失败；不要用
  最后一个服务分支兜底，否则本地来源、音频服务可能误发 OPDS 或漫画请求。
- 除适配器契约测试外，验证真实 Provider 装配、SQLite 有效元数据与各服务独立
  凭据；取消对象透传且返回后复核，来源 ID、类型和端点不被结果替换。

## 2026-11-18 — 音频章节派生目录保持单一播放时钟

- 章节是音轨内的时间导航，沿用现有 seek、进度和备份，不拆成新音轨或另存章节
  时钟。异步目录以 URI/修订缓存，面板结果同时核对轨道身份，防止切轨后误跳转。
- 大媒体文件随机跳过媒体负载，仅限额读取目录与章节样本；元数据错误与音频播放
  分开。优先完整章节轨，避免 Nero 单字节数量将长书截成最多 255 章。

## 2026-11-18 — 图片目录以稳定快照复用漫画生命周期

- 目录导入生成托管 CBZ，身份使用相对名称和内容摘要，忽略文件时间及枚举顺序。
  重复快照保留进度，主文件修复同步替换旧身份，备份沿用已有资产契约。
- isolate 调用用顶层函数仅传路径和文件名；不要让闭包捕获包含平台 messenger
  或递归扫描函数的共享上下文。用真实 isolate 测试防止 unsendable 对象回归。

## 2026-11-18 — 分享结果与接收方读取生命周期分开处理

- 原生分享选中目标不等于接收方读完；成功、未知与取消分别建模，未知不显示
  发送成功。自有临时副本按生命周期保留，后续清理只覆盖过期且非活动的请求。
- 系统分享验收使用隔离接收应用经 ContentResolver 延迟读取，核对实际字节、
  MIME、文件名和授权；同时检查取消清理、已交接保留及发送应用新进程的原库状态。
- 文件菜单使用阅读资产，不从来源或封面补位；文档包导出复用阅读校验并保留
  相对资源，不能把内部 ZIP 直接改名为单个 Markdown 文件。
- 真实系统面板、注入选择路径和实际文件校验分别记录覆盖范围；macOS 原生
  选择器确认无法稳定自动化时继续可验证路径，不将脚本模拟成功记为原生成功。

## 2026-11-18 — 用户元数据与来源值独立保存

- 用户编辑只写独立覆盖；正常来源/资产保存不写既有覆盖，避免旧快照覆盖新编辑。
  缺少字段、明确清空及恢复来源分别建模，恢复应呈现最新来源值。资产复制与格式
  检查沿用来源原值，不能把当前有效值固化成来源。
- 增加持久化字段时同时覆盖真实旧库迁移、旧备份缺列、新 ZIP 往返及失败重试；
  旧版本测试夹具必须移除新列，不能只降低 user_version 假装旧库。

## 2026-11-18 — Android 资源目录以 SAF 授权读取

- 目录和入口的系统返回值属于不同抽象：SAF 树授权不能与插件复制的缓存入口
  拼成文件系统路径。先用真实系统选择器复现，再按引用读取所需资源，共用已有
  打包器；不放宽目录边界，也不复制整棵目录作为兜底。
- 验收控制指令在新进程启动前消费或清理，并校验新进程标识后再发请求。异步
  轮询在第一个 await 前加互斥，避免重复打开系统面板被误判为产品忙状态。

## 2026-11-18 — 多窗格手势边界保持坐标空间一致

- 全局触摸坐标的系统边缘判断使用 Flutter 视图尺寸；窗格覆写的 `MediaQuery.size`
  仅用于局部布局。回归包含偏移窗格和局部 MediaQuery，分别验证窗口边缘保留与
  窗格内部的正反向拖动，避免只有左上角单窗格用例通过。

## 2026-11-18 — 真机不可用时先推进模拟器可覆盖的验收

- 将系统分享、URI 授权、导入去重、失败队列和进程恢复与厂商限制、真实外设等真机
  专项分别跟踪。真机被占用或安装受阻时，先使用隔离模拟器完成可覆盖项。
- 用户暂停真机后，后续 ADB 命令显式绑定模拟器序列号；不安装、唤醒或操作真机。

## 2026-11-18 — iOS 文档目录验收核对原位 URL 与访问生命周期

- 文件夹与入口分两次选择时，核对插件是否复制入口；临时副本不能与原资源目录
  拼接使用，也不能通过放宽目录边界校验绕过。使用原位 URL 并持有 security-scoped
  访问权，覆盖成功、取消、重复、校验失败、修复和页面退出后的释放。
- 系统目录面板区分单击选中与双击进入。导航后等待目标内容出现，选择入口后核对
  应用结果、实际资源包和来源删除后的冷启动阅读，不能以测试脚本正常退出代替验收。

## 2026-11-18 — 系统 UI 自动化显式处理权限中断

- XCUITest 的默认权限中断处理可能自动选择拒绝。操作系统“文件”等个人常用
  应用前注册权限中断处理；遇到未确认的系统权限就停止该操作并询问，不交给
  默认处理。独立测试应用与系统应用的权限分别记录。
- 意外改变系统应用权限后，明确告知已发生的设置变化，按用户选择修正；不能
  推断原有授权，也不通过重置全机隐私权限恢复单个应用。
- 区分应用联网权限与设备是否具备蜂窝连接。用户确认已手动选择无线局域网与
  蜂窝网络后保留该选择，不因设备没有 SIM 卡再次修改授权。

## 2026-11-18 — 真机阅读验收覆盖安全区与实际滚动手势

- 真机验收采集实际 `MediaQuery.padding/viewPadding`，检查刘海、横屏侧边和底部
  手势区之外的正文、工具栏及进度控件；零安全区的截图和尺寸回归不能替代该检查。
- 分页与连续滚动分别注入真实拖动，核对可见内容和持久化位置的变化。调用分页
  或设置回调只证明控制路径，不能据此宣称触摸翻页或滚动可用。
- 安全区由共享阅读容器统一消费，嵌套阅读器使用剩余边界，避免重复留白；修复
  后同时验证单书、双书、控制栏显隐、字号重排和进程恢复。

## 2026-11-12 — 书源保存验证实际签名与钥匙串操作

- 配置保存包含系统凭据访问，Token 留空也会触发清理操作。验收同时覆盖空值、
  创建、替换和重复删除，并在应用实际签名与沙盒条件下执行。
- macOS ad-hoc 签名与 Data Protection/iCloud 钥匙串的权限要求不同。确认插件
  的实际查询路径，避免只凭模拟存储通过就认定平台接入完成。
- 网络功能同时检查 Debug/Profile 与 Release 的出站权限，使用真实业务端点
  验证；保存错误应区分凭据存储与服务器配置，并保持日志不含 Token 或键名。

## 2026-11-12 — 统一书源界面先覆盖全部来源

- 设计新增服务器接入时，先盘点本地、OPDS 与服务器内部源的浏览、搜索、认证、
  内容获取和阅读能力，再确定共享入口与能力差异的呈现方式。
- 全局搜索和作品详情以来源能力驱动。服务器内部源归属服务器实例，作品身份
  同时保留实例与内部源，避免把某个服务器的结构扩展为整个应用的信息架构。
- 在线阅读与离线导出共用作品记录，进度需要保存章节身份；下载前后改变文件
  格式时，验证去重、进度恢复及元数据的保留。

## 2026-11-11 — 跨格式阅读界面共用交互实现与验收场景

- 统一 EPUB、PDF 和漫画阅读界面时，共用正文点击识别、控制栏显隐和面板展示入口，
  集中管理响应式断点、弹出方向、遮罩和动画。
- 逐项验证正文点击、目录与设置的打开、关闭按钮、遮罩、Esc、下滑关闭和目录选择
  后的收起行为，检查隐藏控件的焦点及点击穿透，避免遗漏某种格式的独立分支。
- 在手机、平板和桌面尺寸使用同一组交互场景验收。异步目录加载期间也需保持面板
  尺寸和关闭入口稳定，并确认显隐操作保留阅读位置与正文视口。

## 2026-11-03 — 真机复测先承接待验证的平台

- 多轮性能诊断保持一个连续设备会话，读完本轮结果、确认无需追加采样后
  再统一系统休眠，避免中途提前熄屏导致用户反复解锁。
- 从会话开始就显式绑定已确认的 ADB 目标；后续可能新增模拟器或无线连接，
  不能一直依赖默认设备。标识只存仓库外的私有采样配置，不进入报告。

- 用户在指出 Android 尚待复测后说“已连接真机”，应先检查 Android 连接，
  承接当前未完成的平台验证，不因前面多数采样使用 iPhone 就默认回到 iOS。
- 任何要求解锁或建立隧道的提问前，先确认目标平台和连接状态；已有可用的
  Android ADB 连接时直接推进，避免让用户操作无关手机。

## 2026-11-03 — 翻页体验优先验证动力学与纸面约束

- 不把释放动力学和过渡曲面的伸缩与文字细节一起归为可延后项。落点、
  释放速度衔接、回弹及反向接管会直接影响手感，纸面伸缩会破坏材质观感。
- 本项目先完成这两项的体验验收，再推进正式阅读器接入。过渡文字允许
  暂时不可读，不为改善文字像素指标牺牲手势连续性或纸张形状。
- 完整极限的局部长度测试通过，不代表中间混合姿态不可伸长；位置接管
  连续，也不代表释放和再次接管的速度连续。分别检查，不能相互替代。

## 2026-11-03 — 翻页边角必须验证可达上限

- 有限的进度与倾斜参数不能证明纸张没有被过度拉伸。边角拖动需验证固定
  书脊约束下的可达范围，覆盖上下角、内外牵拉、越界和动画接管。
- 正常停驻画面的拟合不能替代极端手势验证；超出范围时应限制控制目标，
  不以画布裁剪隐藏形变，也不把近似控制约束称为不可伸长纸张的物理模型。
- 原生翻页采样须区分直接陡拖与已起卷后再陡拖；两者可能由不同手势状态
  处理。每条路径结束后检查源页，未恢复时停止后续采集并恢复，不能只记录
  失败后继续采下一页。文字质量改善需同机 GPU 配对，不能混用软件栅格结果。
- 离线图像须先按真机 DPR 栅格化，再使用相同算法归一化；直接以 1× 输出
  对比 3× 真机纹理会把重采样差异误当成几何差异。起手方向应越过设备的
  抖动范围再判定，不能用首个可能被像素取整为等斜的微小步进锁定方向。

## 2026-08-29 — Do not retain overlapping built-in collection semantics

- When product feedback distinguishes a specific queue such as “Read later”,
  do not leave another system collection such as “Saved” with overlapping
  meaning. Confirm the canonical collection and remove the redundant one from
  the product model and UI.
- For Fbooks, the canonical deferred-reading collection is `Read later`; the
  previous `Reading list` label must be renamed and the `Saved` system
  collection must not be exposed or created.
- A “Finished” system collection must be driven by explicit reading-completion
  state, with automatic completion at the final valid locator and a manual
  correction action; do not infer completion from a merely recent progress
  timestamp.

## 2026-08-29 — Preserve the user's requested legacy-feature scope

- When asked to synchronise a legacy screen's capabilities, treat the audited
  legacy checklist as the delivery contract. Do not stop after implementing a
  related data-model slice while selection mode, batch actions, or the other
  named screen remains absent.
- Before reporting progress, compare every requested legacy capability against
  the current implementation and explicitly continue any unmatched item.

## 2026-08-29 — Carry over interaction structure, not just feature labels

- When a legacy screen is the explicit reference, preserve its scalable
  interaction model. For library sorting, use a sort-field choice plus a
  separate ascending/descending choice; do not flatten their Cartesian product
  into a growing list of options.
- Consolidate related filters under one overflow menu when the reference does
  so, and audit each legacy single-book action before replacing its menu.

## 2026-08-29 — Menu parity needs an explicit action matrix

- Do not call a legacy context menu synchronised after adding only a few new
  actions. Build and check off the legacy action matrix (open, details,
  favourite, completion, collection membership, deletion, and any supported
  platform action) for both single and selected books.

## 2026-08-29 — Treat collection membership as collection management

- Do not flatten a potentially long list of user-created collections into a
  context menu. For single or bulk membership changes, open a dedicated
  management surface that lets users select existing collections, create one,
  and delete custom collections while protecting system collections.

## 2026-08-29 — Preserve legacy pointer gesture semantics

- When a legacy book-library interaction is the reference, do not rely only on
  an overflow button: long press on a book must enter selection mode and select
  that book, while a pointer secondary click must open that book's single-item
  action menu at the pointer location.
- Apply the same gesture contract to both card and list representations; a
  display-mode switch must not silently remove selection or context-menu access.

## 2026-08-29 — Dark theme must cover the whole primary screen

- Do not combine a theme-aware sidebar or card with hard-coded light page
  surfaces or foreground colors in the same primary screen.
- Before claiming dark-mode support, verify Library, Collections, Plugins, and
  Settings at desktop width in both brightness modes and check text contrast
  for headings, filters, empty states, and cards.

## 2026-08-29 — Keep visible brand surfaces in sync

- When updating the launcher icon or product capitalization, audit the
  in-app brand mark, `MaterialApp.title`, and the relevant native window or
  bundle display name; changing only generated launcher assets leaves the UI
  visibly inconsistent.
- Add a widget test for the in-app brand mark and displayed name at the layout
  where the mark is visible.

## 2026-08-29 — Desktop caption must own its height outside an app bar

- `PreferredSizeWidget.preferredSize` is only applied automatically by
  `Scaffold.appBar`. When a desktop caption is embedded directly in a `Column`,
  constrain its height in the widget itself before using any expanding child.
- For responsive window chrome, add a widget test that resizes from the wide
  desktop shell to the compact shell and asserts that no layout exception is
  reported.

## 2026-08-29 — Keep primary desktop page edges on one shared grid

- Put a desktop page's heading, controls, filters, and primary content inside
  one outer padding boundary. Do not give those sections independently chosen
  horizontal margins, which makes their left edges visibly drift apart.
- When an item-level action overlays a visual card, constrain it to the visual
  hierarchy (currently 32 × 32) and use a theme-aware, subdued surface rather
  than the default large white icon-button treatment.

## 2026-08-29 — Compare legacy reader support by executable path

- When auditing whether a reader capability was inherited, follow the complete
  picker → importer → provider → session path; an enum value, presentation
  label, or archived helper alone is not evidence that the format is usable.
- For archive-memory claims, inspect the archive package's actual file-backed
  and lazy-decompression behavior before proposing a replacement; distinguish
  lazy ZIP entry access from caching decompressed page bytes in the session.

## 2026-08-29 — Honour ComicInfo page-level cover declarations

- CBZ cover selection must read `ComicInfo.xml`'s `Pages/Page` entries and
  prefer a page whose `Type` is `FrontCover` over filename and directory
  heuristics; a metadata file can define the cover even when its filename is
  non-descriptive.
- Add a regression fixture with a non-descriptive image name and a
  `FrontCover` page declaration whenever changing archive-cover selection.

## 2026-09-04 — Separate card media from card metadata padding

- When a library-card cover should be edge-to-edge, never wrap the whole card
  in a shared padding widget. Make the cover its own top media region and add
  padding only around the title, progress, and actions below it.
- Use the 1:1.6 width-to-height ebook-cover ratio for library cards, and
  calculate each tile as the cover height plus a fixed metadata-footer height
  through a custom grid delegate. Do not use the overall card aspect ratio or
  an `Expanded` metadata region, which makes text whitespace depend on width.
- Verify the computed cover and footer heights at both narrow and desktop
  widths so the metadata area cannot overflow.

## 2026-09-30 — Validate pages within chapters and responsive text layout

- Chapter navigation does not provide text pagination. Validate a long single
  TXT chapter and a long EPUB chapter with real page boundaries before claiming
  paginated reading support.
- Use the actual available viewport width and height for layout; do not silently
  cap desktop body width when the requested behavior is to fit the window.
- Keep text lines intact at page boundaries and test phone, tablet, and desktop
  widths, including resizing and typography changes while reading.
- Preserve a text anchor across reflow and reopening; retain legacy pixel
  offsets as a compatibility fallback rather than treating them as stable text
  positions. Verify both paged and continuous modes.

## 2026-11-12 — 自动清单推进保持连续执行

- 用户要求持续推进直到完成或需要决策时，独立功能验收和提交属于中间里程碑。
  提交后重新检查清单并继续下一项，只在清单完成或出现实质决策依赖时结束。

## 2026-11-13 — 明确延期项保留接入边界并继续清单

- 用户主动降低某项优先级时，同步记录调整并继续下一项，沿用已授予的实现、
  验证和文档权限。
- 用户明确某项“先留口子，方式再讨论”时，将该项标为待讨论并记录现有可复用的
  契约边界，按清单继续下一项。使用现有选文与稳定范围能力承接后续查询扩展。
- 人工验收窗口被关闭后，先确认实例退出，再重建同一隔离验收环境并重新呈现
  待操作步骤，使用实际返回路径核对落盘结果。


## 2026-11-13 — 原生验收优先复用自动化边界

- 文件选择、目录选择等系统面板通过可替换的平台边界接入自动化测试，覆盖真实
  文件读写、取消、失败清理和重复操作。数据和界面回归在测试中独立可执行。
- 原生验收记录测试路径注入与实际系统面板操作各自的覆盖范围。已确认的平台
  面板行为通过少量人工抽查补齐，后续恢复、重启及校验由自动化继续完成。

## 2026-11-13 — 原生验收复用正式窗口初始化

- 独立 macOS 验收入口必须复用正式桌面初始化，并注入实际窗口控制器，启动后先核对
  系统标题栏隐藏、自定义按钮位置及操作，再执行功能验收。
- 窗口回归覆盖 macOS 左侧关闭、最小化、缩放顺序和 Windows 右侧控件，检查书库、
  通用页面、阅读器与窄窗入口，避免仅验证按钮存在。

## 2026-11-13 — 验收入口复用正式应用根组件

- 独立原生验收窗口直接复用 `FbooksApp`，通过 Provider overrides 替换外部边界，
  截图边界放在应用外层。自行装配固定亮色的 `MaterialApp` 会绕过主题、语言及
  设置刷新，导致验收窗口出现与正式应用不一致的回归。
- 启动验收先核对跟随系统的亮暗切换、手动主题切换和重启后的偏好恢复，再执行
  业务场景。状态采集应包含实际主题和主题模式，避免只检查设置项已保存。
- 系统打开和分享验收同时对照 `lib/main.dart` 的 Provider 装配，显式接入真实
  `MethodChannelSystemFileOpenSource`；默认空来源不能消费原生共享批次。先核对
  原生队列与入口订阅，再判断导入失败，不能仅凭复用应用根组件认定装配完整。

## 2026-11-15 — 移动分享覆盖两端宿主与跨应用生命周期

- 评估移动端分享时同时检查 iOS 和 Android 的接收入口及宿主工程，确认发送文件
  与接收分享各自的实现路径。缺少宿主时纳入平台接入范围，并用真实系统交接验证。
- 系统授权 URI 先复制为持久化批次，导入成功后再删除。回归覆盖分享来源退出、
  主应用重启、重复文件的新路径、部分导入成功和失败重试。Android 使用单任务
  接收入口，避免连续分享创建多个 Flutter 会话。
- App Group 验收使用目标声明的 entitlements 签名，检查共享清单与实际数据库，
  不将系统按钮消失作为唯一成功条件。原生单元测试重新安装宿主后，再检查签名
  和共享容器，避免测试安装包改变后续端到端验收环境。


## 2026-11-17 — 按验收动词判断兼容性任务的边界

- 兼容性清单开始前先核对“评估”“实现”“验证”等具体交付动词。评估项按当前
  架构完成支持边界、明确降级和可复现样本，逐项记录完整能力的扩展条件。
- 完整新后端的选型列入扩展讨论，已授权的清单按当前可交付范围继续推进。
  出现实质用户决策前，先完成各候选路线共用的识别、保护与验收工作。

## 2026-11-17 — 复杂排版扩展遵循核心功能优先级

- 用户将竖排定位为低优先级趣味能力时，单独记录其排期，继续推进其他已授权功能。
  固定版式和竖排分别跟踪；用户明确将二者后移后，同步记录并继续核心功能。
- 评估自研版式时说明字形方向、标点、混排、分页和稳定选区的实际实现成本，
  先确定产品优先级，再推进渲染后端选型。

## 2026-11-17 — 固定版式评估遵守自研阅读器的产品目标

- 用户明确选择 Fbooks 是为了使用自研阅读器时，固定版式与竖排均以纯 Flutter
  自研呈现为方案基线。评估从支持的文档与 CSS 范围、既有能力复用和分阶段验收
  出发，再估算工作量。
- 已确定的原生呈现架构用于约束后续技术方案。讨论功能成本与优先级时，直接给出
  自研方案的能力边界、工程投入和样本验证计划。

- 用户对 Readest 的 Tauri、Web App 或 Wasm 路线进行讨论时，将观点归属到具体产品。
  Fbooks 的方案继续围绕 Flutter 自研布局与绘制展开，产品路线调整以用户明确指令为依据。

## 2026-11-17 — 媒体装配和正文跟随验证完整入口

- 多引擎媒体仲裁的测试同时覆盖真实 Provider 装配。共享服务的回调从控制器
  装配处注册，避免通过共享服务的 `ref.read` 反向读取依赖它的控制器。
- 阅读定位请求号同时约束位置与分页回调。新定位提交后，旧帧测量结果不得覆盖
  新锚点。正文范围校验通过后，仍需核对同章远段的实际视口和页码。
- 音频进度按书持久化，当前播放器选择独立管理。关闭迷你播放器和切换书籍时
  验证各书时钟保留，兼顾正常毫秒保存与 SMIL 小数边界的恢复。

## 2026-11-17 — 真机锁屏验收保留独立结果通道

- 锁屏、后台和冷启动验收同时准备系统媒体会话采样与应用内结果落盘，调试连接
  断开后先检查实际进程、播放状态与持久化时钟，再判断业务是否失败。
- 安全锁屏后的前台恢复需要用户解锁。先完成同一轮可自动采集的锁屏场景，再统一
  恢复前台并继续验收，保持一个连续设备会话。临时亮屏设置记录原值并在结束后恢复。
- 冷启动按产品约定验证暂停状态，续播在具备平台音频焦点的条件下执行。自动化
  直接调用用例与真实控件/系统媒体键的覆盖范围分别记录。

- 锁屏验收同时校验系统实际锁定/休眠状态与应用后台生命周期，发送熄屏指令后等待
  状态转换完成再计入结果。每轮文件采样先清理旧结果或校验本轮标识，避免旧数据误判。

## 2026-11-19 — 装饰文字同时约束选文与正文测量

- `SelectionContainer.disabled` 仅约束选择，不能阻止分页器遍历其 RenderParagraph。
  可见装饰应有明确测量边界：保留分页尺寸，跳过内部字形和正文坐标。
- 标记是否属于正文由格式适配器显式声明。已持久化格式保留旧默认规则；新模式
  先证明规范文本、修订、锚点与旧范围一致，再考虑切换正式适配器。
- macOS 的右键会重新选词，跨段选文验收使用既有 Alt 拖动手势，并区分实际指针
  选区与批注菜单回调的覆盖范围。阅读器独立配色与应用主题分别验证。

## 2026-11-19 — 字体形态重置与字重独立验证

- 行内 normal 必须保留为显式字体形态，才能覆盖所属标题、表格和标记的斜体。
  旧格式空字段保持原有 emphasized 规则，计算后的形态不改变正文及稳定范围。
- 斜体预览加载同族普通、粗体、斜体和粗斜体 face，核对实际字形及继承重置；
  不以单 face 的合成效果作为完整字体变体证据。合法 CSS 标识符转义必须经过
  共享解析保护，避免依赖分词丢失覆盖声明。

## 2026-11-19 — 简写按完整声明提交重置

- font 只有在必需尺寸、可选行高和字体族均有效后才提交支持的子属性，省略
  项显式重置；保留原声明的优先级，不把各子属性当作独立的后置补丁。
- 共享 CSS 解析器仅借用依赖的普通声明 AST，按源位置隔离简写的 DartStyle
  副作用；验证非 px 绝对行高、相对行高及相邻规则存活，防止可选样式损坏整份样式表。
- 新简写接入同时核对用户阅读偏好和规范坐标。原文空格不占稳定范围坐标，
  引文长度与规范范围分别计算，继续严格检查旧修订和范围。

## 2026-11-19 — 字体回退区分缺字与未注册名字

- 字体族按完整有序列表计算，显式初始值与缺省状态分开；代码块的基准等宽字体
  不能覆盖行内默认重置。列表标记从所属块取字体，不能从内层文字借字体测量。
- Widget 字体替身会把未注册的字体名映射到 Ahem，不能以这种宽度证明原生
  缺失字体回退。使用已注册但缺少目标字形的子集验证实际后备字形，并与目标
  字体宽度对照；完整缺失字体的原生验收单独保留。

## 2026-11-19 — 正文缓存覆盖直接读取的偏好

- 字体 ID 会决定是否采用出版物 CSS，即使解析出的主题字体相同，正文行为
  仍然不同。缓存键必须包含直接读取的 fontId，不能只依赖 TextTheme 变化。
- 字体切换回归固定主题和后备列表，只更改字体选择，防止其他主题变化意外
  清缓存而掩盖遗漏依赖；用隔离原生宿主补验 Widget 字体替身无法覆盖的情况。

## 2026-11-19 — 装饰线区分计算值与盒树延伸

- text-decoration-line 不按普通继承处理；none／initial／unset 清除所属元素的
  线，不能取消祖先延伸的线。显式 inherit 复制父元素自己的计算值，而不是
  父元素已经叠加的可见线；独立行内盒和 display:contents 分别处理边界。
- 线类型的承载与线型／颜色绘制分开记录，识别简写以校验和提交重置，不把
  尚未绘制的样式当作完整实现。旧格式保留原布尔规则及原规范范围。

## 2026-11-19 — 表格样式先保留所属盒语义

- 单元格样式与内容矩阵保持同一顺序，空单元格仍保留显式零内边距、透明背景
  和无边框；所属盒声明不能因为没有可见绘制而丢失，否则无法覆盖默认值。
- left／right 保留物理语义，start／end 随文字方向；共享规则修正同时验证
  RTL、LTR、初始值、unset 和用户对齐覆盖，避免把新单元格接到错误映射上。
- 背景简写按 CSS 分量解析颜色函数，函数内斜线不能当作背景尺寸分隔符。
  百分比单元格内边距以后续最终表宽为基准，不能用当前视口宽度临时代算。

## 2026-11-19 — RTL 选文修复同时覆盖无装饰正文

- 装饰行框影响 Flutter 的 RTL 选区端点；验证需包含普通段落和旧 text 列表。
  零宽槽必须有有效行高，同时以无槽参考核对多行高、多语种、附标及完整列表
  前缀的字形矩形。保留严格范围校验，避免接受不连续选文。
- `TextRange` 没有值相等实现；兼容性断言逐字段比较章节、修订、起止和版本，
  避免把不同实例误判为旧范围损坏。Widget 平台变体与实际设备验收分别记录。

## 2026-11-19 — 原生表格区分逻辑表宽与可滚动溢出

- 循环百分比内边距不参与固有宽度，使用值引用最终逻辑表宽；溢出宽度不能反向
  参与百分比。自定义约束相等性包含表宽和行基线，防止列宽相同却复用旧布局。
- 干布局、实际布局、命中与滚动边界一起验证；基线实际计算调用子节点的实际
  基线入口，避免干布局与实际布局调试状态混用。绘制边界缓存不能在祖先布局中
  再读取无授权的孙节点尺寸。
- 选择器比较保持源码顺序；跨 Scrollable 的 Offset.infinite 是框架端点信号，
  在 globalToLocal 前处理，不能让 NaN 触发错误端点回退或放宽正文范围校验。

## 2026-11-19 — 条件规则不能只修注册表

- 新条件规则同时贯通解析身份、打印重读、声明级联、计数注册和资源清理；只
  递归查找计数规则会绕过条件或在上游清理时丢失。保持源码顺序与嵌套交集。
- 未支持的媒体特征不能用 not 反转为真。依赖解析器可能接受残缺查询，验证
  类型尾部和操作符；嵌套导入即使位于匹配组也不能升级为合法顶层导入。
- 忽略的条件组验证资源未被读取，并通过真实 worker 核对正文、修订、锚点与
  旧范围；选文回归继续使用真实字体和三尺寸明暗预览。

## 2026-11-20 — 表格间距包含外围与基线

- border-spacing 不只插入列缝；两侧、上下外围和行间也占布局空间，固有尺寸、
  干布局、实际尺寸及首行基线一起更新。百分比内边距仍引用包含间距的逻辑表宽。
- CSS 初始零、HTML UA 默认值、属性提示与作者声明分别处理；百分比间距无效，
  不复用允许百分比的内边距语义。字号重排验证相对间距及旧锚点。
- 布局增加留空后，像素测试须确保取样点在可见单元格内；实际字体和 Ahem 的
  固有宽度差异都要覆盖，不能以视口外背景误判单元格绘制失败。

## 2026-11-20 — 表格跨度与正文行矩阵分离

- 保留 HTML 行组、空 tr 和零 rowspan，再决定实际槽位；不能把空布局行写成
  正文空字符，或因既有提取丢弃空行而让 rowspan 的行组边界失真。
- 超长整数先按十进制位数限幅再解析，列零默认一、行零保留组末语义。元数据
  投影与实际合并绘制分别验收，未参与布局时不能把识别属性记为支持跨行列。

## 2026-11-20 — 跨行选文映射包含框架重放端点

- 跨行盒与后续行在垂直方向重叠，按命中单元格和正文顺序映射前后端点；
  正向通过不足以证明反向正确。Flutter ensureChildUpdated 会重放另一端点，
  该事件同样需要映射，否则 RTL 反向选文可能漏掉首单元格末尾并被严格范围拒绝。
- 合并单元格只连接原正文索引，不复制占用槽位的文字；异常重叠与列数预算在
  分配原生列向量之前检查，保留可读矩阵和原始跨度元数据。
- 公式依赖的固有计算以零子基线估算，实际字体能暴露 Ahem 未显示的偏差。
  追溯具体依赖计算后，分开验证保守估算与最终无裁剪；精确干基线单独保留，
  不把该估算写成所有内容干／实际完全一致，也不放宽普通几何或正文范围检查。

## 2026-11-20 — 空单元格绘制与选文原始偏移分别处理

- empty-cells 的可见性判断区分被折叠的空白和保留空白／NBSP／空流元素。
  隐藏装饰保留几何，用浏览器样本核对旧规范差异，不因空格而删除正文矩阵。
- 阅读锚点可跳过纯空白段落，Selectable 的原始偏移不能跳过；选文映射保留
  实际渲染字符，分页和旧段落索引不随之改变。用保留换行／空格的正反向引文
  验证精确规范起止，保持全文一致与唯一范围校验。
- HTML 的 SelectableText 包装片段不能与直接语义 Text 的空白偏移混算；按实际
  正文后端选择契约，新增原生回归时同时保留 HTML 公式等旧适配器的选文检查。

## 2026-11-20 — 边框可见性不能替代线型身份

- hidden 和 none 都不可见，合并边框的冲突含义却相反；在任何冲突处理之前
  保留完整线型。visible 由线型派生，旧布尔构造映射到 solid／none 以保持兼容。
- 逻辑继承按父元素对应逻辑边取完整线型，而非只复制布尔值；空单元格及无
  可见绘制的边仍通过语义矩阵保留，实际绘制和共享边优先级分阶段验收。

## 2026-11-20 — 共享边冲突保留规范比较顺序

- hidden 与 none 必须先于宽度判断；不可让很宽的 none 压过零宽但有效的线型。
  宽度先于线型，线型先于所属元素，颜色不参与。抑制结果使用零宽仍保留身份。
- 完全同级时保持调用方的块／行内起侧顺序，候选正反输入验证真正的优先级，
  不把数组枚举顺序或颜色当成隐含权重。规则计算和候选收集／绘制分别验收。

## 2026-11-20 — 合并边框收集全部所属盒

- 单元格之外的表格、行／行组和列／列组也能提供冲突候选，不能把所有父级
  线型提前继承进单元格。无可见绘制的 hidden／none 和各级轨道范围都需保留。
- 列组有实际 col 时忽略自身 span，空行组和嵌套表格不扩张外层范围；按紧凑
  区间记录声明列，不在属性投影阶段分配完整网格。读取元数据不得提前移动锚点。
- 新 border-collapse 模式和声明列在共享边几何完成前只保留元数据，不因识别
  关键字就关闭旧边框或清零间距；旧呈现保持，阶段能力在清单中明确区分。

## 2026-11-20 — 跨格边按区间解析并限制扫描工作

- 合并格内部网格线不能因行／列所属盒提供边框而重新出现；候选和跨格遮挡
  都以区间扫描，不按跨度展开矩阵。声明列和结果数量之外还需限制扫描工作。
- 跨行侧边的相邻段可有不同获胜宽度／颜色，用隔离浏览器样本确认逐段行为，
  不把整条侧边错误统一成最大边框。逻辑列顺序随表格方向解释，物理边投影
  与根阅读方向选择分别验证；纯规则完成不代表原生绘制已经接入。

## 2026-11-20 — 外围半边宽用样本核对规范差异

- 共享边取半宽参与单元格几何，跨格侧边按实际相邻段的最大宽度留白。
  CSS 2.2 描述首行侧边加后续溢出，当前 Edge 样本使用所有行列的外围最大半宽；
  受控配置采用当前浏览器行为并明确记录差异，不能只引用旧规范就跳过对照。
  奇数宽度不提前取整，也不保留两套没有实际用途的外围尺寸字段。
- 共享边查询按网格线索引并跳过不相交端点；预算、异常输入和源顺序对应都需
  在原生分配前验证。独立几何推导通过不能替代实际布局、绘制和选文验收。

## 2026-11-20 — 合并表格按真实范围绘制并读取实时选文

- table 自身的合并边框／背景与 caption、外围作者盒分开；只有实际网格、边段
  和尺寸共同通过时才取消旧包装样式。异常结构保留可读正文与旧装饰，不提前
  根据 collapse 关键字关闭边框。尾部声明列用实际浏览器样本确认后裁定，不能
  把元数据中的 col 数量直接当作有单元格覆盖的列数。
- 共享交点按候选强度和所属盒顺序绘制；半透明／透明边需在裁剪内的透明层
  替换后合成，不能叠色或让较弱边透出。空行、奇数宽度及所有方向独立验证。
- 框架可在 onSelectionChanged 后重放嵌套端点；批注不能把该回调缓存当作最新
  文本。动作发生时从同一单层选择委托读取真实文本和范围，保持严格一致校验；
  不从规范文本反推选文来掩盖丢字，也不为读取内容增加一层不必要的选择容器。
- 图片验证等待实际 MemoryImage 解码完成，成功／失败／恢复分别核对颜色和
  几何；导入必须写在 Dart 指令区，格式化失败立即修正后再运行依赖检查。

## 2026-11-20 — 条件语法与属性能力分开判断

- supports 的声明是否有效由统一能力函数决定，布尔层只求值条件结构。普通
  属性名规范化，自定义属性名和字符串保持大小写；复用现有打印器保留 RGBA
  透明度，尾部 !important 不影响被测试声明的有效性。
- 缺失／畸形节点不能通过 not 或布尔短路变成有效真值；完整结构、节点预算、
  嵌套和循环分别验证。尚未覆盖依赖解析器无法表示的语法或未连接实际级联时，
  明确记录阶段边界，不用表达式单测代替页面和资源条件验收。

## 2026-11-20 — 能力查询与实际声明共用值校验

- 已有渲染值解析应直接复用或提取为共享函数，不另写一套近似能力名单。
  全局值、转义、相对单位和无效后置声明用实际 DOM 级联核对，避免只测查询表。
- 尚未评估的属性与已确认无效的值分开；在能力表未齐备、未接入实际条件组的
  阶段，未知不能被 not 或其他真分支转成已支持。文档明确这种保守阶段状态，
  不将其宣称为完整 CSS feature query 语义。

## 2026-11-20 — 能力回调保持级联的规范化输入约定

- 装饰展开器接受共享打印后的值，命名色已转十六进制；能力函数复用时保持
  同一约定。命名色通过完整条件源码验证，不因直接传入未规范化字符串而另写
  色名逻辑，也不能只换成十六进制测试却遗漏原始命名色查询。
- 内部展开器可透传无关声明，能力表则必须先核对精确属性名；相似前缀不能
  被误报为支持。无效宽度、重置混用和数量测试中的其他分量必须有效，避免
  测试因无关无效颜色而偶然通过。

## 2026-11-20 — 条件组边界不能依赖损坏语法的恢复 AST

- 不直接把 csslib 恢复的 supports 头当作有效条件；损坏头可把内部规则提升
  到外层。原始条件与可靠组边界分开保留，按源码位置恢复身份，打印和克隆
  同时验证。MediaDirective 的 span 不包含 @，位置映射必须用实际 AST 核对。
- and／or／not 紧贴括号可能被依赖错当操作符，需验证原始词法分隔，不能让
  未支持函数变为真。条件字符串内的分号／括号和嵌套块不能误当组起点；
  无块头消费后重置语句起点，保留独立后续规则及其声明修复。
- 字重条件同样会经过 DartStyle 强转；借用普通属性解析并按位置恢复，防止
  小数触发异常或作者占位同名属性被误认。资源追踪必须覆盖真假、未知、损坏
  与未闭合条件，证明不匹配组在图片／字体读取前排除，而非读取后才隐藏。

## 2026-11-20 — 名称语法和图片查询不依赖资源状态

- 自定义计数器名称的有效性独立于注册表，条件内可定义该名称；把纯名称校验
  从注册表中分离，避免规则遍历与能力查询形成初始化环。保留作者名称大小写
  和预定义名称规范化，不用注册与否决定语法支持。
- 列表图片查询只验证 URL 语法，不能读取探测文件或把资源可用性当作声明能力。
  查询、简写展开和实际适配器的引用提取共享同一入口，解码和包内限制单独执行。

## 2026-11-20 — 先检查可绘制性再解码装饰资源

- 不可绘制的背景先检查几何，避免先执行图片回调或解码再丢弃；同时验证同图缓存、
  缺失缓存和修改声明恢复。资源链路分层记录，投影优化不能宣称为 EPUB 预处理
  或整个阅读器的按需读取。

## 2026-11-20 — 条件声明的转义同样需要依赖兼容

- 不能只验证普通正文中的转义关键词；条件解析使用不同入口，同一值必须覆盖
  查询、实际级联与真实 worker。按源码位置保护和恢复被依赖拆坏的标识符，
  避免作者占位同名值被替换；保留字符串、函数和词法分隔的拒绝检查。
- 语法解析不等于绘制完成。只把实际承载的长写能力加入查询表，传播边界用的
  display 识别与颜色／线型简写识别不能扩张为完整绘制或布局承诺。

## 2026-11-20 — 图案空隙、相位与绘制预算独立验证

- 边框图案不能只跳过空隙而留下较弱交叉边；在隔离层清除整个获胜区域后
  再画图案，同时检查透明和半透明结果。相位以完整边为基准，只裁掉展开范围，
  不按视口重新分配标记；总标记预算和极细线降级须有实际栅格回归。
- 圆弧在裁剪边缘的抗锯齿覆盖率受栅格器影响，验证相位应比较完整圆点并保留
  有限的镜像边缘容差；不能把所有图案像素都放宽成只验证存在颜色。

## 2026-11-20 — 共用图案但区分合成上下文

- 合并边框的空隙需要清除隔离层中的弱边；普通盒的空隙需要保留背景。共用
  图案几何时显式区分这两种合成方式，四侧以不重叠梯形裁剪并验证半透明角点。
- 绘制缓存的相等性必须包含实际线型，不能只比较原生 BorderSide 的颜色和宽度。
  保留 dimensions、scale 和 isUniform 的真实语义，非矩形和过小形状沿原生边界降级。

## 2026-11-20 — 几何能力按实际渲染范围评估

- 背景几何查询应复用投影检查，并逐属性验证“查询为真可呈现、为假不读取图片”；
  不用资源是否存在判断语法能力。CSS 关键词在所有相关长写统一大小写处理，
  避免 size／repeat 已兼容而 attachment／origin／clip 仍误拒绝。
- 提取已有位置规则时保留轴交换、百分比和降级边界；不能顺便宣称图片简写、
  全局继承或扩展几何已支持。跨 worker 和资源阶段继续核对实际读取轨迹。

## 2026-11-20 — 继承计算值而非成功绘制结果

- 背景显式继承应逐属性读取直接父元素的计算值，不复制已渲染对象；父几何
  不支持时，子元素仍可能继承图片并覆盖为有效尺寸。未声明的中间元素会截断
  非继承属性，不能直接沿祖先寻找最近的声明；!important 优先级也不随值继承。
- 长简写共用初始值，父链按属性迭代和缓存，深链不新增递归；缺图缓存和新一轮
  解析恢复分别测试。UI 背景属于装饰组，投影验收应在对应盒上检查，不误当正文行内字段。

## 2026-11-20 — 线型排序和绘制映射分开

- 合并模型把 inset／outset 映射为 ridge／groove 只影响绘制，不能改动参与
  冲突选择的原始线型。普通盒按物理侧决定明暗，RTL 只改变物理边选择。
- 明暗色阶须保留作者透明度并覆盖黑白极端值；半透明交点检查不能省略。换成
  明暗面后更新准确像素期望，预览必须在测试通过后重新生成，不能用旧截图验收。

## 2026-11-20 — URI 只在明确的解析边界解码

- URL 函数大小写兼容必须发生在 csslib 解析前；函数被错当普通表达式后可能
  已破坏文件名和规则边界，单改回调里的正则不足以修复。
- URI 与字符串 import 的原始表示不同，不能在消费者里无条件去引号。统一
  CSS 解码后用带类型节点记录已解码身份，克隆与打印保持身份，输出以 CSS
  字符串序列化。真实文件名里的引号／反斜杠、CSS 转义协议和百分号单次解码
  都需覆盖；能力查询必须与实际 worker／资源读取共同验证，不能只测 matcher。
