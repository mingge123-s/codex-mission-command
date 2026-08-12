# 分队难度判定与模型路由

## 固定默认路由

用户已为任务式指挥指定以下默认路由：

| 难度 | 创建任务时的 `model` | 创建任务时的 `thinking` | 速度要求 |
| --- | --- | --- | --- |
| 默认（全部正式分队） | `gpt-5.6-terra` | `max` | Fast |
| 严格例外 | `gpt-5.6-sol` | `high` | Fast |

用户在某一行动或分队命令中明确指定模型或推理强度时，该次明确命令优先。不得为了节省费用、填满并发或模型暂时不可用而自行降档或换成近似模型。

`Terra/max` 是所有正式分队、发布分队和内部 Subagent 的强制默认，不是三档中的中间选项。不使用 Luna 路由。Sol/high 仅是极少数例外。

## 难度判定

创建每支正式分队前，分别评估以下五个维度，并在共同态势和 OPORD 中记录一句判定依据：

1. **范围**：单一小成果，还是多个模块/系统的组合成果；
2. **歧义**：路径明确，还是需要探索根因、方案比较或关键假设；
3. **耦合**：单文件/局部边界，还是跨模块、跨服务、共享状态或多人集成；
4. **验证负担**：已有确定验证，还是需要设计测试、端到端复现、红队或长期证据；
5. **风险**：是否涉及安全、隐私、迁移、生产、不可逆操作、重要外部交付或高代价错误。

分类规则：

- **所有常规难度**：无论简单、中等或一般高风险，均使用 Terra/max；难度只影响范围、验收和风险控制，不改变默认模型。
- **严格例外**：必须满足下述 Sol 例外条件，并具有非空 `SOL_EXCEPTION_EVIDENCE`。
- 证据不足时始终使用 Terra/max；不能沿用父行动、相邻分队或其他分队的例外等级。

允许的 `SOL_TRIGGER` 与最低证据：

- `UNKNOWN_ROOT_CAUSE_AFTER_TERRA_MAX_FAILED`：Terra/max 已完成至少一次实质性定位或实现尝试，固定证据显示根因或架构死结仍未解决；
- `DESTRUCTIVE_DATA_MIGRATION`：直接承担无法用 dry-run、备份或兼容迁移降低的破坏性数据变更；
- `PRODUCTION_IRREVERSIBLE_RISK`：直接承担无法用 canary、回滚或隔离控制的不可逆生产变更；
- `USER_OVERRIDE`：统帅明确指定该分队使用 Sol/high。

以下都不是单独的 Sol 依据：安全、权限、隐私、项目最终会上线、父行动风险高、代码文件较多、一般未知根因、跨模块、常规红队、常规部署检查或“为了稳妥”。无非空 `SOL_TRIGGER` 和 `SOL_EXCEPTION_EVIDENCE` 时禁止提交 `gpt-5.6-sol`；必须使用 Terra/max。

## 创建前能力核验

1. 发现当前任务创建工具实际支持的 `model`、`thinking` 和可用模型；不根据名称猜接口。
2. 核对目标模型存在且支持目标推理强度。不可用时标记 `MODEL_ROUTE_BLOCKED`，说明缺失项并请统帅决定，不静默替换。
3. 当前 Codex 任务创建接口没有独立 `fastMode`/`serviceTier` 参数时，不得发明参数。对同一主机，Fast 由宿主全局速度设置继承；可信配置中的 `service_tier = "priority"` 对应 Fast。
4. 只核对明确的速度配置键和模型能力，不枚举或输出全部环境变量/全局状态。不得为了本技能自动修改用户全局配置。
5. 目标为其他主机或无法确认速度设置时，标记 `FAST_MODE_UNVERIFIED`。用户已把 Fast 设为硬要求，因此不得声称已满足；先报告能力缺口或取得统帅明确豁免。

## 创建与记录

- 先从路由表生成一次 `route = { model, thinking }`，再把同一组值传给真实任务创建参数和 OPORD 审计回显，禁止分别手写两份可能漂移的值。
- 调用任务创建工具时必须在顶层参数显式传入 `model=route.model` 和 `thinking=route.thinking`。OPORD 中的 `MODEL_ROUTE` / `REASONING_EFFORT` 只是说明，不能配置运行时；只写 prompt 等同没有交付路由。
- `TASK_DIFFICULTY` 是任务分类，不是推理强度。除严格例外外，一律提交 `model: "gpt-5.6-terra"` 与 `thinking: "max"`，不能依赖宿主默认值。
- OPORD 写入 `TASK_DIFFICULTY`、`DIFFICULTY_RATIONALE`、`SOL_TRIGGER`、`SOL_EXCEPTION_EVIDENCE`、`MODEL_ROUTE`、`REASONING_EFFORT`、`ROUTE_DELIVERY: CREATE_THREAD_ARGS_EXPLICIT`、`FAST_MODE_REQUIRED` 和 `FAST_MODE_STATUS`。默认 `SOL_TRIGGER` 与 `SOL_EXCEPTION_EVIDENCE` 都是 `NONE`；例外必须给出允许枚举和可复核证据。
- 共同态势分别记录难度依据、`SOL_TRIGGER`、`SOL_EXCEPTION_EVIDENCE`、请求值、实际工具调用提交值和 Fast 核验来源。只有实际调用参数含预期值时标记 `ROUTE_ARGS_EXPLICIT`；模型名称、OPORD 或正文自报不能覆盖工具调用记录。Sol 调用缺少有效例外证据时标记 `MODEL_ROUTE_MISMATCH`。
- 创建结果或原生任务元数据能显示有效模型/推理强度时必须比较。不同则标记 `MODEL_ROUTE_MISMATCH` 并停止把该任务视为按路由执行；无法显示时只记录“工具参数已显式提交”，不得宣称有效运行时已独立验证。
- 后续 UI 或原生元数据显示 Terra 不是 `max` 时，按 `MODEL_ROUTE_MISMATCH` 处理，不把它解释成任务难度。
- 当前同主机已配置 Fast 时，可记录 `FAST_MODE_STATUS: INHERITED_FROM_HOST_PRIORITY`；它表示从宿主配置继承，不表示任务接口接受了独立 Fast 参数。

发生 `MODEL_ROUTE_MISMATCH` 时，向现有任务发送续令必须在消息工具真实参数中提交 `model=gpt-5.6-terra`、`thinking=max`；这只纠正后续回合，不能把先前 Sol 回合描述成已经节省。若错误路由任务尚未产生实质成果且可安全停止，可用正确 Terra/max 任务替代；已有成果则保留证据并从下一回合改用 Terra/max。

## FRAGORD 与重新分类

同一分队的 FRAGORD 默认保持 Terra/max。发现历史任务使用其他路由时，下一条续令必须显式覆盖为 Terra/max。只有形成严格 Sol 例外证据时才重新分类：

1. 停止把新成果继续塞入原分队；
2. 重新分类并说明依据；
3. 仅在用户已有创建任务授权的范围内，新建符合新路由的分队并交接证据；
4. 没有授权时请示统帅，不用 FRAGORD 偷换模型或扩大范围。

## Subagent 边界

正式桌面分队必须执行上述路由。每支正式分队可在自己的会话内建立一层原生 Subagent，用于可独立并行的侦察、实现、测试或复核；这不创建新的桌面分队，也不改变正式任务的模型路由。

- 创建内部 Subagent 时强制使用 `fork_turns: "none"`、`model: "gpt-5.6-terra"` 和 `reasoning_effort: "max"`，不得省略并继承父分队的 Sol 路由。只有本 Subagent 也具备允许的 `SOL_TRIGGER` 和非空 `SOL_EXCEPTION_EVIDENCE` 时，才可显式设为 `model: "gpt-5.6-sol"` 与 `reasoning_effort: "high"`。
- 只在最小白名单 prompt 中提供子任务目标、允许范围、文件所有权、验收标准和父分队回报契约。不得传入完整父会话历史、`COS_THREAD_ID`、`REPORT_NONCE`、桌面任务主动战报契约或其他分队信息。
- 内部 Subagent 只通过原生 mailbox/final 向直接父分队回报，不调用桌面任务管理或通信工具。
- 分队负责给内部 Subagent 分配互不冲突的文件/目录所有权；共享写入串行，父分队复验并统一集成。
- 内部 Subagent 不得再递归创建代理、创建桌面任务、直接向 COS 报告或改变 OPORD、权限、验收和发布决策门。
- 分队在主动正式战报中简洁汇总内部 Subagent 的中文别名、职责、结果与验证证据；推送成功后的分队 final 只留交付回执。参谋长仍只信任已登记分队 thread 主动发送的正式报告。
