# Body1080 双通道仿真工程

打开 CANoe Config/Body1080.cfg。保持 Online Mode、Simulated Bus、Animated with factor 1。当前工程只针对软件仿真，未配置实车或硬件发送。testMode::SimMode 是应用层开关，不能替代 CANoe 的总线模式检查。

[工程学习教程](工程学习教程.md) | [车身测试 34 条](Test%20Files/车身域手动测试用例.txt) | [工具自检 17 条](Test%20Files/仿真工具自检用例.txt) | [完整性联调](Test%20Files/IntegrityDemo.md)

## 报文方向

| ID | CAN1 / RawBus / RawTFS.dbc | CAN2 / CAN / testTFS.dbc | 方向 |
|---|---|---|---|
| 0x000 | RawEngineStatus | EngineStatus | 1 → 2，仅点火支持 SIGMOD，整帧支持 BLOCK、周期 |
| 0x001 | RawLockingRq | LockingRq | 1 → 2，SIGMOD、BLOCK |
| 0x002 | RawLockingState | LockingState | 2 → 1，门锁反馈 |
| 0x003 | RawWindowRq | WindowRq | 1 → 2，SIGMOD、BLOCK、延时 |
| 0x004 | RawWindowState | WindowState | 2 → 1，车窗反馈 |
| 0x005 | RawDoorContacts | DoorContacts | 1 → 2，100 ms，五路触点独立覆盖或整帧阻断 |
| 0x006 | RawDoorFeedback | DoorFeedback | 2 → 1，门位、有效、禁止上锁、门未关报警 |
| 0x120 | RawIntegrityDemo | IntegrityDemo | 1 → 2，教学计数与校验 |

Trace 打开 Channel 列，以渠道和 ID 一起筛选。CAN1 上的业务输入加 Raw 前缀，CAN2 保留原始接口。Data、Graphics 的 NormalSpeed 取自 MON::RawSpeed，BusSpeed 对应 CAN2。在 Data 查看 NormalSpeed、TxSpeed 和 BusSpeed。故障面板只显示注入参数、计数及使能状态。阻断时显示可能保持最后值，用时间戳或帧数判断新鲜度。

## 五个节点

- Simulation/SIM_Engine.can 和 SIM_Console.can 生成正常输入。SIM_Doors.can 只从 CAN2 接收业务输入，保留原有 testFI::EngineTimeout 和 RecoveryFrames 作为只写状态输出，供原面板读取。
- FaultInjection/FI_Manager.can 按上表单向转发，接收时检查方向和长度。正常状态随上游帧转发。固定周期使用最近输入重新调度，上游输入过期 300 ms 后停止使用缓存。SIGMOD 和 BLOCK 互斥，TIMING 可独立启用。延时请求只缓存最后一次有效操作。
- Monitoring/MON_Manager.can 监听两路总线，不发业务报文。MON_Events.cin 记录事件，Monitor_Integrity.cin 检查 CAN2 的完整性。Common/DemoCRC.cin 只提供计算函数。
- 0x120 为自定义教学格式。计数故障后网关按最后发送值继续递增并重算校验，因此恢复后两侧计数可有固定相位差。需要逐字节对照时重新测量建立基线。该适配器假定上游计数正常，不适合直接透传未知整车 E2E 协议。

## 记录和计时

Logging 中每次测量生成 BodyFI_*.blf 和 Events_*.csv。CSV 第一列为仿真毫秒，channel 0 表示工具控制，1 和 2 表示观测通道或对应 ECU 状态。CSV 只记录关键变化，完整逐帧信息以 BLF 为准。计时使用 timeNowInt64()。

- MON::RawFrames、BusFrames 只统计各自的 0x000。BusGapUs 为 CAN2 最近两帧间隔。ForwardUs 为 CAN2 收帧时距最近 CAN1 帧的时间，重定时期间不能作为单帧网关处理延迟。
- LockResponseUs 从 CAN2 首次观测到已解锁、点火开启、车速大于 15 的帧，到上锁反馈为止。需先收到解锁反馈，测试期间避免手动上锁。包含通信和模型处理时间，不能直接当作 ECU 内部检测时间或 FTTI。
- INTERVAL_US 记录下游节拍显著变化，THRESHOLD_TO_LOCK_US 记录上述门锁响应。DOORS_TIMEOUT 是模拟 Doors 的内部状态，真实项目需要替换为可观测依据。

## 历史样本（车速改写功能已移除）

BodyFI_020.blf 及 Events_20261220_225420.csv 中，CAN1 正常车速 10，CAN2 注入 30 后 118 微秒观察到上锁反馈。阻断 3 帧产生约 400 ms 间隔，CAN2 固定周期段为 500 ms，复位后回到 100 ms。车窗请求 CAN1 至 CAN2 相差 200.118 ms。计数冻结与 CRC 错误各检测 3 帧。原有 28 条手动用例全部保留，新增 3 条双通道用例；本次未逐条执行完整用例集。


车窗防夹仿真见[工程学习教程第 11 节](工程学习教程.md)。车辆仿真面板设置模拟障碍，信号异常第 1 页的 04 可覆盖 PinchDetected。0x004 回传位置和上次防夹反馈。

Body1080.cfg 默认使用[车辆仿真 Plus](Panels/VehicleSimulationPlus.xvp)。[早期布局示意](Test%20Files/BodyViewPreview.png)与[第 13 节](工程学习教程.md)说明了测试信号和本地演示的区别。四门与尾门已接入总线，详见[第 14 节](工程学习教程.md)。近光已接入总线，其他灯光、镜面及雨刮仅演示。[HTML 原型](Test%20Files/VehicleDesign.html)仍可独立打开。

[近光灯仿真接口](近光灯仿真接口.md) 说明 0x121、0x122、网关转发和故障恢复。近光请求必须由故障注入网关持续转发，未配置 0x121 路由时会超时。
