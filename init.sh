#!/usr/bin/env bash
#
# ProjectOrchestrator 一键初始化脚本 (macOS / Linux)
#
# 用法:
#   ./init.sh [OPTIONS]
#
# 选项:
#   -p, --path PATH       目标项目路径 (默认: 当前目录)
#   -i, --ide IDES        IDE列表, 逗号分隔 (默认: auto)
#                          可选: auto, cursor, cursor-legacy, cline, windsurf, claude, gemini, agents, antigravity, kiro, all
#                          auto = 自动检测目标项目中已有的 IDE 配置目录
#   -l, --lite            轻量模式 (仅创建7个核心文件 + MODE_REFERENCE.md, README.md)
#   -m, --micro           微型模式 (仅创建4个核心文件: NEXT.md, STATUS.md, LESSONS.md, TEST_LOG.md + MODE_REFERENCE.md, README.md)
#   -f, --force           强制覆盖已存在的 .ai/ 模板文件（覆盖前自动创建 .bak 备份）
#       --install-hook    安装 Git pre-commit hook (含 Anti-Mock Guard)
#   -s, --source PATH     SelfSkill 源目录 (默认: 脚本所在目录)
#   -h, --help            显示帮助
#
# 示例:
#   ./init.sh -p ~/Projects/MyApp -i cursor,cline --lite
#   ./init.sh -p . -i all --force
#   ./init.sh

set -euo pipefail

# ============================================================
# 默认值
# ============================================================

TARGET_PATH="."
IDE_LIST="auto"
LITE_MODE=false
MICRO_MODE=false
FORCE_MODE=false
INSTALL_HOOK=false
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_SOURCE="$SCRIPT_DIR"

# Track errors for proper exit codes
MISSING_TEMPLATES=0
MISSING_ADAPTERS=0
UNKNOWN_IDES=0
HOOK_ERRORS=0

# ============================================================
# 参数解析
# ============================================================

while [[ $# -gt 0 ]]; do
    case $1 in
        -p|--path)
            TARGET_PATH="$2"
            shift 2
            ;;
        -i|--ide)
            IDE_LIST="$2"
            shift 2
            ;;
        -l|--lite)
            LITE_MODE=true
            shift
            ;;
        -m|--micro)
            MICRO_MODE=true
            shift
            ;;
        -f|--force)
            FORCE_MODE=true
            shift
            ;;
        --install-hook)
            INSTALL_HOOK=true
            shift
            ;;
        -s|--source)
            SKILL_SOURCE="$2"
            shift 2
            ;;
        -h|--help)
            head -n 19 "$0" | tail -n 17
            exit 0
            ;;
        *)
            echo "❌ 未知参数: $1"
            exit 1
            ;;
    esac
done

# ============================================================
# 验证
# ============================================================

TEMPLATES_DIR="$SKILL_SOURCE/templates/ai"
ADAPTERS_DIR="$SKILL_SOURCE/adapters"

if [[ ! -f "$SKILL_SOURCE/skill.md" ]]; then
    echo "❌ 未找到 skill.md。请确认源目录: $SKILL_SOURCE"
    exit 1
fi

TARGET_PATH="$(cd "$TARGET_PATH" 2>/dev/null && pwd || echo "$TARGET_PATH")"
AI_DIR="$TARGET_PATH/.ai"

echo ""
echo "🚀 ProjectOrchestrator 初始化"
echo "   目标项目: $TARGET_PATH"
echo "   模式: $( [ "$MICRO_MODE" = true ] && echo '微型 (Micro)' || ([ "$LITE_MODE" = true ] && echo '轻量 (Lite)' || echo '完整 (Full)'))"
echo "   IDE: $IDE_LIST"
echo ""

# ============================================================
# 创建 .ai/ 目录
# ============================================================

mkdir -p "$AI_DIR"
echo "📁 .ai/ 目录就绪"

# F5: Ensure .ai/.gitignore ignores *.bak backups so Stage 2 never commits them
AI_GITIGNORE="$AI_DIR/.gitignore"
if [[ ! -f "$AI_GITIGNORE" ]]; then
    printf '*.bak\n' > "$AI_GITIGNORE"
elif ! grep -qxF '*.bak' "$AI_GITIGNORE" 2>/dev/null; then
    printf '\n*.bak\n' >> "$AI_GITIGNORE"
fi

# 微型模式: 4 个核心文件 (+ ALWAYS_FILES 中的 MODE_REFERENCE.md, README.md)
# TEST_LOG.md 是必需的 — Mode 4 需要写入测试记录，Mode 5 铁三角需要 TEST_LOG 凭证
MICRO_FILES=("NEXT.md" "STATUS.md" "LESSONS.md" "TEST_LOG.md")

# 核心文件 (Lite + Full)
CORE_FILES=("requirements.md" "DESIGN.md" "TASKS.md" "STATUS.md" "NEXT.md" "STEERING.md" "TEST_LOG.md")
FULL_FILES=("RULES.md" "DECISIONS.md" "LESSONS.md" "EVOLUTION_PROPOSALS.md")

# MODE_REFERENCE.md 总是安装 (compact 适配器依赖它)
ALWAYS_FILES=("MODE_REFERENCE.md" "README.md")

# 备份函数: 覆盖前创建 .bak 备份
backup_file() {
    local dst="$1"
    if [[ -f "$dst" ]]; then
        cp "$dst" "${dst}.bak"
    fi
}

# 复制模板文件函数
# --force 时覆盖前创建 .bak 备份; 缺失模板计为错误
copy_template_file() {
    local src="$1"
    local dst="$2"
    local name="$3"
    if [[ -f "$dst" ]]; then
        if [[ "$FORCE_MODE" = true ]]; then
            if [[ -f "$src" ]]; then
                backup_file "$dst"
                cp "$src" "$dst"
                echo "  *️⃣  $name (已覆盖, 旧文件备份为 ${name}.bak)"
            else
                echo "  ❌  模板不存在: $name"
                MISSING_TEMPLATES=$((MISSING_TEMPLATES + 1))
            fi
        else
            echo "  ⏭️  $name (已存在，跳过)"
        fi
    else
        if [[ -f "$src" ]]; then
            cp "$src" "$dst"
            echo "  ✅ $name"
        else
            echo "  ❌  模板不存在: $name"
            MISSING_TEMPLATES=$((MISSING_TEMPLATES + 1))
        fi
    fi
}

# F4/M2: Check installed .ai/MODE_REFERENCE.md version BEFORE $alwaysFiles overwrites it
if [[ -f "$SKILL_SOURCE/skill.md" && -f "$AI_DIR/MODE_REFERENCE.md" ]]; then
    SKILL_VER=$({ grep -oE 'Skill v[0-9]+\.[0-9]+(\.[0-9]+)?' "$SKILL_SOURCE/skill.md" || true; } | head -n 1 | sed 's/Skill //')
    OLD_MREF_VER=$({ grep -oE 'Version\*\*: v[0-9]+\.[0-9]+(\.[0-9]+)?' "$AI_DIR/MODE_REFERENCE.md" || true; } | head -n 1 | sed 's/Version\*\*: //')
    if [[ -n "$SKILL_VER" ]]; then
        if [[ -z "$OLD_MREF_VER" ]]; then
            echo "  ⚠️  Version unknown (missing Version header): .ai/MODE_REFERENCE.md (updating now)"
        elif [[ "$SKILL_VER" != "$OLD_MREF_VER" ]]; then
            echo "  ⚠️  Version mismatch (installed): skill.md=$SKILL_VER vs .ai/MODE_REFERENCE.md=$OLD_MREF_VER (updating now)"
        fi
    fi
fi

# 总是安装 MODE_REFERENCE.md (compact 适配器依赖它) — 强制覆盖但先备份
# MODE_REFERENCE.md 是生成的技能模板（非项目数据），必须始终保持同步
for file in "${ALWAYS_FILES[@]}"; do
    if [[ -f "$TEMPLATES_DIR/$file" ]]; then
        if [[ -f "$AI_DIR/$file" ]]; then
            backup_file "$AI_DIR/$file"
            cp "$TEMPLATES_DIR/$file" "$AI_DIR/$file"
            echo "  *️⃣  .ai/$file (updated, backup created)"
        else
            cp "$TEMPLATES_DIR/$file" "$AI_DIR/$file"
            echo "  ✅ .ai/$file"
        fi
    else
        echo "  ❌  模板不存在: $file"
        MISSING_TEMPLATES=$((MISSING_TEMPLATES + 1))
    fi
done

if [[ "$MICRO_MODE" = true ]]; then
    # 微型模式: 仅核心运行时文件
    for file in "${MICRO_FILES[@]}"; do
        copy_template_file "$TEMPLATES_DIR/$file" "$AI_DIR/$file" ".ai/$file"
    done
else
    for file in "${CORE_FILES[@]}"; do
        copy_template_file "$TEMPLATES_DIR/$file" "$AI_DIR/$file" ".ai/$file"
    done

    if [[ "$LITE_MODE" = false ]]; then
        for file in "${FULL_FILES[@]}"; do
            copy_template_file "$TEMPLATES_DIR/$file" "$AI_DIR/$file" ".ai/$file"
        done
    fi
fi

# ============================================================
# Auto-fill RULES.md placeholders from design.md
# 只在全新安装（文件刚创建，非 --force 覆盖）时执行
# ============================================================

RULES_PATH="$AI_DIR/RULES.md"
if [[ -f "$RULES_PATH" && "$MICRO_MODE" = false && "$LITE_MODE" = false ]]; then
    # Only auto-fill on fresh install (file was just created, not overwritten)
    # Check if this is a fresh template (has placeholders AND no .bak exists = not a user-edited file)
    if grep -qE '\{auth_middleware_name\}|\{语言 1\}|\{spaces / tabs\}' "$RULES_PATH" 2>/dev/null; then
        # Check if user has edited this file before (look for .bak or non-template content)
        IS_FRESH_TEMPLATE=true
        if [[ -f "${RULES_PATH}.bak" ]]; then
            # File was backed up = it existed before = user may have edited it
            # Only auto-fill if the backup also has placeholders (meaning user never filled them)
            if ! grep -qE '\{auth_middleware_name\}|\{语言 1\}|\{spaces / tabs\}' "${RULES_PATH}.bak" 2>/dev/null; then
                IS_FRESH_TEMPLATE=false
            fi
        fi

        if [[ "$IS_FRESH_TEMPLATE" = true ]]; then
            # C2: If existing RULES.md differs from source template, back it up before auto-fill
            if [[ -f "$TEMPLATES_DIR/RULES.md" ]] && ! cmp -s "$RULES_PATH" "$TEMPLATES_DIR/RULES.md"; then
                backup_file "$RULES_PATH"
                echo "  *️⃣  RULES.md differs from template, backed up as RULES.md.bak"
            fi

            # Read design.md for tech stack inference (try lowercase then uppercase)
            DESIGN_CONTENT=""
            if [[ -f "$AI_DIR/design.md" ]]; then
                DESIGN_CONTENT=$(cat "$AI_DIR/design.md")
            elif [[ -f "$AI_DIR/DESIGN.md" ]]; then
                DESIGN_CONTENT=$(cat "$AI_DIR/DESIGN.md")
            fi

            # Only auto-fill if DESIGN.md exists and is NOT an unfilled template
            # NOTE: Keep these template marker patterns synced with templates/ai/DESIGN.md!
            DESIGN_IS_REAL=false
            if [[ -n "$DESIGN_CONTENT" ]] && ! echo "$DESIGN_CONTENT" | grep -qE '^# 项目名称|\[如 React|\[简述系统整体架构设计|\{项目名称\}|\{待填写\}|\{服务名称\}|\{核心技术选型\}'; then
                DESIGN_IS_REAL=true
            fi

            if [[ "$DESIGN_IS_REAL" = false ]]; then
                echo "  ⏭️  RULES.md 保留模板占位符（DESIGN.md 尚未填充真实内容，待 Mode 0 填充）"
            else
                # Heuristic: detect primary language from real design content (NO fabricated Python default; F5 React != TS)
                LANG_NAME=""; STYLE=""; INDENT=""
                if echo "$DESIGN_CONTENT" | grep -qE "TypeScript|\.tsx?([^A-Za-z]|$)"; then
                    LANG_NAME="TypeScript"; STYLE="ESLint + Prettier"; INDENT="2 spaces"
                elif echo "$DESIGN_CONTENT" | grep -qE "JavaScript|React|Vue|Angular|Node\.js|Express|Next\.js"; then
                    LANG_NAME="JavaScript"; STYLE="ESLint + Prettier"; INDENT="2 spaces"
                elif echo "$DESIGN_CONTENT" | grep -qE "(^|[^A-Za-z])Python([^A-Za-z]|$)|FastAPI|Django|Flask"; then
                    LANG_NAME="Python"; STYLE="PEP 8 + mypy 类型检查"; INDENT="4 spaces"
                elif echo "$DESIGN_CONTENT" | grep -qE "(^|[^A-Za-z])Go([^A-Za-z]|$)|Golang"; then
                    LANG_NAME="Go"; STYLE="gofmt + go vet"; INDENT="tabs"
                elif echo "$DESIGN_CONTENT" | grep -q "Rust"; then
                    LANG_NAME="Rust"; STYLE="rustfmt + clippy"; INDENT="4 spaces"
                elif echo "$DESIGN_CONTENT" | grep -qE "(^|[^A-Za-z])Java([^A-Za-z]|$)|Spring"; then
                    LANG_NAME="Java"; STYLE="Google Java Style + Checkstyle"; INDENT="4 spaces"
                fi

                if [[ -z "$LANG_NAME" ]]; then
                    echo "  ⏭️  RULES.md 保留模板占位符（DESIGN.md 未匹配已知技术栈，不臆造默认值）"
                else
                    # F5: Only replace {auth_middleware_name} when an auth signal exists (no fabrication)
                    AUTH_MW=""
                    if echo "$DESIGN_CONTENT" | grep -qE "JWT|json.web.token"; then
                        AUTH_MW="JWT"
                    elif echo "$DESIGN_CONTENT" | grep -q "OAuth"; then
                        AUTH_MW="OAuth 2.0"
                    elif echo "$DESIGN_CONTENT" | grep -qE "Session|session.based"; then
                        AUTH_MW="Session"
                    fi

                    sed \
                        -e "s/{语言 1}/$(printf '%s' "$LANG_NAME" | sed 's/[&/\]/\\&/g')/g" \
                        -e "s/{风格指南，如 PEP 8 \/ ESLint + Prettier}/$(printf '%s' "$STYLE" | sed 's/[&/\]/\\&/g')/g" \
                        -e "s/{spaces \/ tabs}/$(printf '%s' "$INDENT" | sed 's/[&/\]/\\&/g')/g" \
                        -e "s/{e.g., 120}/120/g" \
                        "$RULES_PATH" > "$RULES_PATH.tmp" && mv "$RULES_PATH.tmp" "$RULES_PATH"

                    if [[ -n "$AUTH_MW" ]]; then
                        sed -e "s/{auth_middleware_name}/$(printf '%s' "$AUTH_MW" | sed 's/[&/\]/\\&/g')/g" \
                            "$RULES_PATH" > "$RULES_PATH.tmp" && mv "$RULES_PATH.tmp" "$RULES_PATH"
                    fi

                    echo "  ✅ RULES.md placeholders auto-filled (lang=$LANG_NAME, auth=${AUTH_MW:-unchanged})"
                fi
            fi
        else
            echo "  ⏭️  RULES.md (已编辑过，跳过自动填充)"
        fi
    fi
fi

# ============================================================
# 安装 IDE 适配器
# ============================================================

echo ""
echo "🔌 安装 IDE 适配器"

# All selectable IDE names (order matters for menu numbering)
IDE_NAMES=("cursor" "cursor-legacy" "cline" "windsurf" "claude" "gemini" "agents" "antigravity" "kiro")

# F5: Normalize IDE_LIST to lowercase before checking auto/all
IDE_LIST=$(echo "$IDE_LIST" | xargs | tr '[:upper:]' '[:lower:]')
if [[ "$IDE_LIST" = "auto" || "$IDE_LIST" = "all" ]]; then
    # Detect which IDEs already have config directories/files in the target project
    # Using parallel arrays for Bash 3.2 (macOS default) compatibility instead of declare -A
    IDE_DETECT_NAMES=("cursor" "cursor-legacy" "cline" "windsurf" "gemini" "claude" "agents" "antigravity" "kiro")
    IDE_DETECT_PATHS=(".cursor" ".cursorrules" ".clinerules" ".windsurfrules" ".gemini" "CLAUDE.md" "AGENTS.md" ".agents/skills/project-orchestrator/SKILL.md" "KIRO_AGENT.md")
    DETECTED_IDES=()
    for idx in "${!IDE_DETECT_NAMES[@]}"; do
        name="${IDE_DETECT_NAMES[$idx]}"
        rel_path="${IDE_DETECT_PATHS[$idx]}"
        check_path="$TARGET_PATH/$rel_path"
        if [[ -e "$check_path" ]]; then
            DETECTED_IDES+=("$name")
        fi
    done

    # If user explicitly passed --ide all, skip the menu and install everything
    if [[ "$IDE_LIST" = "all" ]]; then
        IDES=("${IDE_NAMES[@]}")
    else
        # Interactive multi-select menu
        echo ""
        echo "  Select IDE adapters to install:"
        echo "  (Enter numbers separated by commas/space, e.g. 1,3,5 — or 'all' — or press Enter for detected only)"
        echo ""
        echo -e "  [0] \033[90mother (copy AGENTS.md - universal format for any IDE)\033[0m"
        for i in "${!IDE_NAMES[@]}"; do
            n=$((i + 1))
            name="${IDE_NAMES[$i]}"
            marker=""
            color="\033[37m" # Gray
            for det in "${DETECTED_IDES[@]}"; do
                if [[ "$det" == "$name" ]]; then
                    marker=" ✓ (detected)"
                    color="\033[32m" # Green
                    break
                fi
            done
            echo -e "${color}  [$n] $name$marker\033[0m"
        done
        echo -e "\033[0m"
        echo ""

        # Read user input; handle non-interactive (EOF) gracefully
        if ! read -p "  Choice: " IDE_INPUT 2>/dev/null; then
            echo ""
            echo "  ❌ 非交互式环境检测到 (stdin EOF)。无法显示选择菜单。"
            echo "  请使用 -i <IDE列表> 显式指定，例如: ./init.sh -i cursor,cline"
            echo "  或使用 -i all 安装所有适配器: ./init.sh -i all"
            exit 1
        fi
        IDE_INPUT=$(echo "$IDE_INPUT" | xargs)

        if [[ -z "$IDE_INPUT" ]]; then
            # Default: detected IDEs only. If none detected, warn and exit.
            if [[ ${#DETECTED_IDES[@]} -gt 0 ]]; then
                IDES=("${DETECTED_IDES[@]}")
            else
                echo "  ⚠️  未检测到任何 IDE，且未选择任何适配器。"
                echo "  请使用 -i <IDE列表> 显式指定，例如: ./init.sh -i cursor,cline"
                echo "  或使用 -i all 安装所有适配器。"
                exit 1
            fi
        elif [[ "$IDE_INPUT" = "all" ]]; then
            IDES=("${IDE_NAMES[@]}")
        elif [[ "$IDE_INPUT" =~ (^|[[:space:],])0([[:space:],]|$) ]]; then
            # C1: Reject mixing 0 with other numbers (e.g., 0,1)
            if ! [[ "$IDE_INPUT" =~ ^[[:space:]]*0[[:space:]]*$ ]]; then
                echo "  ❌ 无效菜单选择: '$IDE_INPUT'（0 不可与其他编号混用）"
                exit 1
            fi
            IDES=("agents")
            echo "  Installing AGENTS.md (universal format for any IDE)."
        else
            # Parse number selections — reject any invalid/out-of-range token (C1)
            IDES=()
            IFS=', ' read -ra NUMS <<< "$IDE_INPUT"
            for n in "${NUMS[@]}"; do
                [[ -z "$n" ]] && continue
                if ! [[ "$n" =~ ^[0-9]+$ ]]; then
                    echo "  ❌ 无效菜单项: '$n'"
                    exit 1
                fi
                idx=$((n - 1))
                if [[ $idx -lt 0 || $idx -ge ${#IDE_NAMES[@]} ]]; then
                    echo "  ❌ 菜单编号越界: '$n'（允许范围: 1-${#IDE_NAMES[@]} 或 0）"
                    exit 1
                fi
                IDES+=("${IDE_NAMES[$idx]}")
            done
            if [[ ${#IDES[@]} -eq 0 ]]; then
                echo "  ❌ 无有效选择。请使用 -i <IDE列表> 显式指定。"
                exit 1
            fi
        fi
    fi
else
    # User explicitly specified IDE list — reject empty (C1) and normalize case
    IDE_LIST_CLEAN=$(echo "$IDE_LIST" | xargs | tr '[:upper:]' '[:lower:]')
    if [[ -z "$IDE_LIST_CLEAN" ]]; then
        echo "  ❌ -i/--ide 参数不能为空。请指定如: ./init.sh -i cursor,cline 或 -i all"
        exit 1
    fi
    if [[ "$IDE_LIST_CLEAN" = "other" || "$IDE_LIST_CLEAN" = "agents" || "$IDE_LIST_CLEAN" = "skill" ]]; then
        if [[ "$IDE_LIST_CLEAN" = "skill" ]]; then
            IDES=("other")
            echo "  Copying skill.md to project root."
        else
            IDES=("agents")
            echo "  Installing AGENTS.md (universal format for any IDE)."
        fi
    else
        IFS=',' read -ra IDES <<< "$IDE_LIST_CLEAN"
        NON_EMPTY_IDES=()
        for _item in "${IDES[@]}"; do
            _trimmed=$(echo "$_item" | xargs)
            [[ -n "$_trimmed" ]] && NON_EMPTY_IDES+=("$_trimmed")
        done
        if [[ ${#NON_EMPTY_IDES[@]} -eq 0 ]]; then
            echo "  ❌ -i/--ide 参数未包含任何有效 IDE 名称。"
            exit 1
        fi
        IDES=("${NON_EMPTY_IDES[@]}")
    fi
fi

# B2/F4/M2: Compare skill.md version against source MODE_REFERENCE.md, installed .ai/MODE_REFERENCE.md, and source adapters
if [[ -f "$SKILL_SOURCE/skill.md" ]]; then
    SKILL_VER=$({ grep -oE 'Skill v[0-9]+\.[0-9]+(\.[0-9]+)?' "$SKILL_SOURCE/skill.md" || true; } | head -n 1 | sed 's/Skill //')
    if [[ -n "$SKILL_VER" ]]; then
        for ver_check in "$TEMPLATES_DIR/MODE_REFERENCE.md" "$AI_DIR/MODE_REFERENCE.md"; do
            if [[ -f "$ver_check" ]]; then
                FOUND_VER=$({ grep -oE 'Version\*\*: v[0-9]+\.[0-9]+(\.[0-9]+)?' "$ver_check" || true; } | head -n 1 | sed 's/Version\*\*: //')
                if [[ -z "$FOUND_VER" ]]; then
                    echo "  ⚠️  Version unknown (missing Version header): $ver_check"
                elif [[ "$SKILL_VER" != "$FOUND_VER" ]]; then
                    echo "  ⚠️  Version mismatch: skill.md=$SKILL_VER vs $ver_check=$FOUND_VER. Run: python tools/adapter_generator.py"
                fi
            fi
        done
        for ad_file in "$ADAPTERS_DIR"/*.md "$ADAPTERS_DIR"/*.mdc; do
            [[ -f "$ad_file" ]] || continue
            AD_VER=$({ grep -oE 'Version\*\*: v[0-9]+\.[0-9]+(\.[0-9]+)?' "$ad_file" || true; } | head -n 1 | sed 's/Version\*\*: //')
            if [[ -z "$AD_VER" ]]; then
                echo "  ⚠️  Version unknown (missing Version header): $(basename "$ad_file")"
            elif [[ "$SKILL_VER" != "$AD_VER" ]]; then
                echo "  ⚠️  Version mismatch: skill.md=$SKILL_VER vs $(basename "$ad_file")=$AD_VER. Run: python tools/adapter_generator.py"
            fi
        done
    fi
fi

# 安装 IDE 适配器函数
# 适配器（规则文件）存在时先备份再覆盖更新
install_adapter() {
    local src="$1"
    local dst="$2"
    local label="$3"
    if [[ -f "$src" ]]; then
        local parentDir
        parentDir=$(dirname "$dst")
        mkdir -p "$parentDir"
        if [[ -f "$dst" ]]; then
            backup_file "$dst"
            cp "$src" "$dst"
            echo "  *️⃣  $label (已更新, 旧文件备份为 .bak)"
        else
            cp "$src" "$dst"
            echo "  ✅ $label"
        fi
    else
        echo "  ❌  适配器模板不存在: $label"
        MISSING_ADAPTERS=$((MISSING_ADAPTERS + 1))
    fi
}

# Function to install skill file (copy skill.md to project root)
install_skill_files() {
    if [[ -f "$SKILL_SOURCE/skill.md" ]]; then
        if [[ -f "$TARGET_PATH/skill.md" ]]; then
            backup_file "$TARGET_PATH/skill.md"
            cp "$SKILL_SOURCE/skill.md" "$TARGET_PATH/skill.md"
            echo "  *️⃣  skill.md (updated, backup created)"
        else
            cp "$SKILL_SOURCE/skill.md" "$TARGET_PATH/skill.md"
            echo "  ✅ skill.md"
        fi
    fi
}

INSTALLED_ADAPTERS=""
for ide in "${IDES[@]}"; do
    ide=$(echo "$ide" | xargs) # trim whitespace
    case "$ide" in
        other|skill)
            install_skill_files
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS other"
            ;;
        cursor)
            install_adapter "$ADAPTERS_DIR/cursor.mdc" "$TARGET_PATH/.cursor/rules/project-orchestrator.mdc" ".cursor/rules/project-orchestrator.mdc"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS cursor"
            ;;
        cursor-legacy)
            install_adapter "$ADAPTERS_DIR/cursorrules" "$TARGET_PATH/.cursorrules" ".cursorrules"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS cursor-legacy"
            ;;
        cline)
            install_adapter "$ADAPTERS_DIR/clinerules.md" "$TARGET_PATH/.clinerules/project-orchestrator.md" ".clinerules/project-orchestrator.md"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS cline"
            ;;
        windsurf)
            install_adapter "$ADAPTERS_DIR/windsurfrules.md" "$TARGET_PATH/.windsurfrules" ".windsurfrules"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS windsurf"
            ;;
        claude)
            install_adapter "$ADAPTERS_DIR/CLAUDE.md" "$TARGET_PATH/CLAUDE.md" "CLAUDE.md"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS claude"
            ;;
        gemini)
            install_adapter "$ADAPTERS_DIR/gemini_styleguide.md" "$TARGET_PATH/.gemini/styleguide.md" ".gemini/styleguide.md"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS gemini"
            ;;
        agents)
            install_adapter "$ADAPTERS_DIR/AGENTS.md" "$TARGET_PATH/AGENTS.md" "AGENTS.md"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS agents"
            ;;
        antigravity)
            install_adapter "$ADAPTERS_DIR/ANTIGRAVITY.md" "$TARGET_PATH/.agents/skills/project-orchestrator/SKILL.md" ".agents/skills/project-orchestrator/SKILL.md"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS antigravity"
            ;;
        kiro)
            install_adapter "$ADAPTERS_DIR/KIRO_AGENT.md" "$TARGET_PATH/KIRO_AGENT.md" "KIRO_AGENT.md"
            INSTALLED_ADAPTERS="$INSTALLED_ADAPTERS kiro"
            ;;
        *)
            echo "  ❌  未知 IDE: $ide"
            UNKNOWN_IDES=$((UNKNOWN_IDES + 1))
            ;;
    esac
done
INSTALLED_ADAPTERS=$(echo "$INSTALLED_ADAPTERS" | xargs)

# Clean up adapters that exist in target but were NOT selected this run
# Only in auto mode (interactive menu) — not when user explicitly passed --ide
# Safety: only remove files that contain BOTH "ProjectOrchestrator" AND "MODE_REFERENCE"
# (the adapter signature), to avoid deleting user-authored files that merely mention the name
if [[ "$IDE_LIST" = "auto" ]]; then
    # Map: IDE name -> adapter destination path (parallel arrays for Bash 3.2)
    CLEANUP_NAMES=("cursor" "cursor-legacy" "cline" "windsurf" "claude" "gemini" "agents" "antigravity" "kiro")
    CLEANUP_PATHS=("$TARGET_PATH/.cursor/rules/project-orchestrator.mdc" "$TARGET_PATH/.cursorrules" "$TARGET_PATH/.clinerules/project-orchestrator.md" "$TARGET_PATH/.windsurfrules" "$TARGET_PATH/CLAUDE.md" "$TARGET_PATH/.gemini/styleguide.md" "$TARGET_PATH/AGENTS.md" "$TARGET_PATH/.agents/skills/project-orchestrator/SKILL.md" "$TARGET_PATH/KIRO_AGENT.md")
    for cidx in "${!CLEANUP_NAMES[@]}"; do
        clean_key="${CLEANUP_NAMES[$cidx]}"
        # Check if this key was installed
        is_installed=false
        for inst in $INSTALLED_ADAPTERS; do
            if [[ "$inst" == "$clean_key" ]]; then
                is_installed=true
                break
            fi
        done
        if [[ "$is_installed" = false ]]; then
            clean_dst="${CLEANUP_PATHS[$cidx]}"
            if [[ -f "$clean_dst" ]]; then
                # Safety: require BOTH the adapter signature (MODE_REFERENCE.md reference)
                # AND the ProjectOrchestrator name, OR the canonical project-orchestrator filename
                # This prevents deleting user-authored files that merely mention "ProjectOrchestrator"
                if { grep -qE "ProjectOrchestrator" "$clean_dst" 2>/dev/null && \
                     grep -qE "MODE_REFERENCE\.md" "$clean_dst" 2>/dev/null; } || \
                   echo "$clean_dst" | grep -qE "project-orchestrator\.mdc$|project-orchestrator\.md$"; then
                    backup_file "$clean_dst"
                    rm -f "$clean_dst"
                    echo "  ➖ $clean_dst (removed — not selected, backup as .bak)"
                fi
            fi
        fi
    done
    # Also clean up legacy ANTIGRAVITY.md (old install path, now moved to .agents/skills/)
    legacy_antigravity="$TARGET_PATH/ANTIGRAVITY.md"
    if [[ -f "$legacy_antigravity" ]]; then
        if { grep -qE "ProjectOrchestrator" "$legacy_antigravity" 2>/dev/null && \
             grep -qE "MODE_REFERENCE\.md" "$legacy_antigravity" 2>/dev/null; }; then
            backup_file "$legacy_antigravity"
            rm -f "$legacy_antigravity"
            echo "  ➖ ANTIGRAVITY.md (removed — legacy path, backup as .bak)"
        fi
    fi
    # Clean up empty IDE config directories left behind
    for clean_dir in "$TARGET_PATH/.cursor/rules" "$TARGET_PATH/.cursor" "$TARGET_PATH/.clinerules" "$TARGET_PATH/.gemini" \
                     "$TARGET_PATH/.agents/skills/project-orchestrator" "$TARGET_PATH/.agents/skills" "$TARGET_PATH/.agents"; do
        if [[ -d "$clean_dir" ]]; then
            if [[ -z "$(find "$clean_dir" -type f 2>/dev/null)" ]]; then
                rm -rf "$clean_dir"
                echo "  ➖ $clean_dir/ (removed — empty directory)"
            fi
        fi
    done
fi

# ============================================================
# Post-init: Detect unpopulated template files
# ============================================================

REQ_FILE="$AI_DIR/requirements.md"
DESIGN_FILE="$AI_DIR/DESIGN.md"
TASKS_FILE="$AI_DIR/TASKS.md"
STATUS_FILE="$AI_DIR/STATUS.md"
STEERING_FILE="$AI_DIR/STEERING.md"

has_real_req=false
has_real_design=false
has_real_tasks=false
status_is_template=false
steering_is_template=false

# Template detection patterns (same logic as init.ps1):
# - "# 项目名称 -" appears in all three source template H1 headings
# - "{待" appears in STATUS.md and STEERING.md templates
# - "预计总周期" appears in TASKS.md template
# - "[简述" appears in requirements.md and DESIGN.md templates
# - "[如 " appears in DESIGN.md template
if [[ -f "$REQ_FILE" ]] && ! grep -qE '\{待|# 项目名称 -|\[简述' "$REQ_FILE" 2>/dev/null; then
    has_real_req=true
fi
if [[ -f "$DESIGN_FILE" ]] && ! grep -qE '\{待|# 项目名称 -|\[简述|\[如 ' "$DESIGN_FILE" 2>/dev/null; then
    has_real_design=true
fi
if [[ -f "$TASKS_FILE" ]] && ! grep -qE '# 项目名称 -|预计总周期' "$TASKS_FILE" 2>/dev/null; then
    has_real_tasks=true
fi
if [[ -f "$STATUS_FILE" ]] && grep -qE '\{待|0 / 0 任务' "$STATUS_FILE" 2>/dev/null; then
    status_is_template=true
fi
if [[ -f "$STEERING_FILE" ]] && grep -qE '\{待填写\}|\{项目名称\}|\{待提取\}' "$STEERING_FILE" 2>/dev/null; then
    steering_is_template=true
fi

# All three source docs must have real content to use auto-extraction.
all_sources_real=false
if [[ "$has_real_req" = true && "$has_real_design" = true && "$has_real_tasks" = true ]]; then
    all_sources_real=true
fi

if [[ "$all_sources_real" = true ]] && { [[ "$status_is_template" = true ]] || [[ "$steering_is_template" = true ]]; }; then
    echo ""
    echo "⚠️ [Template Placeholder Detected]"
    echo "  Source documents (requirements.md, DESIGN.md, TASKS.md) have real content,"
    echo "  but STATUS.md and/or STEERING.md are still template placeholders."
    echo ""
    echo "📋 Copy this command to your AI assistant:"
    echo ""
    echo "  执行 Mode 0 初始化：检测到 STATUS.md 和 STEERING.md 仍是模板占位符。"
    echo "  请从 requirements.md、DESIGN.md 和 TASKS.md 提取真实内容，填充："
    echo "  1. STEERING.md — 提取项目名称、核心价值、技术栈、架构模块、里程碑"
    echo "  2. STATUS.md — 填充 TL;DR、项目进度、里程碑执行状态、当前活跃任务"
    echo "  3. NEXT.md — 从 TASKS.md 找第一个未完成任务 [ ]，修正文件路径"
    echo "  完成后输出初始化报告。"
    echo ""
elif [[ "$all_sources_real" = false ]] && { [[ "$status_is_template" = true ]] || [[ "$steering_is_template" = true ]]; }; then
    echo ""
    echo "⚠️ [Template Placeholder Detected]"
    echo "  Source documents (requirements.md, DESIGN.md, TASKS.md) are still templates."
    echo "  Runtime files (STATUS.md, STEERING.md) are also templates."
    echo ""
    echo "📋 Copy this command to your AI assistant:"
    echo ""
    echo "  启动项目"
    echo ""
    echo "  (触发 Mode 0 交互式初始化向导，AI 将询问 3 个问题后"
    echo "   自动生成 requirements.md、DESIGN.md、TASKS.md，"
    echo "   再填充 STEERING.md、STATUS.md、NEXT.md)"
    echo ""
elif [[ "$status_is_template" = true || "$steering_is_template" = true ]]; then
    echo ""
    echo "⚠️ STATUS.md/STEERING.md contain template placeholders."
    echo "  In your IDE, say: 启动项目  (to launch the Interactive Setup Wizard)"
    echo ""
fi

# ============================================================
# Install Git Pre-Commit Hook (optional, --install-hook)
# ============================================================

if [[ "$INSTALL_HOOK" = true ]]; then
    GIT_DIR="$TARGET_PATH/.git"
    if [[ ! -d "$GIT_DIR" ]]; then
        echo ""
        echo "❌  --install-hook: No .git directory found at $TARGET_PATH"
        echo "   Initialize a git repository first: git init"
        HOOK_ERRORS=$((HOOK_ERRORS + 1))
    else
        HOOK_FILE="$GIT_DIR/hooks/pre-commit"
        HOOK_CONTENT='#!/bin/sh
# ProjectOrchestrator Enhanced Integrity Linter - Git pre-commit hook (v2.0)
# Checks: NEXT/TASKS consistency, STATUS timestamp, Audit Trail commit hash, [x] task commit binding
# Anti-Mock Guard: blocks mock/fake data in production staged code

HAS_ERROR=0

# === 1. NEXT.md and TASKS.md consistency ===
if [ -f ".ai/NEXT.md" ] && [ -f ".ai/TASKS.md" ]; then
  ACTIVE_TASK=$(grep -oE "Task [0-9a-zA-Z]+[.-][0-9a-zA-Z]+" .ai/NEXT.md | head -n 1)
  if [ ! -z "$ACTIVE_TASK" ]; then
    if grep -q "\[x\] $ACTIVE_TASK" .ai/TASKS.md; then
      echo "❌ [ProjectOrchestrator Linter] Integrity Error: $ACTIVE_TASK is marked complete [x] in TASKS.md but is still set as Active in NEXT.md!"
      echo "Please update NEXT.md to set the next active task before committing."
      HAS_ERROR=1
    fi
  fi
fi

# === 2. STATUS.md timestamp update ===
if [ -f ".ai/STATUS.md" ]; then
  LAST_UPDATE=$(grep "上次全局审计时间" .ai/STATUS.md | cut -d'"'"':'"'"' -f2 | xargs)
  if [ "$LAST_UPDATE" = "{待AI审计更新}" ] || [ "$LAST_UPDATE" = "{待更新}" ] || [ -z "$LAST_UPDATE" ]; then
    echo "⚠️ [ProjectOrchestrator Linter] Warning: STATUS.md last_audit_timestamp not updated"
    echo "Consider running Mode 5: Phase Closeout to update the timestamp."
  fi
fi

# === 3. v2.0: STATUS.md Audit Trail must contain Git Commit Hash ===
if [ -f ".ai/STATUS.md" ] && [ -f ".ai/TASKS.md" ]; then
  COMPLETED_TASKS=$(grep -oE "Task [0-9a-zA-Z]+[.-][0-9a-zA-Z]+" .ai/TASKS.md | while read task; do
    if grep -q "\[x\] $task" .ai/TASKS.md; then echo "$task"; fi
  done)
  if [ ! -z "$COMPLETED_TASKS" ]; then
    if ! grep -q "物理审计台账\|Audit Trail" .ai/STATUS.md; then
      echo "❌ [ProjectOrchestrator Linter] v2.0 Error: STATUS.md is missing the Audit Trail (物理审计台账) section."
      echo "Completed tasks exist but no audit trail found. Run Mode 5: Phase Closeout to generate it."
      HAS_ERROR=1
    else
      if ! grep -qE "[0-9a-f]{7,40}" .ai/STATUS.md; then
        echo "❌ [ProjectOrchestrator Linter] v2.0 Error: STATUS.md Audit Trail has no Git Commit Hash entries."
        echo "Each completed task must have a physical commit hash recorded. Run Mode 5: Phase Closeout."
        HAS_ERROR=1
      fi
    fi
  fi
fi

# === 4. v2.0: [x] tasks in TASKS.md must be bound to a commit hash ===
if [ -f ".ai/TASKS.md" ]; then
  while IFS= read -r line; do
    if echo "$line" | grep -q "\[x\]"; then
      if ! echo "$line" | grep -qE "[0-9a-f]{7,40}"; then
        TASK_ID=$(echo "$line" | grep -oE "Task [0-9a-zA-Z]+[.-][0-9a-zA-Z]+" || echo "unknown")
        echo "⚠️ [ProjectOrchestrator Linter] v2.0 Warning: $TASK_ID is marked [x] but has no Git Commit Hash binding."
        echo "Run Mode 5: Phase Closeout to bind the commit hash."
      fi
    fi
  done < .ai/TASKS.md
fi

# === 5. v2.0: Anti-Mock Guard (block mock/fake data in non-test staged code) ===
STAGED_PROD_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep -Ev '"'"'(^|/)(tests?|specs?|__tests__|__mocks__|\.ai|docs|templates)/|\.(test|spec)\.'"'"' || true)
if [ ! -z "$STAGED_PROD_FILES" ]; then
  MOCK_HITS=$(printf '"'"'%s\n'"'"' "$STAGED_PROD_FILES" | while IFS= read -r f; do git diff --cached -U0 -- "$f"; done | grep -E '"'"'^\+[^+]'"'"' | grep -viE '"'"'allow-mock'"'"' | grep -iE '"'"'\b(mockData|fakeData|dummyData|sampleData|demoData|fallbackData|mockUsers|mockList|MOCK_[A-Z0-9_]+)\b|TODO:.*replace with (real|api|db)'"'"' || true)
  if [ ! -z "$MOCK_HITS" ]; then
    echo "❌ [ProjectOrchestrator Linter] Anti-Mock Guard FAILED: Mock/fake data detected in production staged files:"
    echo "$MOCK_HITS" | head -n 5
    echo "Remove mock data and connect to the real DB/API (or render an Empty State). Use '"'"'# allow-mock'"'"' only if explicitly authorized."
    HAS_ERROR=1
  fi
fi

# === 6. v2.0: Optional AIStateValidator check (B2 / F4) ===
# Assumes tools/validators.py is located at repository root; skips with warning if click is not installed
if [ -f "tools/validators.py" ] && [ -d ".ai" ]; then
  PY_BIN=$(command -v python3 || command -v python || true)
  if [ ! -z "$PY_BIN" ]; then
    if "$PY_BIN" -c "import click" >/dev/null 2>&1; then
      if ! "$PY_BIN" tools/validators.py validate-ai-dir .ai; then
        echo "❌ [ProjectOrchestrator Linter] AIStateValidator FAILED"
        HAS_ERROR=1
      fi
    else
      echo "⚠️ [ProjectOrchestrator Linter] Skipping AIStateValidator (python module 'click' not installed)"
    fi
  fi
fi

# === Final result ===
if [ "$HAS_ERROR" -eq 1 ]; then
  echo "❌ [ProjectOrchestrator Linter] Document integrity check FAILED (see errors above)"
  exit 1
fi

echo "✅ [ProjectOrchestrator Linter] Document integrity check passed (v2.0)"
'
        mkdir -p "$GIT_DIR/hooks"
        if [[ -f "$HOOK_FILE" ]]; then
            backup_file "$HOOK_FILE"
            echo "  *️⃣  Existing pre-commit hook backed up as pre-commit.bak"
        fi
        echo "$HOOK_CONTENT" > "$HOOK_FILE"
        chmod +x "$HOOK_FILE"
        echo ""
        echo "✅ Git pre-commit hook installed to $HOOK_FILE"
        echo "   Features: NEXT/TASKS consistency, Audit Trail hash check, Anti-Mock Guard"
    fi
fi

# ============================================================
# 完成 — 检查错误并设置退出码
# ============================================================

echo ""
if [[ $MISSING_TEMPLATES -gt 0 || $MISSING_ADAPTERS -gt 0 || $UNKNOWN_IDES -gt 0 || $HOOK_ERRORS -gt 0 ]]; then
    echo "⚠️ 初始化完成（有错误）"
    if [[ $MISSING_TEMPLATES -gt 0 ]]; then
        echo "  ❌ 缺失模板文件: $MISSING_TEMPLATES 个"
    fi
    if [[ $MISSING_ADAPTERS -gt 0 ]]; then
        echo "  ❌ 缺失适配器文件: $MISSING_ADAPTERS 个"
    fi
    if [[ $UNKNOWN_IDES -gt 0 ]]; then
        echo "  ❌ 未知 IDE 参数: $UNKNOWN_IDES 个"
    fi
    if [[ $HOOK_ERRORS -gt 0 ]]; then
        echo "  ❌ Hook 安装失败: $HOOK_ERRORS 个（缺少 .git 目录）"
    fi
    echo "  请检查源目录完整性与参数: $SKILL_SOURCE"
    exit 1
fi

echo "✨ 初始化完成！"
echo ""
echo "ProjectOrchestrator Skill v2.0: 7-Mode自动化运作流程"
echo ""
echo "├─ MODE 1: Context Audit        (加载项目状态)"
echo "├─ MODE 2: One-Card Gate         (单卡开工契约，批准后冻结)"
echo "├─ MODE 3: Implementation       (执行编码 → Hard Stop 物理停机)"
echo "├─ MODE 4: Tiered Validation    (分级验证 + 防同谋自验检查)"
echo "├─ MODE 5: Iron Triangle Gate   (铁三角门禁: 代码变更+Exit Code 0+Git Commit)"
echo "├─ MODE 6: Skill Evolution      (提案改进，按需)"
echo "└─ New Conversation             (收口后推荐新开对话，切断上下文污染)"
echo ""
echo "🚀 快速开始 (3步):"
echo ""
echo "  1️⃣  在您的IDE (已安装: $INSTALLED_ADAPTERS) 打开对话"
echo ""
echo "  2️⃣  说这条命令:"
echo ""
echo '      继续项目'
echo ""
echo "  3️⃣  AI会自动执行 Mode 1 → Mode 2 (单卡契约) → 等待您说'执行' → Mode 3 (编码+硬停机) → Mode 4-5"
echo ""
echo "💡 提示:"
echo "  • Mode 2 生成单卡开工契约，批准后验收断言冻结，不可篡改"
echo "  • Mode 3 编码完成后物理硬停机，必须人工确认才进入验证"
echo "  • Mode 5 铁三角门禁: 需 Git Commit + Exit Code 0 才能收口"
echo "  • 如要调整规划，说'改一下'或'重新规划'"
echo ""
