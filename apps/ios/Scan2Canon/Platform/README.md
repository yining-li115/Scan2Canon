# 原生实现位置

`AppleCaptureController` 使用 ObjectCaptureSession，供 SwiftUI 的 ObjectCaptureView 展示。
`AppleReconstructionService` 使用 PhotogrammetrySession 输出 reduced USDZ，启用物体遮罩。
二者实现 `Scan2CanonCore` 接口，由 `Composition/AppRuntime.swift` 显式装配。
存储实现位于独立的 `Scan2CanonStorage` target，使用原子 JSON 记录和不可覆盖的模型版本目录。

跟踪参考准备、实时 tracking 和语义传输尚未接入。

先验证 API/设备要求与最小真实案例，不复制样例框架、不默认加入第三方 SDK。
相机权限、文件访问、错误、取消、后台切换、跟踪丢失和恢复必须由对应适配器处理。
