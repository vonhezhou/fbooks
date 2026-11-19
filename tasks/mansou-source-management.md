# Mansou 服务器源管理待办

整理日期为 2026-11-19，依据前次评估及本地 Mansou 协议与服务端实现整理。
状态为待实施，NUC 部署版本的接口覆盖待核对。总体优先级以
[阅读器待办](reader-feature-backlog.md)为准：前置核对和第一阶段为 P1，
第二、三阶段为 P3；各阶段均须完成对应交付验证，再推进下一阶段。

## 目标与入口

在「书源 → Mansou 服务器 → 管理源」提供独立管理页面，支持大量漫画源和小说源
的筛选与维护。沿用现有主题、共用弹窗和手机、平板、桌面响应式布局。

搜索范围保存本机搜索偏好；管理页中的启停、收藏、订阅及账号操作写入服务器，
影响连接同一服务器的其他客户端。页面显示服务器名称与操作作用范围。

## 协议依据

以下路径均以 `/api/v1` 为前缀。

| 能力 | 漫画源 | 小说源 |
| --- | --- | --- |
| 完整列表 | `GET /sources/metadata` | `GET /novels/sources`，同时返回订阅 |
| 启停 | `PUT /sources/{sourceKey}/enabled` | `PUT /novels/sources/{id}` |
| 收藏 | `PUT /sources/{sourceKey}/favorite` | `PUT /novels/sources/{id}/favorite` |
| 批量操作 | 客户端逐项调用并汇总结果 | `POST /novels/sources/batch`，支持启用、停用、删除 |
| 添加与更新 | `GET /sources/available`、`POST /sources/install` | `POST /novels/sources/import`、刷新订阅 |
| 删除 | `DELETE /sources/{sourceKey}` | `DELETE /novels/sources/{id}` |
| 订阅维护 | `/source-repository` 的增删改与刷新接口 | `/novels/subscriptions` 的增删改与逐订阅刷新接口 |
| 账号与配置 | `/sources/{sourceKey}/auth`、`cookies`、`settings` 及交互回调 | `/novels/sources/{id}/account`、`login` |

Bearer Token 可操作业务资源，包括源管理；当前协议未提供细粒度权限 scope。
漫画源设置支持 `input`、`select`、`switch`、`callback`，回调可能返回消息和确认弹窗。
WebView 登录当前声明为 `unavailable/unsupported`，账号入口按实际能力呈现。

契约与实现位置如下。

- [OpenAPI](../../venera/venera_web/packages/contracts/openapi.yaml)
- [漫画源接口](../../venera/venera_web/apps/server/src/routes/sources.ts)
- [源仓库接口](../../venera/venera_web/apps/server/src/routes/sourceRepository.ts)
- [小说源接口](../../venera/venera_web/apps/server/src/routes/novels.ts)
- [访问鉴权](../../venera/venera_web/doc/auth.md)

## 实施前核对

- [ ] 核对 NUC 实际部署版本、认证方式及各类管理接口覆盖，记录可用与缺失能力。
- [ ] 以完整管理元数据建模，保留禁用源、能力受限源、收藏、版本及服务端提供的
  健康信息。现有搜索列表存在能力和启用状态过滤，管理列表需要独立读取。
- [ ] 在现有书源注册与能力装配基础上提供独立管理接口，经 Provider 注入，
  复用 Mansou HTTP 和安全凭据边界。

## 第一阶段 — 日常管理

- [ ] 添加「管理源」入口和独立页面，提供漫画／小说、名称、启用状态和收藏筛选。
- [ ] 展示完整源列表与服务端健康信息，区分未知、访问受限和疑似失效等状态。
- [ ] 支持单源启用、停用、收藏，以及批量启用和停用。
- [ ] 漫画批量请求汇总逐项结果，部分失败时保留失败项和原操作目标供重试。
- [ ] 修改成功后刷新管理列表与搜索可用源，校验当前搜索选择并反馈失效来源。

验收覆盖空列表、大量源滚动、筛选、全部／部分选择、请求失败、部分成功重试、
Token 失效及多个客户端修改后的刷新。切换搜索范围与服务器启停分别验证。

## 第二阶段 — 安装、更新与订阅维护

- [ ] 漫画源支持查看可用源、安装、更新及卸载，展示服务端提供的版本和更新信息。
- [ ] 小说源支持规则导入、单个及批量删除，显示导入结果与失败原因。
- [ ] 支持漫画源仓库和小说订阅的新增、编辑、删除及刷新。
- [ ] 卸载和删除确认中显示目标源及服务器，遵循内置源保护与下载繁忙等服务端限制。

验收覆盖无更新、导入失败、重复操作、刷新失败、下载任务阻止卸载，以及订阅变化
后的列表和搜索刷新。验证服务端失败原因可见，已有本地书籍及阅读位置可继续使用。

## 第三阶段 — 源账号与动态设置

- [ ] 按能力展示账号状态、支持的登录方式和退出入口。
- [ ] 漫画源接入密码／Cookie 登录、Cookie 导入清理和动态设置表单。
- [ ] 处理设置回调返回的消息、确认弹窗与响应接口，覆盖取消和失败重试。
- [ ] 小说源接入账号查询、登录与退出，按返回的字段描述收集输入。
- [ ] 复用既有凭据与日志保护约定，防止 Token、密码和 Cookie 出现在日志和错误详情中。

验收覆盖无需登录的源、不支持的登录能力、错误凭据、登录过期、退出、设置校验失败、
回调取消及网络失败。明确区分服务器认证和具体源账号认证。

## 交付验证

- [ ] 按阶段补充 HTTP 契约及关键状态回归，覆盖失败、重试与来源实例隔离。
- [ ] 在 390／800／1280 宽度检查明暗主题、长名称、长列表、软键盘和弹窗操作。
- [ ] 使用测试用源或隔离服务器验证真实写操作，记录 NUC 只读核对与写操作的实际范围。
- [ ] 完成对应阶段的真实服务与移动端验收，分别记录已验证和待补的平台。
- [ ] 实现交付前执行 `flutter analyze`、`flutter test`，记录结果和提交引用。

现有阅读功能与平台验收安排见[阅读器待办](reader-feature-backlog.md)，整体能力与
里程碑见[路线图](../docs/roadmap.md)。
