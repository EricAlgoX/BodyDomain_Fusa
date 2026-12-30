# CANoeCAPL

## 1.1 · AutoFI 双通道故障注入

下载或克隆整个分支，使用 CANoe 13 打开 [AutoFI.cfg](testTFS/CANoe%20Config/AutoFI.cfg)。请保留目录结构，仅在双通道 **Simulated Bus** 下运行。工程已包含网关、系统变量和测试面板，无需再次导入。

1. 编译 CAPL，确认 CAN1、CAN2 均为模拟总线。启动测量后，在 AutoFI 面板确认「就绪」为 1、Master 已开启。
2. 在「灯光与车身信号」页找到 LowBeamSwSts。物理值填 1，持续时间填 3000 ms，输入后按 Enter，点击「应用」。在 Trace 查看 CAN2 的 0x121 和 0x122。点击「恢复」可提前交还控制。
3. 「车门信号」可独立设值。「阻断与停发」可按报文暂停转发。「CRC 与计数」分别控制 0x121 和 0x120，支持 CRC 干扰、计数冻结和跳变。测试结束后点击「全部恢复」，再停止测量。

v1.3 生成器配置了 9 条转发路由、23 个普通信号和两条 CRC-8/SAE-J1850 保护规则。面板采用四页紧凑布局。详见[报文映射](testTFS/CANoe%20Config/AutoFI/Mapping.csv)和[保护规则](testTFS/CANoe%20Config/AutoFI/Protection.json)。0x122 在 CAN2 直接观察，无需回传。

通信验证使用 CANoe 13.0.117 的 Simulated Bus。近光灯状态和故障历史由教学模型提供，不能用于实车验收。CRC 干扰和信号修改分别触发，严格时序用例需逐帧核对。

[原工程 Body1080.cfg](testTFS/CANoe%20Config/Body1080.cfg) 和[原有说明](testTFS/README.md)保留。旧 testFI 专属用例、固定周期、车窗延迟及专用监控指标请使用原工程。两个入口请分别运行。
