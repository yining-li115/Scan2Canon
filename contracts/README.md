# 交接契约 v1

`semantic-request.schema.json` 和 `semantic-result.schema.json` 由
`python/src/scan2canon/contracts.py` 生成。Swift mirror 位于 `Scan2CanonCore`。
两端测试读取相同的 `fixtures/`；样例仅验证序列化，不含真实模型或推理结果。

- URI 由未来的传输/存储适配器解析；不假定另一台设备可以读取本地绝对路径。
- ID 与 revision 必须匹配；语义结果、跟踪参考和实际模型版本不得混用。
- `source_to_canonical` 是 4×4 行序列化的刚体变换，作用于列向量。
- unknown 尺度用 null，不擅自填 1。语义矩阵不承担尺度归一化。
- `unresolved` 不带矩阵或 canonical 标签锚点；`proposed` 不是用户确认。
- `up_only` 可以包含计算用完整基底，但未确定的正面不能以已确认方式展示。
- schema 检查字段形状，Python/Swift 的运行时检查额外验证旋转合法性与状态。
- Swift 解码后必须调用 `SemanticResult.validate(for:)`，完整展示前还需 readiness 检查。
- 破坏兼容性的更改升级 schema_version，并修改两端及 fixtures；不可静默更改方向约定。
