# 模块与交接

## 产品边界

第一版处理单个已扫描的刚性实例。用户先扫描登记，随后选择实例启动跟踪；
真实物体移动时坐标轴、名称和类别标签随之移动。暂不实现操作指导、
自动部件标注、多个物体同时跟踪、未扫描实例泛化跟踪或非刚性形变。

功能不等于一级标签页：底部菜单只有“我的物体”和“新建扫描”。
用户从物体库打开已扫描的具体实例后，才看到该物体的跟踪工具入口；
跟踪尚未实现时不可启动，不能仅因模型已生成就把 tracking 标记为可用。

## 模块输入输出

| 模块 | 输入 | 输出 | 负责人 |
|---|---|---|---|
| 引导采集 | 相机、可用传感器、目标范围 | 原始采集目录与 manifest | 1 |
| 重建及主体提取 | 采集包 | 带版本的模型、纹理、尺度状态、质量报告 | 1 |
| 识别与类别确认 | 模型、照片、类别目录、用户选择 | 名称、类别、适用规则 | 2 |
| Canonicalization | 模型、证据、类别规则、用户校准 | 固定坐标变换、确认状态、对称性、标签锚点 | 2 |
| 跟踪参考准备 | 模型及必要采集资料 | 参考资产及 reference→source 转换 | 1 |
| 实时跟踪 | 已选参考、实时相机 | 时间戳、source→camera 位姿、有效/丢失状态 | 1 |
| 交互展示 | 实时位姿、语义变换和标签 | 附着的坐标轴、标签与跟踪状态 | 1，2 验证语义 |
| 资产保存/加载 | 上述产物 | 按实例 ID 与模型版本关联的资产 | 1，2 定义语义字段 |

类别确认与 canonicalization 目前共用一个 `SemanticService` 外部边界。
类别检索、新建类别、规则维护和用户确认交互均尚未实现；不要把模型产生的候选自动标记为 confirmed。
类别规则描述方向约定；实例变换必须通过这个实例的证据确定。
新增类别需要建立或选择规则，不能仅新增一个名称就宣告 canonicalization 完成。

## 依赖与坐标

`App / UI → Scan2CanonCore ← 原生和存储适配器`。
`SemanticService → Python contracts`；具体模型只在 Python runtime 绑定。
不在领域层导入 ARKit、RealityKit、数据库或模型 SDK。优先接通一个真实实现后再考虑第二个。

跟踪参考可以与语义分析并行准备；不能为了等 canonicalization 阻塞 tracking 开发。
模型坐标 source 是双方共同参照，不重写原始模型。矩阵按行序列化，作用于列向量：

```text
p_canonical = T_canonical_from_source × p_source
p_camera = T_camera_from_source(t) × p_source
T_camera_from_canonical(t) = T_camera_from_source(t) × inverse(T_canonical_from_source)
```

如 tracker 使用独立 reference 坐标，则通过 `referenceToSource` 显式转换。
Translation 和标签锚点沿用模型单位；`meters_per_unit` 单独记录，不能混入刚体旋转矩阵。
如果原生适配器使用米，须在适配器边界明确处理单位并验证，尺度未知不可默认为米。

## 资产生命周期与展示

扫描成功不等于可跟踪。保存重建结果后，分别准备语义结果和跟踪参考。
`RegisteredObject.validateForFullOverlay()` 只在语义完整确认、模型版本一致且参考存在时通过。
这是数据一致性检查，不保证设备能运行 tracker；运行时仍须检查文件、API/硬件能力和初始化结果。
提出方向、仅确认上方、方向未确定都是合法中间状态，但不能进入已确认完整坐标轴展示。
未来审阅 UI 必须明确表现这些状态；不擅自给对称物体建立唯一正面。

失去跟踪立即撤下失效标注；重新定位成功后使用新位姿恢复。不用上一次位姿假装持续跟踪。
标签锚点附着于物体三维坐标，屏幕坐标在展示时计算。
从错误中恢复时保留原始输入与已完成阶段，具体取消、重试、持久化尚待适配器实现。

## 实现顺序

1. 双方用同一刚性非对称实例验证：成员 1 跟踪及基础显示，成员 2 语义方向与审阅。
2. 接 Apple 原生采集、重建和主体提取；绑定真实模型与参考文件。
3. 接资产存储、语义交接、用户确认，贯通两个功能。
4. 实测物体/手机运动、遮挡后恢复、重新打开 App；记录延迟、姿态抖动、恢复时间。

## 当前扫描实现

成员 1 的扫描路径已接入：`RegistrationView → ScanCoordinator → AppleCaptureController / AppleReconstructionService`。
视图只发送操作、显示状态；Apple 会话及权限放在原生适配器，文件操作在独立的
`Scan2CanonStorage.LocalScanStore` actor 中。`AppRuntime` 是唯一装配入口。
扫描记录 ready 仅表示 SDK 完成模型输出并成功登记文件，不表示语义已确认、背景已清理干净或 tracking 可用。
扫描页通过独立的 ScanRecord 保存采集生命周期；暂不提前实现完整 AssetRepository 的语义/跟踪持久化。
具体操作、恢复行为与设备验证步骤见 [scanning.md](scanning.md)。

尚未选择 tracking 算法、语义模型、部署/传输方案和类别数据集。
Apple 采集 API 与跟踪 API 分别验证，不以重建可用推定动态跟踪可用。
