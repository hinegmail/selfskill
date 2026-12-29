---
name: project-orchestrator
description: "ProjectOrchestrator 敏捷调度引擎：管理 .ai/ SSOT 单一真相来源，执行 Mode 0~6.5 状态机流转、One-Card Gate 任务卡审批、硬停机开发与物理审计。"
---

# ProjectOrchestrator 调度引擎

当用户执行项目管理、任务调度或提到以下关键词时，请阅读并严格遵循 `.ai/MODE_REFERENCE.md` 中的 7-Mode 引擎规则：

**触发词**: "继续项目"、"启动项目"、"初始化"、"开始阶段"、"规划任务"、"运行测试"、"测试通过"、"收口"、"优化规则"、"应用提案"、"批准提案"、"拒绝提案"、"需要修改"

**执行流程**:
1. 读取 `.ai/MODE_REFERENCE.md` 获取完整的 7-Mode 执行引擎规则和输出模板
2. 读取 `.ai/STATUS.md` 和 `.ai/NEXT.md` 获取当前项目状态
3. 按 Mode 0→1→2→3→4→4.5→5 顺序执行，不可跳过（规则进化使用 Mode 6→6.5）

**核心原则**: 所有项目状态以 `.ai/` 目录文件为唯一真相源 (SSOT)，禁止基于对话记忆开发。

**Version**: v2.0 | **Generated**: 2026-12-29T10:04:12.445526Z | Auto-generated from skill.md
