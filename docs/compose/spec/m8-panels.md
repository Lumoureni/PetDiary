---
feature: m8-panels
status: delivered
updated: 2026-12-18
source: feature/m8-panels
---

# M8 派生面板批量实现（P-01~P-22 + TD-02 + TD-05）

## Report

**What was built** — M8 派生面板批量落地：22 个面板（P-01~P-22）按 S2.4 契约实现/升级/补齐（含 P-01/03/05/09 契约升级、P-04/07/08/13/14/19/22 新建、P-11 真实设置持久化、P-21 宠物编辑），迁移重组为 `lib/panels/` 四域文件；22 个入口全接线（注册型走 PanelRouter，带参型直调），P-08 月份切换联动账本总额/占比/列表，P-04/07/21/22 新入口接通。一并偿还 TD-02（设置列表滚动容器，「帮助与反馈」可滚动可见）、TD-05（金额分存储）；补齐 H-02 未读红点与消息行跳转、S-01③ 品类默认预测档、账号注销/退出登录闭环回登录页（M-07④）。测试从 1 项增至 56 项（Store 变更 API/金额分/预测/消息水位 + 四域面板行为断言）。

**Verification** — `flutter analyze`：5 issues 全部 PRE-EXISTING lint、0 新增；`flutter test`：56/56 全绿；`flutter build apk --debug`：构建成功（JAVA_HOME=toolchain/jdk）。独立评审轮 1 出 7 项 critical（注销不回登录/消息红点缺失/预测缺品类默认档/编辑预填丢精度/两处规格过度约束/一处骨架偏差），轮 2 复评确认 7 项全部闭环、无新增 critical（余 2 项 minor 边缘 + 1 cosmetic，见 Journey log）。

## [S1] Problem

一期 30 项 P0 中有 **18 项**依赖二级界面（添加待办/记录/账单、萌宠管理、提醒设置、隐私与数据、库存提示等），而冻结设计稿只有 14 屏、无任何二级页。《02 产品定义》§11.3 与《03 技术研发方案 v1.7》§7 已确立「派生面板」为唯一解法（复用设计稿 star-msg 底部面板 / star-lit 居中弹层两种骨架）。**勘误（2026-12-18 实测）**：03 §13 记 M8「未开始」已过时——`actions.dart` 实有 15 个面板函数且入口大多已接线；真正缺口是 **8 个缺失面板**（P-04/07/08/13/14/19/22 及 P-21 接线）与 **4 项契约升级**（P-01/03/05/09 字段与校验不足），另有 TD-02 遮挡与 TD-05 金额精度两项直接相关债务。本 feature 交付这些缺口与升级。

### S1.1 本次开发自主裁量的决策（goal 模式声明）

| 决策点 | 选定 | 理由 |
|--------|------|------|
| T-9 派生面板方案 | **接受**（正式关闭 T-9） | 唯一能同时满足「视觉严格还原（不新增页面）」与「核心闭环完整」的解法；不接受则 18 项 P0 无处承载 |
| 是否建后端 | **不建**，纯本地 + 预留 `ApiClient` | 依 03 v1.7 §0.2/§1.4 最新用户决策（2026-12-15~18）：「本地数据 + 预留接口」；M11 接口接入属二期 |
| TD-05 金额分存储 | **随本批偿还**（在账本面板落库前迁移） | 避免 P-05/P-07 在浮点债务上新增写入 |
| P-22 协议全文 | 用**结构完整的占位稿**（标注「以正式发布版为准」） | T-8 法律全文需用户授权，不擅自出具定稿 |
| 开发范围 | M8 全量 22 面板 + TD-02 + TD-05 + Store 变更 API + 回归测试 | 「开始开发」对应路线图中唯一未开工的大项（M8） |

### S1.2 上游依据

- 《02 产品定义方案》§7.2 面板清单 P-01~P-22、§9.1 P0 验收标准、§11.3 派生弹层规范、§4.3 各功能降级说明
- 《03 技术研发方案 v1.7》§7 派生弹层规范与 §7.4/§7.5 已实现/待实现状态、§14 TD-02/TD-05/TD-09
- 《04 界面图层设计规范》§7.3 两种弹层模式（模式 A 底部面板 / 模式 B 居中弹层）与 V-1~V-8 硬约束

## [S2] Design

### S2.1 面板骨架与组件复用（强制）

两种骨架只用现有组件，不新增视觉元素（V-3）：

- **模式 A · 底部面板**（`ZySheet`，源自 star-msg）：遮罩（点击关）→ 底部圆角容器 + 拖动条 → 标题行（左标题 + 右 ×）→ 内容区 → 快捷标签（可选 `ZyChips`）→ 工具栏（可选：左图标 + 右主按钮）→ 主按钮（`ZyButton` 胶囊）。适用 P-01~P-13、P-15~P-22。
- **模式 B · 居中弹层**（`ZyDialog`，源自 star-lit）：遮罩 → 居中圆角卡片 → 标题 + 说明 → 按钮组（主 + 次）。适用 P-14 账号注销确认。
- 表单组件只用 `ZyField`（文本输入）、`ZyChips`（单选标签组）、`ZyRow`（列表项）、`ZyDivider`、`ZyEmpty`、`ZyButton`，及 store 复用的开关样式（记录页手环开关同款）。**禁止自创弹窗、对话框、新页面**（V-1/V-2）。
- 设计稿未定义的操作（如保存成功后的瞬时反馈）统一 Toast（V-2）。
- 动态数据只覆盖既有文本槽位，不新建视觉层（03 §3.4）。

### S2.2 Store 变更 API（T1 交付，面板唯一写入口）

面板**不得直接增删 `Store` 字段**，统一调用 `store.dart` 公开变更方法（内部负责变更 + `notifyListeners()` + 持久化 save）。**实现口径（2026-12-18 评审勘误）**：落地签名以 `store.dart` 为准——沿用既有位置参数（`addTodo(title, time, {petName, planTime, repeatRule})`、`addBill(title, category, amountCents)`、`addInventory(name, unit, qty, dailyUse, {link})`）+ 可选命名参数扩展；金额一律 int「分」。下表为目标形态语义：

```
// 待办
void addTodo({required String title, required String petName, required DateTime planTime, String repeatRule}) // 无/每天/每周/每N天
void setTodoDone(String id, bool done)
void updateTodo(String id, {String? title, String? petName, DateTime? planTime, String? repeatRule})
void removeTodo(String id)
// 记录
void addRecord({required String category, required String title, required String detail, DateTime? date})
void removeRecord(String id)
// 账单（金额一律“分”）
void addBill({required String title, required String category, required int amountCents, DateTime? date})
void removeBill(String id)
// 宠物
void addPet({required String name, required String breed, required String birthday, String? weight, String? avatarPath}) // 首只自动默认
void updatePet(String id, {...同上可选字段})
void removePet(String id)
void switchDefaultPet(String id)   // M-03 切换后首页状态卡同步
// 资料与设置
void updateProfile({String? nickname, String? city, String? avatarPath})
void updateReminderSettings({TimeOfDay? remindTime, int? advanceDays, String? doNotDisturb, bool? enabled}) // 持久化
// 库存
void addInventoryItem({required String name, required String unit, required double quantity, double? dailyUsage, String? orderUrl})
void updateInventoryItem(String id, {...})
void consumeInventory(String id, double delta)  // delta>0 为消耗；数量不可为负；写 consumable 日志
void removeInventoryItem(String id)
// 账号
String exportAllJson()   // 全量业务数据 JSON（宠物/待办/记录/账单/消耗品）
void resetAccount()      // 清空本地数据并回未登录态（注销）
```

### S2.3 金额以分存储（TD-05）

- `Bill.amountCents: int` 为唯一真值；展示层格式化为两位小数（`¥ 1,286.50`）；`toJson/fromJson` 同步为 `amount_cents`。
- 月度总额、分类占比、环比（`lastMonthTotal`）全部按分整数计算后再格式化，杜绝浮点累加误差（02 §9.1 L-01「总额与账单列表合计一致」）。
- 输入层接受「元」两位小数，提交时转分；非法金额（非数字 / 超两位小数 / 负数）字段级提示（L-04①）。

### S2.4 面板行为契约

**现状标注**（2026-12-18 实测）：🟢=已有需按契约升级（P-01/03/05/09 字段校验不足、P-11 只读占位、P-17 缺编辑/取整展示）；🔴=缺失需新建（P-04/07/08/13/14/19/22）；🟠=已有仅需接线（P-21 首页状态卡入口）。其余（P-02/06/10/15/16/17/18/20 及 diet/health/mood/filter）已实现，本次仅随迁移保持行为不回归。

入口触发：**注册型面板**（P-01/02/03/05/06/09/10/11/12/15/16/17/20）一律 `PanelRouter.open(context, panelId)`；**带参面板**（P-04/07/08/13/14/18/19/21/22）由调用方直调其函数（P-08 返回所选月份）。字段标注 * 者必填，缺失时**面板不关闭且定位到错误字段**（H-10② 等）。提交成功 Toast + 面板关闭 + 列表/统计即时刷新；失败保留已填内容（内测无网络层，落库失败即异常路径）。

| 面板 | 入口 | 字段与校验 | 落库与反馈 | 验收依据 |
|------|------|-----------|-----------|---------|
| P-01 添加待办 | 首页「添加一个新的待办事项」 | 类型*（洗澡/喂食/驱虫/疫苗/体检/其他）、宠物*（默认当前）、时间*、重复周期（无/每天/每周/每 N 天） | `addTodo`；今日待办数 +1 | H-10①②③⑤ |
| P-02 全部待办 | 首页「查看全部」 | 按日期分组未来 7 天待办；行内勾选 | `setTodoDone`；分组与计数同步 | H-11 |
| P-03 添加记录 | 记录页「添加一条记录」 | 分类*（洗护/散步/就医/饮食/其他）、时间*、宠物*、备注、照片（可选，内测仅占位不上传） | `addRecord`；时间线与概览即时更新 | R-04①②③⑤ |
| P-04 记录详情 | 记录页时间线项 | 只读详情（分类/时间/内容/宠物），底部「删除」（次按钮，二次确认） | `removeRecord` | R-03④ |
| P-05 添加账单 | P-06 内「+」 | 金额*（元，≤2 位小数，>0）、分类*（粮食/医疗/用品/其他）、名称*、时间 | `addBill`（转分）；总额/占比/列表三者同步 | L-04①②③ |
| P-06 全部账单 | 账本页「查看全部」 | 时间倒序列表（名称/分类/金额两位小数/时间），顶部「+」进 P-05 | 只读 + 入口 | L-03①②③④ |
| P-07 账单详情 | 账本页账单项 | 只读详情 + 「删除」二次确认 | `removeBill`；三者同步 | L-03 |
| P-08 月份选择 | 账本页「12月」胶囊 | `ZyChips` 近 12 个月单选 | 选中后总额/占比/列表同步刷新 | L-05 |
| P-09 添加萌宠 | 我的「添加萌宠」 | 名称*、品种*、出生日期*、体重、头像（占位） | `addPet`；首只自动默认；列表新增 | M-04①②③④ |
| P-10 萌宠编辑 | 我的萌宠卡 / 「管理」 | 同 P-09 可编辑 + 「设为默认」+「删除」（二次确认，最后一宠不可删） | `updatePet`/`switchDefaultPet`/`removePet`；首页状态卡同步 | M-03②③④ |
| P-11 智能提醒设置 | 我的「智能提醒」 | 提醒开关、提醒时间、提前天数（1/3/7）、免打扰时段（起止） | `updateReminderSettings` 持久化 | M-05①②（③④属通知调度，二期） |
| P-12 隐私与数据 | 我的「隐私与数据」 | 列表项：数据导出 → P-13；账号注销 → P-14 | 入口 | M-07 |
| P-13 数据导出结果 | P-12 内 | 生成 `exportAllJson()` 全量 JSON，文本域展示 + 「复制」按钮 | 导出内容含宠物/待办/记录/账单/消耗品 | M-07①②（文件下载属二期，内测以复制/展示交付） |
| P-14 账号注销确认 | P-12 内 | ZySheet（含输入框）：输入确认文案「注销」* 才可点确认（模式 B 无输入插槽，偏差已批准，见 Journey log） | `resetAccount()` 清数据回登录页 | M-07③④（⑤服务端能力，二期） |
| P-15 帮助与反馈 | 我的「帮助与反馈」 | 常见问题列表（占位 3 条）+ 反馈输入框* + 提交 | 提交 Toast（本地留痕 `Store.feedback`） | M-08 |
| P-16 编辑资料 | 我的「编辑资料」 | 昵称*、城市、头像（占位切换） | `updateProfile` 持久化 | M-01①②③ |
| P-17 库存提示（列表） | 首页「去补充」/ 四宫格「库存提示」 | 列表：名称/当前数量/单位/预计可用天数（**向上取整**；日均=手动>14 日均>品类默认；无数据显示「暂无预测」）；行内「记录消耗」；行点击 → P-19；顶部「+」→ P-18；「去补充」→ 订单链接 | `consumeInventory`；预测重算；减至 0 置灰提示「已用完，去补充」 | S-01①②③④、S-03①②③④ |
| P-18 新增消耗品 | P-17 内「+」 | 名称*、单位*、当前数量*、日均消耗量、订单链接（格式校验） | `addInventoryItem` | S-02①②③ |
| P-19 消耗品编辑 | P-17 列表项 | 名称/单位/数量/日均可编辑；订单链接（可选；若填须合法 URL；保存后识别平台名：淘宝/京东/拼多多等——对齐 02 §9.1 S-02②/S-04「链接可选」） | `updateInventoryItem`；链接非法保存失败并提示 | S-03④、S-04①②③ |
| P-20 消息提醒列表 | 首页铃铛 | 列表：库存提醒/周期提醒条目（本地生成，来源=库存 ≤5 天与待办到期），未读红点；行点击跳对应面板 | 只读聚合 | H-02 |
| P-21 宠物资料编辑 | 首页宠物状态卡 | 名称*、品种*、出生日期*（年龄自动计算）、体重（选填，对齐 02 §9.1 M-04②「体重与照片可选」）、头像（占位） | `updatePet`；状态卡与「养宠第 N 天」一致 | H-03①②③ |
| P-22 协议全文 | 登录页《用户协议》/《隐私政策》 | 全文文本域（占位稿，页眉标注「占位稿，以正式发布版为准」） | 只读 | A-02③ |

S-03⑤「网络失败回滚」、S-05「唤起电商 App」属二期（TD-03/M11）；本期「去补充」点击仅打开链接文本校验后的系统提示（不引 url_launcher 依赖），记入 Out of Scope。

### S2.5 TD-02 设置列表滚动

我的页设置列表（6 项：智能提醒/多人共养/隐私与数据/手环联动/退出账号/帮助与反馈）改由 `SingleChildScrollView` + 底部导航占位（导航高度 + 安全区）承载，保证「帮助与反馈」可滚动可见、可点。**不改画布、不新增图层、不改 04 冻结的 125 节点与 6 项设置口径**（03 §7.5）。

### S2.6 文件与模块划分

现状：15 个面板函数位于 `actions.dart`（与 ZyChips/ZyRow/ZyDivider/ZyEmpty/zyToast 共处）。本 feature 将各域面板**整体迁出到新文件并升级**，T6 收尾时从 `actions.dart` 删除被替代函数：

```
lib/
├── panels/                 # 新增目录（M8）
│   ├── panel_router.dart   # PanelRouter.open(context, id) 注册表（T1）
│   ├── p_core.dart         # P-01~P-08 全量（迁移+升级+新建）（T2）
│   ├── p_pet_profile.dart  # P-09/P-10/P-15/P-16/P-21 全量（T3）
│   ├── p_settings.dart     # P-11~P-14 全量（T4）
│   └── p_inventory.dart    # P-17~P-20/P-22 全量（T5）
├── store.dart              # +变更 API +birthday +amountCents（T1，唯一共享写文件）
├── actions.dart            # 仅保留共享组件；被替代面板函数由 T6 删除
└── screens.dart            # 入口接线（T6，唯一共享接线文件）
test/
├── widget_test.dart        # 既有 14 屏 spec 基线（保持通过）
├── store_test.dart         # T1：变更 API/金额分/预测算法/导出注销单测
├── panels_core_test.dart   # T2
├── panels_pet_test.dart    # T3
├── panels_settings_test.dart # T4
└── panels_inventory_test.dart # T5
```

并行纪律：T2~T5 各自只写自己列的文件（可在自己文件内完整实现本域面板，含从 actions.dart 迁移来的同名函数新版本）；`store.dart`/`actions.dart`/`screens.dart` 仅 T1/T6 动（T1 允许为编译兼容做最小调用点修正）。

### S2.7 测试边界

- 单测（`store_test.dart`）：增删改持久化往返、金额分格式化与合计一致性、库存预测（向上取整、优先级、无数据）、注销清空。
- Widget 测试：每面板可打开、必填校验不关闭面板、提交后面板关闭且 Store 变更被列表/统计读到；P-14 确认文案门槛；TD-02 我的页可滚动到「帮助与反馈」并点击。
- 回归（T6）：`flutter analyze` 既有 5 条 lint 视为 PRE-EXISTING 不新增；`flutter test` 全绿；`flutter build apk --debug` 可构建。
- 不做：真机通知触发、电商 scheme 唤起、网络失败路径（无网络层）。

## [S3] Out of Scope

- 后端 / 云同步 / 真实短信 / 推送通道（TD-03、M11 二期）
- 繁星 4 屏功能（M12）、LOGO 替换（M9/T-1）
- 画布与 spec 管线改动（视觉层一律走 Ardot → extract.js 流程，本 feature 零视觉层变更）
- 协议/隐私法律定稿（T-8）、内测白名单（T-7）
- url_launcher/电商唤起（S-05）、照片真实上传（R-04⑤ 上传链路）

## Tasks

- [x] T1: 工程地基 — Store 变更 API（S2.2 全签名）+ Pet.birthday/年龄自动计算 + 金额分迁移（TD-05）+ PanelRouter 骨架 + TD-02 设置列表滚动 — acceptance: `store_test.dart` 覆盖 S2.2/S2.3/S2.5 行为并通过；我的页可滚动至「帮助与反馈」；`flutter analyze` 不新增问题（covers: S2.2 S2.3 S2.5）
- [x] T2: 核心闭环域 `p_core.dart`（P-01/03/05 契约升级 + 新建 P-04/07/08，迁移 P-02/06 与记录筛选） + `panels_core_test.dart` — acceptance: 按 S2.4 契约可开可提交，满足 H-10/R-04/L-04/L-03/L-05 验收（covers: S2.4）(depends: T1)
- [x] T3: 宠物与资料域 `p_pet_profile.dart`（P-09 升级含出生日期 + P-10 升级设默认/删除 + P-15/16 迁移 + P-21） + `panels_pet_test.dart` — acceptance: 满足 M-04/M-03/M-01/H-03/M-08 契约，年龄由出生日期自动计算（covers: S2.4）(depends: T1)
- [x] T4: 设置与隐私域 `p_settings.dart`（P-11 真实设置持久化 + P-12 迁移 + 新建 P-13/14） + `panels_settings_test.dart` — acceptance: 满足 M-05/M-07 契约；P-14 需输入「注销」才可确认并清数据回登录（covers: S2.4 S2.2）(depends: T1)
- [x] T5: 库存与杂项域 `p_inventory.dart`（P-17/18/20 迁移升级 + 新建 P-19/22） + `panels_inventory_test.dart` — acceptance: 满足 S-01~S-04/H-02/A-02③ 契约；预测向上取整与优先级正确；订单链接校验与平台识别正确（covers: S2.4）(depends: T1)
- [x] T6: 收尾 — `actions.dart` 删除被替代函数、`screens.dart` 全入口接线（含 P-04/07/08/21/22 新入口）、PanelRouter 注册、`flutter analyze/test` 全绿、debug APK 可构建 — acceptance: 22 个入口全部开面板而非 Toast（保留既定降级 Toast：第三方登录/手环/繁星等）；既有 14 屏 spec 测试与新测试全绿（covers: S2.1 S2.7）(depends: T2 T3 T4 T5)
- [x] T7: 独立评审 — acceptance: 三维结论（合规/正确/一致）出具，critical 项闭环

## Journey log

- 【勘误】03 v1.7 §13 将 M8 记为「未开始」，但 `actions.dart` 实有 15 个面板函数（showAddTodoSheet 等）且 screens.dart 入口大多已接线。规格已从「从零实现 22 面板」修订为「补齐 8 缺口 + 4 升级 + 迁移重组」。教训：动工前先实测代码现状，不能只信文档的里程碑状态。
- 【独立评审轮 1（2026-12-18）】7 项 critical：①P-14/P-12 注销与退出不回登录——已修（main.dart 舞台改由 store.loggedIn 派生，退出/注销自动回登录页）；②P-20 缺未读红点与行跳转——已修（store.buildMessages 统一消息源 + messagesSeenCount 水位 + 铃铛红点 + 行点击跳 P-19/P-02）；③预测缺品类默认档——已修（predictedDays 三级：手动>14 日均>品类默认，inventoryHint/lowestStock 收敛同口径）；⑥编辑预填丢精度（6.25→"6.3"）——已修（_fmtQty 尾零裁剪保精度）；④⑤ P-19 订单链接* / P-21 体重*——规格过度约束，与上游 02 §9.1（S-02② 链接可选、M-04② 体重可选）冲突，已按上游勘误为选填；⑦ P-14 骨架偏差——模式 B（star-lit）无输入插槽而 M-07③ 要求输入确认文案，批准用 ZySheet 承载并在契约注明。验证：analyze 0 新增、56/56 测试全绿、debug APK 构建通过。
- 【复评轮 2（2026-12-18）】7 项 critical 全部确认闭环，总结论通过。遗留 P3 跟进项（不阻塞交付）：①未读水位按条数比较且 resetAccount 不归零 messagesSeenCount（极端序列下新账号可能继承旧水位吞红点）——建议改已读 ID 集合水位并在注销时归零；②有日志但 14 天总消耗为 0 时 dailyUse14 返回 0 被当作无数据落入品类默认档（可能高估天数）——建议 null/0 区分；③退出账号双重 logout（幂等无害）。
