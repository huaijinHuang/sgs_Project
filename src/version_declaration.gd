## 版本声明（DV-01 / DV-02）。
##
## 依据：A v1.6 7.9「代码必须声明其所依据的架构、UI 规范、素材清单的版本号」。
## 本文件是唯一版本声明点，其他文件一律引用此处常量，避免各处硬编码版本号后错配。
##
## 依赖边界：纯常量，不依赖节点树、UI、帧时间或系统时钟（TC-02）。
extends RefCounted

## 规则与需求设定集版本。
const RULESET_VERSION := "A v1.6"
## 技术架构设计版本。
const ARCHITECTURE_VERSION := "B v1.0"
## 规格缺口与补丁记录版本。
const SPEC_GAP_VERSION := "G v1.3"
## 架构审计报告编号。
const ARCHITECTURE_AUDIT := "F-ARCH-001（通过，硬性失败 0 项）"
## UI 规范状态：需求方批准暂缓，当前无界面阶段不适用（A 第 9 章；G 的 P-002）。
const UI_SPEC_VERSION := "C：需求方批准暂缓，不适用于当前无界面阶段"
## 素材规范状态：同上。
const ASSET_SPEC_VERSION := "D：需求方批准暂缓，不适用于当前无界面阶段"
## 当前实施批次（B v1.0 第 11 章）。
const BATCH := "F2 黄金路径"

## 内容清单版本号：牌表或定义发生变更时必须递增，供快照/记录识别（B 第 8 章）。
## F2 未新增或修改任何牌张定义与牌面数据，牌表仍为 F1 的 160 张，故内容版本保持不变；
## 批次声明已更新为 F2，见 BATCH。
const CONTENT_VERSION := "content-f1-1"
