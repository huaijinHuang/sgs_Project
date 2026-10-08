## 单一版本声明点；F5 由 AUTH-F5-001 特许 GPT/Codex 代实施。
## 继承 F4-A / P-009，现按 P-010 修正桃的出牌目标。
extends RefCounted

const RULESET_VERSION := "A v1.10 + P-010 v1.0"
## P-010 / B v1.3.10：桃出牌仅限自己，濒死救援仍可救他人。
## B v1.3.12：五谷丰登从使用者开始沿逆时针逐人选牌；旧结算序列存档拒绝。
## B v1.3.13：完整合法目标动作候选与借刀辅助目标明确保留。
const ARCHITECTURE_VERSION := "B v1.3.13"
const SPEC_GAP_VERSION := "G v1.26"
const SPEC_PATCH_VERSION := "P-009 v1.0 + P-010 v1.0"
## F-CODE-005 PASS 只覆盖已验收 F4-B，不能视作 F5 增量 PASS。
const ARCHITECTURE_AUDIT := "B v1.3.13 完整目标动作候选修复待独立审查；历史审查范围以项目入口与版本索引为准"
const UI_SPEC_VERSION := "C：需求方批准暂缓，不适用于当前无界面阶段"
const ASSET_SPEC_VERSION := "D：需求方批准暂缓，不适用于当前无界面阶段"
const BATCH := "F5 五人八人无界面整局"
## 本人可见请求新增 opaque dependency_token 身份句柄；完整私密依赖留在内核。
## F4-A 旧文件明确拒绝，不静默迁移；内部既有夹具允许省略该可选字段。
const PROTOCOL_VERSION := "f4b-proto-1"
const CONTENT_VERSION := "content-f3-2"
## F6 outer AI extension. Rule versions stay stable to preserve accepted F5 traces.
const AI_ARCHITECTURE_VERSION := "B v1.3.8 F6 随机基线"
const AI_SPEC_GAP_VERSION := "G v1.35"
const AI_BATCH := "F6 随机基线与小批有效性实验（AUTH-B-STAGE-001 GPT/Codex代实施；本增量待独立审查，吞吐优化暂缓）"
## Separate presentation identity; accepted rule and random-policy identities remain unchanged.
const PROTOTYPE_ARCHITECTURE_VERSION := "B v1.3.9"
const PROTOTYPE_UI_SPEC_VERSION := "C-PROTOTYPE v1.0 / D-PROTOTYPE v1.0"
const PROTOTYPE_SPEC_GAP_VERSION := "G v1.36"
const PROTOTYPE_BATCH := "五人／八人无技能测试角色真人围桌原型，待独立审查及体验验收"

## AUTH-UI-STAGE-001: GPT executes; Gemini independently reviews until the user ends this phase.
const UI_REQUIREMENTS_VERSION := "A-UI v1.0"
const SEAT_NUMBERING_ARCHITECTURE_VERSION := "B v1.3.11"
const UI_ARCHITECTURE_VERSION := "B-UI v1.1"
const UI_LAYOUT_VERSION := "C-UI v1.6"
const UI_ASSETS_VERSION := "D-UI v1.3"
const UI_BATCH := "UI-11 C-UI v1.6 / D-UI v1.3 武将牌左侧信息栏、公开装备分行与直接出牌；已完成自验，待独立审查与需求方体验验收"
