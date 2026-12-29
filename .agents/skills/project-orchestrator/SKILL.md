---
name: project-orchestrator
description: "ProjectOrchestrator 敏捷调度引擎 v2.0：管理 .ai/ SSOT 单一真相来源，执行 Mode 0~6.5 状态机流转、One-Card Gate 任务卡审批、硬停机开发与物理审计。"
version: "v2.0"
---

# ProjectOrchestrator 调度引擎 v2.0

当用户执行项目管理、任务调度或提到以下关键词时，请阅读并严格遵循 `.ai/MODE_REFERENCE.md` 中的 7-Mode 引擎规则：

**触发词**: "继续项目"、"启动项目"、"初始化"、"开始阶段"、"规划任务"、"运行测试"、"测试通过"、"收口"、"优化规则"、"应用提案"、"批准提案"、"拒绝提案"、"需要修改"

**English Triggers**: "continue project", "continue", "sync", "plan", "start task", "start phase", "approved", "implement", "go ahead", "test", "validate", "run tests", "update docs", "sync docs", "document closeout", "tests passed", "phase complete", "closeout", "evolve", "apply proposal", "approve proposal", "reject proposal", "init project", "need changes"

## 快速开始

1. 确保已运行 `init.sh` (macOS/Linux) 或 `init.ps1` (Windows) 初始化 `.ai/` 目录
2. 在 IDE 对话中说 "继续项目" 或 "启动项目" 触发 Mode 1
3. AI 将按 Mode 0→1→2→3→4→4.5→5 顺序执行，不可跳过（规则进化使用 Mode 6→6.5）

## 7-Mode 引擎概览

| Mode | 名称 | 触发词 |
|------|------|--------|
| 0 | Pre-Flight & Initialization | "启动项目"、"init project" |
| 1 | Context Audit | "继续项目"、"continue" |
| 2 | One-Card Gate (单卡开工契约) | "规划"、"plan" |
| 3 | Implementation + Hard Stop | "执行"、"implement" |
| 4 | Tiered Validation | "运行测试"、"test" |
| 4.5 | Document Sync (Auto) | (Mode 4 通过后自动) |
| 5 | Iron Triangle Gate (铁三角门禁) | "测试通过"、"closeout" |
| 6 | Skill Evolution | "优化规则"、"evolve" |
| 6.5 | Apply Approved Proposal | "应用提案"、"apply proposal" |

## 核心文件

- `.ai/MODE_REFERENCE.md` — 完整模式定义和输出模板（按需加载）
- `.ai/NEXT.md` — 唯一活跃任务闸门 + 冻结开工契约
- `.ai/STATUS.md` — 项目状态实况 + 物理审计台账
- `.ai/TEST_LOG.md` — 测试记录（含 Exit Code 凭证）

> **注意**: 本文件是标准技能入口。完整的 Skill 定义位于项目根目录 `skill.md`，由 `init.sh`/`init.ps1` 安装到 `.agents/skills/project-orchestrator/SKILL.md`。适配器生成器 `tools/adapter_generator.py` 负责同步更新所有 IDE 适配器。
