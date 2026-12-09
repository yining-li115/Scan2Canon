# Scan2Canon

一个物体、两个功能：扫描登记；实时跟踪并展示随物体移动的坐标轴和语义标签。

**当前已接入扫描功能的第一条路径：** Apple 原生引导采集 → 本机照片重建 →
USDZ 保存 → 物体列表与详情页内交互式 3D 查看/导出。取消、失败和重启后保留采集资料；
已完整结束采集的记录可以重试重建。实际扫描质量需要支持的真机验证。
分类、canonical pose、跟踪参考准备和动态 tracking 尚未实现。
没有第三方模型、服务器或 GPU 依赖。测试样例不代表真实扫描资产。

## 目录与负责人

| 位置 | 内容 | 负责人 |
|---|---|---|
| `apps/ios/Scan2Canon/Features/Registration/` | 扫描与登记界面 | 成员 1 |
| `apps/ios/Scan2Canon/Features/Registration/ScanDetailView.swift` | 当前物体的预览、导出与后续工具入口 | 成员 1 |
| `apps/ios/Scan2Canon/Composition/` | iOS 实现选择与依赖装配 | 成员 1 |
| `apps/ios/Scan2Canon/Platform/` | Apple 采集与重建适配器 | 成员 1 |
| `packages/Scan2CanonCore/` | 领域接口及独立的 Foundation 本地存储 target | 双方 |
| `python/src/scan2canon/semantic/` | 识别、类别规则与 canonicalization 的语义边界 | 成员 2 |
| `python/src/scan2canon/runtime.py` | Python 模型适配器的唯一装配入口 | 成员 2 |
| `contracts/` | 版本化交接格式、schema 与两端共用测试样例 | 双方 |
| `docs/architecture.md` | 模块输入输出、依赖方向、下一步实现顺序 | 双方 |

Python 是语义实现的工作边界，不代表已决定云端部署或 HTTP 通信。
实时相机、跟踪和展示循环属于 iOS，不经过 Python。
App 使用黑色与荧光绿主题。底部菜单为“我的物体”和“新建扫描”；
跟踪属于已扫描物体详情页的后续工具，不是独立首页入口，目前明确显示为尚未开放。

## 打开与检查

用 Xcode 打开 `apps/ios/Scan2Canon.xcodeproj`。最低部署版本暂设 iOS 18；
采集前同时检查 ObjectCaptureSession 和 PhotogrammetrySession 的 isSupported。
模拟器可以查看界面，但扫描按钮禁用；真实采集与重建必须在支持设备上验证。
真机签名 Team、Bundle ID 可在 Xcode 中配置；仓库不写入个人签名信息。

```sh
uv sync --locked
uv run ruff check .
uv run ruff format --check .
uv run mypy
uv run pytest
swift test --package-path packages/Scan2CanonCore
xcodebuild -project apps/ios/Scan2Canon.xcodeproj -scheme Scan2Canon \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath apps/ios/DerivedData CODE_SIGNING_ALLOWED=NO build
```

schema 由 Python 契约生成：`uv run python scripts/export_contracts.py`。
修改契约后，双方都需通过同一份 fixtures，且必须维护版本兼容规则。
手机中的采集与模型位于 `Documents/Scans/<实例 UUID>/`，可从“文件”App 或 Finder 文件共享查看。
导出的开发测试资料可放在忽略的 `local-data/`，不得提交凭据。
操作步骤、存储结构和真机验收见 [扫描功能说明](docs/scanning.md)。
