# 车身域双通道仿真与故障注入

从 [CANoe Config/AutoFI.cfg](CANoe%20Config/AutoFI.cfg) 进入工程。本文以 CANoe 13、Simulated Bus 和当前教学 DBC 为准。适合先手动操作，再对照 Trace 阅读 CAPL。文中的时限、CRC 参数和功能策略只描述本模型。

## 1. 先跑通自动落锁

1. 保持目录结构。首次克隆后若没有 Logging 目录，先在根目录创建它。打开配置，确认使用 Simulated Bus，设置实时仿真倍率 1，编译所有 CAPL 节点并开始测量。确认 testMode::SimMode 为 0，清除 AutoFI 上的故障。
2. 在车辆仿真的“四门与尾门”页关闭五个触点，等“状态有效”为 1、“上锁抑制”为 0。回到常用操作，开启点火，车速填 0 并按 Enter，点击解锁。
3. 在 Trace 同时查看 CAN1 和 CAN2，筛选 0x000、0x001、0x002。先确认 CAN2 的 LockingState.LockState 为 1。依次输入 15、16，每次保持至少半秒。15 时仍解锁，16 时应看到 0x002 的 LockState 变为 0。
4. 保持 16 再手动解锁，观察是否保持解锁。降回 15 再升到 16，应再次落锁。单纯降速或关点火不会自动解锁。

### 车速到底看哪里

| 观测点 | 含义 | 如何验证 |
|---|---|---|
| testNS::Velocity | 操作员希望模拟的车速，0～200 km/h | 车辆面板输入框，按 Enter 提交 |
| CAN1 → RawEngineStatus.RawVelocity | SIM_Engine 实际发出的原始车速 | 车辆面板三位车速数字框 LCDControl127，或 Trace 的 CAN1 0x000 |
| CAN2 → EngineStatus.Velocity | 网关处理后到达模拟 BCM 的车速 | Trace 或 Graphics 的 CAN2 0x000 |
| CAN2 → LockingState.LockState | 模拟 BCM 的实际锁态 | 车辆图锁图标和 0x002，0 已锁、1 解锁 |

例如把车速设为 10，在 AutoFI 对 S22 做单信号固定值覆盖为 30。CAN1 及车辆面板车速应保持 10，CAN2 应为 30。若点火开启、五门全关有效且已解锁，首次越过阈值会触发上锁。解除后 CAN2 回到 10，锁态保持。若阻断报文，接收侧可能仍显示旧值，应核对帧时间戳。

## 2. 工程如何运行

```text
车辆面板 → 系统变量 → SIM_Engine / SIM_Console → CAN1 原始请求
                                                  ↓
                                         AF_Tx 转发或注入
                                                  ↓
车辆反馈 ← 反向转发 0x002/004/006 ← CAN2 ← SIM_Doors 处理请求
                                   └── 0x122 近光反馈直接在 CAN2 观察
AF_Rx、Trace、Graphics 和 Logging 用于观察与记录
```

CAN1 和 CAN2 是两条独立模拟总线。同一个 ID 在两个通道上代表不同观测点。DBC 定义字节如何解释，CAPL 决定何时发送、是否接收和如何响应。系统变量用于面板交互和内部状态，不会自动成为总线报文。

- **正常通信**　没有故障时 AF_Tx 仍负责路由。AutoFI::Master 控制故障操作许可，关闭时会复位故障。停用整个 AF_Tx 节点会中断跨通道转发。
- **仿真模式**　testMode::SimMode 设为 1 时，当前脚本会停止相关仿真及网关业务。这个变量不会改变 CANoe 硬件连接或切换真实总线。
- **观察结果**　先看发送端，再看网关输出，最后看 BCM 的反馈。请求成功发出不代表功能已经执行。涉及故障测试时，每次先复位上一项并确认正常帧恢复。

## 3. 逐个目录学习

| 目录 | 文件与职责 |
|---|---|
| [CANoe Config](CANoe%20Config/) | AutoFI.cfg 组织网络、节点、面板及系统变量。AutoFI.stcfg 保存会话状态。AutoFI.vsysvar 提供 AutoFI 变量定义，已有变量时避免重复导入。 |
| [DBC](DBC/) | RawTFS.dbc 描述 CAN1，testTFS.dbc 描述 CAN2。先找 BO_ 报文行，再看 SG_ 信号位置、长度、比例和枚举。testTFS.ini 为配套设置。 |
| [Simulation](Simulation/) | 正常信号源、模拟 BCM、车辆图显示逻辑。按下表顺序读。 |
| [Common](Common/) | DemoCRC.cin 提供教学 CRC8 计算，供正常发送和接收检查调用。 |
| [FaultInjection](FaultInjection/) | AF_Tx.can 负责双向路由、信号修改和报文故障。FI_CRC.cin 为保护计算辅助文件。Mapping.csv 对照 P 编号、S 编号及信号位置，Protection.json 记录方向和保护参数。改表后需核对 CAPL 与面板是否同步。 |
| [Monitoring](Monitoring/) | AF_Rx.can 观察注入状态、监测错误并记录事件。灯光是否接受请求由模拟 BCM 判断。 |
| [Panels](Panels/) | VehicleSimulationPlus.xvp 负责车辆操作与显示，AutoFI.xvp 负责故障操作。Bitmaps/Body 存放图形资源，Bitmaps/CompanyLogo.png 是公司标志。 |
| Logging | 运行产生的日志。启用 AutoFI::LogEnable 后检查 Events_*.csv 及 BodyFI_*.blf。CSV 用于定位事件，逐帧分析应打开同次 BLF。该目录由 Git 忽略。 |

### Simulation 文件阅读顺序

1. [SIM_Engine.can](Simulation/SIM_Engine.can)　找 engineTick 和 swmTick。前者每 100 ms 发动力和完整性演示帧，后者每 20 ms 发近光请求。
2. [SIM_Console.can](Simulation/SIM_Console.can)　从 LockButton、UnlockButton、WindowRequest 跟到 output。contactsTick 每 100 ms 发五门触点。回程接收窗位和门位，门反馈超过 350 ms 未更新时标记无效。
3. [SIM_Doors.can](Simulation/SIM_Doors.can)　从 EngineStatus、LockingRq、WindowRq 和 CAN2.0x005 读接收逻辑。重点看 lockCycleDone、门状态有效条件、防夹及看门狗。
4. [LightReceiver.cin](Simulation/LightReceiver.cin)　由 SIM_Doors 包含。检查近光请求的 CRC、计数及超时，决定是否更新灯态和故障状态。
5. [BodyView.cin](Simulation/BodyView.cin)　由 SIM_Console 包含。bvRefresh 将反馈、窗位和灯态转换为图形索引，同时刷新本地演示动画。

## 4. 报文速查

按 [Mapping.csv](FaultInjection/Mapping.csv) 找网关目标。P 表示报文，S 表示信号。以下 ID 均为十六进制，名称采用 CAN2 侧定义。

| ID | 名称 | 方向 | 对照内容 |
|---|---|---|---|
| 0x000 | EngineStatus | CAN1 → CAN2，P8 | S21 点火、S22 车速，100 ms |
| 0x001 | LockingRq | CAN1 → CAN2，P7 | 手动上锁 0、解锁 1 |
| 0x002 | LockingState | CAN2 → CAN1，P6 | 中央门锁反馈 |
| 0x003 | WindowRq | CAN1 → CAN2，P5 | 0 松开、1 升窗、2 降窗，附障碍检测位 |
| 0x004 | WindowState | CAN2 → CAN1，P4 | 窗位与上次防夹结果 |
| 0x005 | DoorContacts | CAN1 → CAN2，P0 | 低五位依次为左前、右前、左后、右后、尾门，1 开 |
| 0x006 | DoorFeedback | CAN2 → CAN1，P1 | 低五位为识别门位，位 5 有效、6 禁止上锁、7 未关报警 |
| 0x120 | IntegrityDemo | CAN1 → CAN2，P3 | 教学 CRC 和计数监控，独立于近光控制 |
| 0x121 | SWM_LightReq_01 | CAN1 → CAN2，P2 | B0 CRC8，B1 低四位计数，B2 位 0 为 S13 近光请求 |
| 0x122 | BCM_LightSts_01 | CAN2 本地观察 | 位 0～4 依次为左灯、右灯、当前故障、历史故障、请求有效 |

## 5. 再做三组手动实验

### 门未关与上锁抑制

点火开，车速 0，解锁后打开左前门。等 0x005 低位为 1，0x006 应为 0x61。点击上锁，核对 0x002 仍为 1。升至 16，0x006 应变成 0xE1。关闭最后一扇门后，反馈回到 0x20，下一个有效动力帧触发自动落锁。打开已锁车辆的模拟触点不会自动解锁。

0x000 和 0x005 各自有 300 ms 监控。动力超时会使模拟点火失效，触点超时会保留旧门位并禁止上锁。超时后各自连续收到 3 帧有效数据才恢复。门位无效时不能单凭车图认定门已关闭。

### 车窗及防夹

点火开、障碍关闭，从窗位 0 连续短按降窗 5 次，再打开障碍并按升窗。0x003 的动作帧应包含升窗和障碍位，0x004 应显示位置从 5 退至 7、PinchResponse 为 1。关闭障碍再次升窗，位置变为 6。按下和松开会产生不同请求，查 Trace 时要看动作帧。

当前仅有一个车窗通道，0 全关、15 全开，防夹反向移动两格并限制在 15。没有模拟真实电机、夹力和机械行程。

### 近光请求与通信故障

点火开，车速 60，关闭远光。打开近光，确认两个通道都有 20 ms 的 0x121，CAN2 的 0x122 在无历史故障时应为 0x13。两侧灯态共享同一个控制决定。车速在这里是测试条件，模型没有按 60 km/h 单独切换灯光策略。

- 正常发送使用教学 CRC8，对 B1、B2 计算，计数 0～15 循环。它没有使用 Data ID，不能直接等同于 AUTOSAR E2E Profile 1。
- 检查错误时保持上次灯态，连续 3 帧异常确认故障。100 ms 未收到长度正确的请求会触发超时。连续 3 帧正常后恢复，历史位保留。有效且无当前故障时将 testNS::ClearLightDtc 写 1 可清除历史。这是内存标志，未实现 UDS 诊断。
- 验证 CRC 异常关灯时，第一帧关灯就必须 CRC 错误，计数继续更新。120 ms 对应 6 个发送周期，需逐帧核对 CAN2 的请求、灯态和故障位。手动先关灯再使能故障可能提前送出有效关灯帧。只有断流证据时只能判定超时场景。

第三页远光、转向、双闪以及第四页后视镜、雨刮和洗涤仍是本地动画，不能作为总线功能验证证据。

## 6. 常见问题与维护边界

| 现象 | 检查顺序 |
|---|---|
| 输入车速后数字不变 | 确认测量已启动、输入已提交、SimMode 为 0，再查 CAN1 的 0x000 是否每 100 ms 更新。新版数字框直接读 RawVelocity，旧 MON::RawSpeed 不再作为它的数据源。 |
| CAN1 正常，CAN2 没有请求 | 检查 AF_Tx 是否启用、报文是否被阻断、方向及 DLC 是否匹配。 |
| 操作按钮和车图不同 | 先查请求，再查控制器反馈与有效位。覆盖、阻断或功能抑制都可能造成差异。 |
| 图形窗口容易混读 | 并列添加 RawVelocity、Velocity、LockState，用各自的纵轴和同一时间轴。观察变化前先确认所选通道。 |
| 合并后变量丢失 | 核对配置中的命名空间、面板绑定及 CAPL 引用，重新编译。不要直接丢弃另一方的系统变量配置。 |

仿真侧维护正常发送、模拟接收、反馈和车辆面板。故障注入侧维护 AF_Tx、AutoFI 面板及路由。新增报文时双方先约定通道、ID、DLC、周期、位布局和保护规则，再核对监控与反馈。不要在仿真侧并行发送同一条 CAN2 请求。

当前 .gitignore 忽略 Logging 和 *.cbf。CBF 是编译产物，联调前用源码重新编译。需要隔离测试时复制整个工程，保持目录间相对路径。本文只描述仿真环境，不能替代实车通信矩阵、诊断规范或功能验收标准。

