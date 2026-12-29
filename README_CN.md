# 简体中文 | [English](README.md)

# 🧭 ProjectOrchestrator

**一个具备双轨认知与自进化能力的通用 AI 编程协调器 Skill**

让 AI 不再是「盲目写代码的工具人」，而是一个严格遵守流程、能自我学习、可审计的项目开发协调器。适配所有主流 AI IDE。

\---

## ✨ 核心特性

| 特性                            | 描述                                                                                                                    |
| ------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| 🧠**双轨认知**            | 执行轨（写代码）+ 演进轨（自我反思和知识固化）同时运行                                                                  |
| 🚦**NEXT.md 硬闸门**      | 唯一活跃任务控制，彻底杜绝 AI 擅自扩展范围、跳任务                                                                      |
| 🔄**七模式引擎**          | 初始化 → 审计 → 规划 → 实现 → 验证 → 收口 → 进化，不可跳跃                                                        |
| 📋**单卡开工契约**        | 编码前强制生成结构化契约：目标 + 影响范围 + JIT 分级验收断言（批准后冻结）                                              |
| 🧬**提案制进化**          | LESSONS 可自动积累，规则与 Skill 进化经用户审批后可由 AI 自动应用（通过 Mode 6.5）                                      |
| 📂\*\*`.ai/` 单一事实来源\*\* | 所有项目认知存文件，新对话即可完美恢复上下文                                                                            |
| 🔌**多 IDE 适配**         | 一份 Skill 适配 Cursor / Cline / Windsurf / Claude Code / Gemini 等                                                     |
| ⚖️**轻重分层**          | 三级项目模式：**微型**（4 核心文件 + MODE_REFERENCE/README）、**轻量**（7 核心文件含 TEST_LOG + MODE_REFERENCE/README）、**完整**（11 文件 + MODE_REFERENCE/README） |

\---

## 🚀 快速上手

### 方式 A：作为按需调用的技能（推荐）

ProjectOrchestrator 已配置为标准技能，位于 `.agents/skills/project-orchestrator/SKILL.md`。支持技能发现机制的 AI IDE（如 Codex、Cursor 等）会自动识别并按需激活。

**技能结构：**

```
.agents/skills/project-orchestrator/
├── SKILL.md                  # 核心技能文件（YAML frontmatter + 精简指令）
└── references/               # 按需加载的参考文档
    ├── mode-reference.md     # 完整模式输出模板（Mode 0-6.5）
    └── forbidden-behaviors.md # 禁止行为清单 + Git Hook 脚本
```

只需开启对话并输入触发词如 **"继续项目"** / **"continue"**，技能会根据 YAML `description` 字段自动激活。

详见 [使用指南](docs/seflskill使用指南.md)。

---

### 方式 B：初始化目标项目

### 1. 初始化项目

**Windows (PowerShell)**:

```powershell
# 在目标项目中初始化（完整模式 + 所有 IDE）

\#  .\\init.ps1 -Path "D:\\Projects\\CustomerServices-SAAS" -IDE "ANTIGRAVITY"
.\init.ps1 -Path "D:\Projects\YourProject" -IDE "all"

# 轻量模式 + 仅 Cursor
.\init.ps1 -Path "D:\Projects\YourProject" -IDE "cursor" -Lite

# 微型模式（4 核心文件 + MODE_REFERENCE/README，快速脚本）
.\init.ps1 -Path "D:\Projects\YourProject" -Micro
.\init.ps1 -Path "." -Micro

# 在当前目录初始化
.\init.ps1
```

**macOS / Linux (Bash)**:

```bash
# 完整模式 + 所有 IDE
./init.sh -p \~/Projects/YourProject -i all

# 轻量模式 + 仅 Cline
./init.sh -p \~/Projects/YourProject -i cline --lite

# 微型模式（4 核心文件 + MODE_REFERENCE/README，快速脚本）
./init.sh --micro

# 在当前目录
./init.sh
```

### 📊 选哪个模式？

| 判断标准                  | Micro 微型           | Lite 轻量          | Full 完整           |
| ------------------------- | -------------------- | ------------------ | ------------------- |
| **代码改动量**      | < 50 行，单次任务    | < 5k 行，短期项目  | > 5k 行，长期项目   |
| **团队规模**        | 单人，一次性         | 单人或 1-2 人      | 团队（2人+）        |
| **需要规划文件？**  | 不需要（仅任务本身） | 需要（需求+设计）  | 需要（全套）        |
| **需要任务追溯？**  | 不需要               | 最少               | 需要（审计/ADR）    |
| **`.ai/` 文件数** | 4 + MODE_REFERENCE/README | 7 (含 TEST_LOG) + MODE_REFERENCE/README | 11 + MODE_REFERENCE/README |

**一句话决策**：

- 🐹 **Micro**：修 Bug、改配置、写工具函数 → `init.ps1 -Micro` / `init.sh --micro`
- 🐱 **Lite**：个人项目、原型、周末实验 → `init.ps1 -Lite` / `init.sh --lite`
- 🐘 **Full**：正式项目、团队协作、长期维护 → `init.ps1` / `init.sh`

> 💡 可以先用 Micro 起步，后续再升级。init 脚本加 `-Force` 参数会强制覆盖已存在的 `.ai/` 模板文件（覆盖前自动创建 `.bak` 备份）。不加 `-Force` 时，已存在的文件会被跳过。

### 2\. 编辑 `.ai/` 文件

初始化后，编辑以下文件填入你的项目信息：

```
.ai/
├── requirements.md        ← 填写产品需求
├── DESIGN.md     ← 填写技术设计
├── TASKS.md      ← 填写任务清单
├── STATUS.md     ← 设置当前状态
└── NEXT.md       ← 设置第一个活跃任务
```

### 3\. 开始使用

在 AI IDE 中新开对话，直接输入极简指令即可启动：

* **若为全新项目/首次迁移建档**：

> \*\*启动项目\*\*（英文：“\*\*init project\*\*” 或 “\*\*setup\*\*”）
> \*AI 将自动通过工具读取已有的原始文档（requirements/DESIGN/TASKS），自动提炼项目骨架并建立 Line-Range INDEX 索引，生成控制文件提案一键写入。\*

* **若为开发中的项目（同步最新进度）**：

> \*\*继续项目\*\*（英文：“\*\*continue project\*\*” 或 “\*\*continue\*\*”）
> \*AI 将通过工具快速读取舵盘等控制文件，进入 Context Audit 并输出审计报告。\*

\---

## 📁 项目结构

```
ProjectOrchestrator/
├── skill.md                     # 核心 Skill（完整版，唯一事实来源）
├── .agents/skills/               # 标准技能目录（按需激活）
│   └── project-orchestrator/
│       ├── SKILL.md              # 技能文件（YAML frontmatter，自动发现）
│       └── references/           # 按需加载参考文档
│           ├── mode-reference.md       # 完整模式输出模板
│           └── forbidden-behaviors.md  # 禁止行为 + Git Hook
├── README.md                    # 本文件
├── init.ps1                     # Windows 初始化脚本
├── init.sh                      # macOS/Linux 初始化脚本
│
├── templates/ai/                # .ai/ 目录模板
│   ├── requirements.md          # 产品需求模板
│   ├── DESIGN.md                # 技术设计模板
│   ├── TASKS.md                 # 任务清单模板
│   ├── STATUS.md                # 项目状态模板
│   ├── NEXT.md                  # 活跃任务闸门模板
│   ├── RULES.md                 # AI 规则 + 编码约定模板
│   ├── TEST_LOG.md              # 测试记录模板
│   ├── DECISIONS.md             # 架构决策模板
│   ├── LESSONS.md               # 经验教训模板
│   └── EVOLUTION_PROPOSALS.md   # 进化提案模板
│
├── adapters/                    # IDE 适配器
│   ├── cursor.mdc               # Cursor 新格式 (.cursor/rules/)
│   ├── cursorrules              # Cursor 传统格式 (.cursorrules)
│   ├── clinerules.md            # Cline / RooCode (.clinerules/)
│   ├── gemini_styleguide.md     # Gemini Code Assist (.gemini/)
│   ├── ANTIGRAVITY.md           # Antigravity Agent
│   ├── KIRO_AGENT.md            # Kiro AI Agent
└───── AGENTS.md                 # 通用格式 (AGENTS.md)
```

\---

## 🔌 支持的 AI IDE

| IDE                                           | 适配器文件               | 安装位置                                         |
| --------------------------------------------- | ------------------------ | ------------------------------------------------ |
| **技能兼容 IDE**                        | `.agents/skills/`      | `.agents/skills/project-orchestrator/SKILL.md` |
| **Cursor** (新版)                       | `cursor.mdc`           | `.cursor/rules/project-orchestrator.mdc`       |
| **Cursor** (传统)                       | `cursorrules`          | `.cursorrules`                                 |
| **Cline / RooCode**                     | `clinerules.md`        | `.clinerules/project-orchestrator.md`          |
| **Windsurf**                            | `windsurfrules.md`     | `.windsurfrules`                               |
| **Claude Code**                         | `CLAUDE.md`            | `CLAUDE.md` (项目根目录)                       |
| **Gemini Code Assist**                  | `gemini_styleguide.md` | `.gemini/styleguide.md`                        |
| **Antigravity** (Google DeepMind Agent) | `ANTIGRAVITY.md`       | `.agents/skills/project-orchestrator/SKILL.md` |
| **Kiro AI Agent**                       | `KIRO_AGENT.md`        | `KIRO_AGENT.md` (项目根目录)                   |
| **通用**                                | `AGENTS.md`            | `AGENTS.md` (项目根目录)                       |

\---

## 🔄 工作流程

```
┌─────────────────────────────────────────────────────────────┐
│                    七模式执行引擎                              │
│                                                             │
│  Mode 0         Mode 1          Mode 2         Mode 3      │
│  初始化    →    上下文审计   →   任务规划    →   任务实现     │
│  (init)        (audit)       (One-Card)    (code+Hard Stop)   │
│                                                             │
│                Mode 4          Mode 5         Mode 6       │
│           →   验证与修复   →   阶段收口    →  进化提案      │
│               (validate)     (closeout)      (evolve)      │
│                                                             │
│  ┌─────────────────────────────────────────────────────┐    │
│  │ 📂 .ai/ 文件系统   ← 所有认知持久化于此             │    │
│  │ 📋 NEXT.md 闸门    ← 唯一允许执行的任务              │    │
│  │ 🔍 EVOLUTION\_LOG   ← 每次写回的审计日志              │    │
│  └─────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
```

\---

## 💬 常用触发词速查

| 你想做什么      | 说什么                                            |
| --------------- | ------------------------------------------------- |
| 继续开发会话    | "继续项目" / "继续开发" / "continue" / "同步状态" |
| 制定计划        | "规划" / "plan" / "执行 Task 1.2"                 |
| 开始编码        | "确认" / "批准" / "approved"                      |
| 运行测试        | "运行测试" / "test" / "validate"                  |
| 完成任务        | "测试通过" / "收口" / "closeout"                  |
| 优化规则        | "优化规则" / "进化" / "evolve"                    |
| 应用/执行提案   | "应用提案" / "批准并执行" / "apply proposal"      |
| 启动/初始化项目 | "启动项目" / "初始化项目" / "setup" / "init"      |

\---

## ⚖️ 完整模式 vs 轻量模式

| | 完整模式 | 轻量模式 |
| |--|---------|
| **文件数** | 10 个 | 5 个 |
| **适合** | 团队项目、中大型项目 | 个人项目、小型项目 |
| **七模式引擎** | ✅ | ✅ |
| **NEXT.md 闸门** | ✅ | ✅ |
| **单卡开工契约 (v2.0)** | ✅ | ✅ |
| **物理硬停机 (v2.0)** | ✅ | ✅ |
| **铁三角门禁 (v2.0)** | ✅ | ✅ |
| **防同谋自验 (v2.0)** | ✅ | ✅ |
| **EVOLUTION\_LOG** | ✅ | ✅ |
| **RULES.md** | ✅ | ❌ |
| **TEST\_LOG.md** | ✅ | ❌ |
| **DECISIONS.md** | ✅ | ❌ |
| **LESSONS.md** | ✅ | ❌ |
| **EVOLUTION\_PROPOSALS** | ✅ | ❌ |

v2.0 物理凭证门禁（单卡开工契约、物理硬停机、铁三角门禁、防同谋自验）在所有模式中均启用。轻量模式保留了核心的「流程控制」和「防漂移」能力，只省略了「知识积累」相关文件。

\---

## 🧬 设计哲学

本 Skill 融合了多个方案的精华：

* **七模式状态机引擎** + **NEXT.md 硬闸门** + **提案制进化**
* **双轨认知**（执行轨 + 演进轨）+ **新对话切断上下文污染**
* **单卡开工契约** + **物理硬停机** + **铁三角门禁** + **轻重分层** + **对话自然度**
* **结构化输出格式** + **极简状态管理**

**核心理念**：AI 可以自动记录事实，但不能自动修改规则。项目认知持久化在文件系统中，而非对话历史中。

\---

## 📜 License

MIT — 自由使用、修改和分发。
