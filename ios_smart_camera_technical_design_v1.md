# iOS 端侧智能摄影 App 技术设计文档（MVP）

**版本：** v1.0  
**面向对象：** iPhone MVP（本地端侧推理优先）  
**模型基线：** Qwen3.5-0.8B（最小多模态版本）


## 1. 文档范围与目标

本技术文档覆盖 iPhone 端 MVP 的完整实现方案：相机采集、图像压缩与预处理、构图/主体/曝光分析、VLM 推理、参数建议生成、拍后调色与裁剪、缓存与埋点、性能优化、测试与发布。

本阶段默认采用“端侧优先、网络可选”的架构：核心拍摄判断链路在本地运行；非关键耗时任务、模型升级和运营配置通过远端下发，但不阻塞拍摄闭环。

产品目标不是替代专业摄影师，而是给普通用户提供‘当前该怎么拍、拍完怎么修’的即时建议，包括曝光补偿、白平衡倾向、焦点建议、裁剪建议、风格 LUT 建议和风险提示。


## 2. 设计原则

低时延：取景态建议必须足够快，用户不能明显感到卡顿；重推理要与 UI、相机采集线程解耦。

可解释：模型输出不能只有一句‘调亮一点’，必须拆解为结构化建议，例如 EV、色温方向、主体位置、裁剪框和置信度。

渐进增强：先做静态单帧分析，再扩展到多帧稳定分析；先做建议，再扩展到自动应用。

端侧安全：用户照片默认不上传；日志、样例和崩溃数据要做脱敏。

可替换：VLM、图像增强链路、LUT 包和质量评分器都通过抽象层解耦，方便后续换模型或切到更大版本。


## 3. MVP 业务边界

包含：实时取景建议、拍后建议、自动裁剪建议、基础风格化 LUT、基础峰值/曝光辅助、结果缓存、模型热更新开关。

不包含：多机位协同、视频连续调色、复杂美颜、RAW 全流程数字暗房、云端相册运营体系、社区分享。

建议采用两个工作模式：① 实时取景模式：偏轻量、偏稳定；② 拍后精修模式：允许更慢但更准确。


## 4. 关键用户流程

流程 A（实时拍摄）：Camera Session 启动 → 低分辨率分析帧抽样 → 预处理 → 端侧 VLM 推理 → 结构化建议生成 → UI Overlay 展示。

流程 B（拍后增强）：用户拍摄完成 → 读取全尺寸照片/处理图 → 视觉辅助算法获取主体、显著区域和候选裁剪框 → VLM 生成增强策略 → Core Image/Metal 应用 LUT、局部参数和裁剪 → 用户确认保存。

流程 C（自动应用）：用户开启 Auto Assist 时，系统按安全白名单自动应用部分参数，例如曝光补偿提示、构图框、LUT 推荐，但不直接改写不可逆原图。


## 5. 总体技术架构

建议采用 6 层架构：Presentation 层、Capture 层、Perception 层、Inference 层、Enhancement 层、Data/Config 层。

Presentation 层：SwiftUI/UIViewController 混合；负责取景 UI、直方图/峰值图、建议卡片、裁剪框与交互。

Capture 层：基于 AVFoundation 建立 AVCaptureSession、AVCaptureDevice、AVCapturePhotoOutput 和视频数据输出；负责手动曝光、白平衡、对焦锁定与拍照回调。[R1][R2][R3]

Perception 层：使用 Apple Vision 做显著性分析、主体区域估计、前景分割或人像分割，为 VLM 提供 ROI 与先验特征。[R4][R5][R6]

Inference 层：封装本地 VLM Runner。MVP 选用 Qwen3.5-0.8B 作为最小多模态基线；通过引擎适配层支持后续升级到 Qwen3.5-2B/4B 或 Qwen3-VL-2B。[R7][R8][R9]

Enhancement 层：基于 Core Image / Metal 执行 LUT、色彩映射、锐化、局部亮度提升、裁剪和导出。[R10][R11][R12]

Data/Config 层：负责本地缓存、埋点、实验参数、模型版本控制、LUT 包管理和远端 feature flag。


## 6. 模型选型与理由


### 6.1 选型结论：MVP 采用 Qwen3.5-0.8B 作为默认模型基线；该模型是 Qwen3.5 系列中最小的 image-text-to-text 版本，0.8B 参数，适合原型验证、任务化微调和轻量端侧实验。[R7][R8]


### 6.2 选型原因：第一，参数规模最小，便于在移动端做量化与内存控制；第二，Qwen 官方仓库明确给出 Qwen3.5 支持 llama.cpp 的 text & vision 路径，并说明 Apple Silicon 侧可用 mlx-vlm 路线，说明生态可落地。[R7]


### 6.3 现实判断：对 iPhone 来说，Qwen3.5-0.8B 仍然不是‘零成本模型’，必须配合 GGUF/量化、图像分辨率下采样、较短输出 token、串行/限频调度，才能把首帧时间和持续发热控制在可接受范围。


### 6.4 升级路径：若 0.8B 在画面审美判断上不足，可升级到 Qwen3.5-2B；若希望更强原生视觉能力，也可评估 Qwen3-VL-2B，但要接受更高内存与更慢推理。[R8][R9]


### 6.5 模型职责边界：VLM 负责语义理解与美学建议，不直接承担所有经典视觉任务；主体框、显著图、分割、曝光直方图等优先由确定性算法提供，再由 VLM 做综合决策。这能显著降低幻觉与时延。


## 7. 端侧推理方案


### 7.1 推理引擎抽象：定义 `VisionModelRunner` 协议，屏蔽底层实现。初版优先接 llama.cpp 移动端封装；保留对其他本地运行时的适配能力。


### 7.2 输入策略：实时模式不喂完整全分辨率画面，只取分析帧（例如长边 448~672）+ 可选 ROI；拍后模式再提高到更高分辨率。


### 7.3 Prompt 设计：模型输出必须采用 JSON Schema，避免自然语言松散回答。建议字段包括 `scene_type`、`subject_bbox`、`exposure_ev_suggestion`、`wb_shift`、`crop_rect`、`lut_id`、`reason`、`confidence`。


### 7.4 限频策略：实时模式采用 1~2 FPS 分析，而不是每帧都跑；只有当取景构图、亮度或设备姿态变化超过阈值时才触发新一轮推理。


### 7.5 输出治理：对模型结果做 rule-based 后处理，例如 EV 范围裁剪、色温建议映射、低置信度降级、异常 JSON 自动重试一次。


## 8. 图像预处理与视觉辅助


### 8.1 相机分析帧与拍摄帧分离：取景建议使用视频数据输出的小图，最终保存使用 AVCapturePhotoOutput 的高质量照片输出，避免 UI 分析影响成片质量。[R2]


### 8.2 显著区域：Vision 的 saliency 可用来做自动裁剪候选框和 ROI 缩小；其官方用途之一就是 auto-cropping。[R4][R5]


### 8.3 主体分割：对于人像场景可优先做人像分割；对于更通用前景主体，可评估 foreground instance mask / subject lifting 路线，以便在拍后进行局部增强和背景弱化。[R6][R13]


### 8.4 统计特征：在进 VLM 前先计算亮度直方图、高光占比、阴影占比、边缘密度、肤色区域占比、水平线倾斜等规则特征，作为额外上下文嵌入 prompt。


### 8.5 裁剪候选：同时生成 rule-of-thirds、center crop、saliency crop、subject-leading-space crop 几种候选，由 VLM 选最优或排序。


## 9. 参数建议系统设计

建议参数分三类：拍摄前建议、拍摄时风险提示、拍后增强建议。

拍摄前建议：取景角度、主体位置、背景干扰、逆光风险、建议切换镜头。

拍摄时建议：曝光补偿、对焦建议、白平衡倾向、是否等待更稳的画面。

拍后增强建议：LUT 编号、强度、裁剪框、阴影/高光调整、局部清晰度、是否保留天空细节。

为避免用户困惑，MVP 只展示 1~3 条最高价值建议，并附带一句解释。


## 10. 调色与后处理实现


### 10.1 LUT：建议用 Core Image 的 CIColorCube / CIColorCubeWithColorSpace 实现 3D LUT 映射，LUT 文件本地化存储，可按风格包热更新。[R10]


### 10.2 基础调整：曝光、对比度、饱和度、色温、阴影/高光使用 Core Image 或 Metal shader 执行；需要高吞吐时优先走 Metal。[R11][R12]


### 10.3 裁剪：裁剪结果必须保留原图可回退信息。导出时存储操作链参数，而不是直接覆盖原始资产。


### 10.4 峰值与辅助线：可在实时预览中叠加曝光斑马纹、构图网格、水平仪；这些模块与 VLM 推理解耦，优先使用本地实时图像算子。


## 11. iOS 模块拆分

建议拆成以下 Swift Package / Module：`CameraCore`、`VisionAssist`、`ModelRuntime`、`AestheticEngine`、`EditingPipeline`、`ExperimentKit`、`TelemetryKit`。

`CameraCore`：封装 session、权限、设备能力、拍照和视频帧输出。

`VisionAssist`：封装 Vision 请求、显著图、分割、ROI、几何修正。

`ModelRuntime`：封装模型加载、量化、prompt 构造、JSON 解析、失败降级。

`AestheticEngine`：把规则特征与 VLM 结果融合成最终建议。

`EditingPipeline`：LUT、裁剪、局部增强、导出。

`ExperimentKit`：灰度开关、远端配置、阈值动态下发。


## 12. 线程模型与性能预算

主线程只负责 UI 与必要状态同步；绝不在主线程做模型推理或大图滤镜。

相机采集队列独立；Vision/统计特征队列独立；VLM 推理队列串行；后处理可开并发但要受热控制器限制。

建议首版性能目标：实时建议刷新间隔 500~1200ms；拍后增强首结果 1.5~4.0s；单次连续拍摄 3 分钟内不出现严重掉帧。

内存预算建议：模型 + KV cache + 中间图像总占用需被硬限制；若超阈值，则自动降分辨率、缩短输出、暂停二次分析。

应实现热管理状态机：Normal / Warm / Hot 三档。进入 Hot 后自动降低分析频率并停用重型滤镜预览。


## 13. 数据结构与接口建议

输入对象 `FrameAnalysisInput`：frame_id、timestamp、orientation、preview_image、roi、histogram_stats、device_state。

模型输出对象 `PhotoGuidanceResult`：scene_type、suggestions[]、crop_rect、lut_id、score_before、score_after_estimation、confidence、debug_reasoning(optional, internal only)。

编辑参数对象 `EditRecipe`：lut_id、lut_strength、exposure_delta、temperature_delta、highlights_delta、shadows_delta、crop_rect、local_masks。

远端配置对象 `RuntimeConfig`：model_variant、max_tokens、analysis_fps、heat_policy、feature_flags。


## 14. Prompt 与输出协议

系统提示应固定：告诉模型它是摄影指导助手，只能输出 JSON，不要输出额外解释。

用户输入建议由三部分组成：① 压缩图像；② 结构化统计特征；③ 当前模式（实时/拍后）。

输出协议要有版本号，例如 `schema_version=1`，便于后续兼容。

示例输出：`{scene_type:'portrait_backlit', exposure_ev_suggestion:+0.3, wb_shift:'warmer', crop_rect:[...], lut_id:'soft_film_01', confidence:0.81}`。

对非法 JSON、缺字段和异常值要做严格校验。


## 15. 可靠性与降级策略

模型加载失败：降级为纯规则引擎，只提供曝光、水平和构图基础建议。

JSON 解析失败：自动重试一次；仍失败则只展示规则建议，不阻塞拍摄。

设备发热：降低分辨率、降低推理频率、暂停拍后即时预览。

低电量模式：关闭重型拍后增强预览，只保留结果导出。

内存告警：释放中间缓存、缩短上下文、回收旧模型实例。


## 16. 埋点与评估体系

线上核心指标：拍摄会话时长、建议曝光被采纳率、LUT 应用率、裁剪采纳率、首结果时延、热降级触发率、崩溃率。

模型指标：建议一致性、JSON 合法率、低置信度占比、场景分类准确度、用户主观评分。

图像质量离线评估：建立内部样本集，按场景分层（人像、风景、夜景、食物、宠物、逆光、室内），比较‘原图 vs 建议后结果’。


## 17. 安全、隐私与合规

默认端侧处理，原图不上传；只有用户显式开启诊断上传时，才上传脱敏样本。

日志中禁止写入完整照片内容，只记录哈希、尺寸、机型、耗时、错误码和聚合统计。

模型 prompt 中不携带用户身份信息；如将来接入云端，需要单独设计数据留存和撤回机制。

对于含人像的分割/主体识别，仅用于本地增强，不应用于身份识别。


## 18. 测试计划

功能测试：相机权限、前后摄切换、曝光锁定、白平衡锁定、拍照、裁剪、LUT 应用、导出。

兼容性测试：不同 iPhone 芯片代、不同镜头能力、不同系统版本、横竖屏、暗光/逆光/高动态范围场景。

性能测试：首帧时延、持续推理、内存峰值、热量增长、电量消耗、后台切前台恢复。

鲁棒性测试：模糊画面、过曝、极暗、遮挡、多人、无主体、快速移动场景。

可用性测试：建议是否清晰、是否可执行、是否打扰用户。


## 19. 版本计划

V0：只有规则引擎 + Vision ROI + LUT 后处理，不上 VLM。

V1：接入 Qwen3.5-0.8B，完成实时建议和拍后建议闭环。

V1.5：增加模型热更新、更多风格包、场景化 prompt、自动应用安全白名单。

V2：评估更大模型、更多局部编辑、个性化审美偏好学习。


## 20. 风险与结论

最大风险不是‘能不能跑’，而是‘跑起来后是否又慢又热、建议是否真的有价值’。

因此 MVP 的关键不在追求一次性做满，而在于：小模型 + 规则先验 + 严格结构化输出 + 明确降级。

综合现有 Apple 框架能力与 Qwen3.5/Qwen3-VL 生态，做出一个可运行、可测试、可扩展的 iPhone MVP 是可行的；但商业化前必须经过大量真实场景的性能与审美验证。[R1][R4][R7][R9][R12]


## 附录 A. MVP 关键模块与推荐技术栈


## 参考资料

- [R1] Apple Developer. AVFoundation Overview / AVFoundation Documentation.
- [R2] Apple Developer. AVCam: Building a Camera App.
- [R3] Apple Developer. AVCaptureDevice / Exposure / Focus / White Balance documentation.
- [R4] Apple Developer. Cropping Images Using Saliency.
- [R5] Apple Developer. VNSaliencyImageObservation / salientObjects.
- [R6] Apple Developer. Vision framework documentation; GenerateForegroundInstanceMaskRequest / person segmentation related APIs.
- [R7] Qwen Team. GitHub - QwenLM/Qwen3.5. Quickstart and local-use notes indicating support in llama.cpp (text & vision) and MLX-VLM on Apple Silicon. 2026.
- [R8] Hugging Face. Qwen3.5 collection page and Qwen/Qwen3.5-0.8B model card (model type, 0.8B parameters, intended use, context length). 2026.
- [R9] Hugging Face. Qwen3-VL collection page (2B / 4B / 8B / 32B variants) for future upgrade path. 2025.
- [R10] Apple Developer. CIColorCube / CIColorCubeWithColorSpace.
- [R11] Apple Developer. Core ML documentation.
- [R12] Apple Developer. Metal Overview / Metal Performance Shaders.
- [R13] Apple Developer. Applying visual effects to foreground subjects / subject lifting related materials.
注：本文件为技术设计文档，不等同于最终代码实现说明书。落地时建议与 PRD、性能基准报告、模型评测报告一起维护。
