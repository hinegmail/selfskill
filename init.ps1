<#
.SYNOPSIS
    ProjectOrchestrator initialization script (Windows PowerShell)

.DESCRIPTION
    Creates .ai/ directory structure in target project and installs IDE adapters.

.PARAMETER Path
    Target project path. Default: current directory.

.PARAMETER IDE
    IDE adapters to install. Default: auto (detect existing IDE configs in target project).
    Options: auto, cursor, cursor-legacy, cline, windsurf, claude, gemini, agents, antigravity, kiro, all

.PARAMETER Lite
    Enable lite mode (only 7 core .ai/ files + MODE_REFERENCE.md, README.md).

.PARAMETER Micro
    Enable micro mode (only 4 core .ai/ files: NEXT.md, STATUS.md, LESSONS.md, TEST_LOG.md + MODE_REFERENCE.md, README.md).

.PARAMETER SkillSource
    SelfSkill project root (containing skill.md, templates/, adapters/).
    Auto-detected by default.

.PARAMETER Force
    Force overwrite existing .ai/ files (creates .bak backups before overwriting).

.PARAMETER InstallHook
    Install Git pre-commit hook (Anti-Mock Guard + integrity checks) into .git/hooks/pre-commit.

.EXAMPLE
    .\init.ps1 -Path "D:\Projects\MyApp" -IDE "cursor,cline" -Lite
    .\init.ps1 -Path "." -IDE "all" -Force
    .\init.ps1
#>

param(
    [string]$Path = ".",
    [string]$IDE = "auto",
    [switch]$Lite,
    [switch]$Micro,
    [string]$SkillSource = "",
    [switch]$Force,
    [switch]$InstallHook
)

$ErrorActionPreference = "Stop"

# Track errors for proper exit codes
$script:MissingTemplates = 0
$script:MissingAdapters = 0
$script:UnknownIdes = 0
$script:HookErrors = 0

# Detect SelfSkill source directory
if (-not $SkillSource) {
    $SkillSource = Split-Path -Parent $MyInvocation.MyCommand.Path
}

$TemplatesDir = Join-Path $SkillSource "templates\ai"
$AdaptersDir = Join-Path $SkillSource "adapters"

# Validate source
if (-not (Test-Path (Join-Path $SkillSource "skill.md"))) {
    Write-Error "ERROR: skill.md not found. Check SkillSource path: $SkillSource"
    exit 1
}

# Resolve target path
$TargetPath = Resolve-Path $Path -ErrorAction SilentlyContinue
if (-not $TargetPath) {
    $TargetPath = $Path
}

$AiDir = Join-Path $TargetPath ".ai"

$modeLabel = "Full"
if ($Micro) { $modeLabel = "Micro" }
elseif ($Lite) { $modeLabel = "Lite" }

Write-Host ""
Write-Host "[AI] ProjectOrchestrator Init" -ForegroundColor Cyan
Write-Host "  Target: $TargetPath" -ForegroundColor Gray
Write-Host "  Mode:   $modeLabel" -ForegroundColor Gray
Write-Host "  IDE:    $IDE" -ForegroundColor Gray
Write-Host ""

# ============================================================
# Create .ai/ directory
# ============================================================

if (-not (Test-Path $AiDir)) {
    New-Item -ItemType Directory -Path $AiDir -Force | Out-Null
    Write-Host "[+] Created .ai/ directory" -ForegroundColor Green
}
else {
    Write-Host "[=] .ai/ directory exists, skipping existing files" -ForegroundColor Yellow
}

# Micro mode: 4 core files (+ $alwaysFiles: MODE_REFERENCE.md, README.md)
# TEST_LOG.md is required by Mode 4/5
$microFiles = @("NEXT.md", "STATUS.md", "LESSONS.md", "TEST_LOG.md")

# Core files (both Lite and Full)
$coreFiles = @("requirements.md", "DESIGN.md", "TASKS.md", "STATUS.md", "NEXT.md", "STEERING.md", "TEST_LOG.md")

# Full mode extra files
$fullFiles = @("RULES.md", "DECISIONS.md", "LESSONS.md", "EVOLUTION_PROPOSALS.md")

# MODE_REFERENCE.md and README.md are always installed (needed by compact adapters)
$alwaysFiles = @("MODE_REFERENCE.md", "README.md")

# 复制模板文件函数，如果指定了 -Force 则强制覆盖已存在的文件（先备份）
function Backup-File {
    param([string]$FilePath)
    if (Test-Path $FilePath) {
        Copy-Item $FilePath "${FilePath}.bak" -Force
    }
}

function Copy-TemplateFile {
    param([string]$FileName)
    $src = Join-Path $TemplatesDir $FileName
    $dst = Join-Path $AiDir $FileName
    $exists = Test-Path $dst
    if ($Force -or -not $exists) {
        if (Test-Path $src) {
            if ($exists) { Backup-File $dst }
            Copy-Item $src $dst -Force
            if ($exists) {
                Write-Host "  [*] .ai/$FileName (overwritten, backup as .bak)" -ForegroundColor Green
            } else {
                Write-Host "  [+] .ai/$FileName" -ForegroundColor Green
            }
        }
        else {
            Write-Host "  [!] Template missing: $FileName" -ForegroundColor Red
            $script:MissingTemplates++
        }
    }
    else {
        Write-Host "  [=] .ai/$FileName (exists, skipped)" -ForegroundColor DarkGray
    }
}

# F4/M2: Check installed .ai/MODE_REFERENCE.md version BEFORE $alwaysFiles overwrites it
$skillMdEarly = Join-Path $SkillSource "skill.md"
$installedMrefEarly = Join-Path $AiDir "MODE_REFERENCE.md"
if ((Test-Path $skillMdEarly) -and (Test-Path $installedMrefEarly)) {
    $svEarly = [regex]::Match((Get-Content $skillMdEarly -Raw -Encoding UTF8), 'Skill (v\d+\.\d+(?:\.\d+)?)')
    $imvEarly = [regex]::Match((Get-Content $installedMrefEarly -Raw -Encoding UTF8), 'Version\*\*:\s*(v\d+\.\d+(?:\.\d+)?)')
    if ($svEarly.Success) {
        if (-not $imvEarly.Success) {
            Write-Host "  [!] Version unknown (missing Version header): .ai/MODE_REFERENCE.md (updating now)" -ForegroundColor Yellow
        } elseif ($svEarly.Groups[1].Value -ne $imvEarly.Groups[1].Value) {
            Write-Host "  [!] Version mismatch (installed): skill.md=$($svEarly.Groups[1].Value) vs .ai/MODE_REFERENCE.md=$($imvEarly.Groups[1].Value) (updating now)" -ForegroundColor Yellow
        }
    }
}

# Always install MODE_REFERENCE.md (compact adapters reference it) — force overwrite
# MODE_REFERENCE.md is a generated skill template (not project data), must always stay in sync
foreach ($file in $alwaysFiles) {
    $src = Join-Path $TemplatesDir $file
    $dst = Join-Path $AiDir $file
    if (Test-Path $src) {
        $exists = Test-Path $dst
        if ($exists) { Backup-File $dst }
        Copy-Item $src $dst -Force
        if ($exists) {
            Write-Host "  [*] .ai/$file (updated, backup created)" -ForegroundColor Green
        } else {
            Write-Host "  [+] .ai/$file" -ForegroundColor Green
        }
    }
    else {
        Write-Host "  [!] Template missing: $file" -ForegroundColor Red
        $script:MissingTemplates++
    }
}

if ($Micro) {
    # Micro mode: only essential runtime files
    foreach ($file in $microFiles) {
        Copy-TemplateFile $file
    }
}
else {
    foreach ($file in $coreFiles) {
        Copy-TemplateFile $file
    }

    if (-not $Lite) {
        foreach ($file in $fullFiles) {
            Copy-TemplateFile $file
        }
    }
}

# ============================================================
# Auto-fill RULES.md placeholders from design.md
# ============================================================

# F5: Ensure .ai/.gitignore ignores *.bak backups so Stage 2 never commits them
$aiGitignore = Join-Path $AiDir ".gitignore"
if (-not (Test-Path $aiGitignore)) {
    Set-Content -Path $aiGitignore -Value "*.bak`n" -Encoding UTF8 -NoNewline
} else {
    $giContent = Get-Content $aiGitignore -Raw -Encoding UTF8
    if ($giContent -notmatch '(?m)^\*\.bak\s*$') {
        Add-Content -Path $aiGitignore -Value "`n*.bak" -Encoding UTF8
    }
}

$rulesPath = Join-Path $AiDir "RULES.md"
if ((Test-Path $rulesPath) -and -not $Micro -and -not $Lite) {
    $rulesContent = Get-Content $rulesPath -Raw -Encoding UTF8

    # Check if placeholders exist
    $hasPlaceholders = $rulesContent -match '\{auth_middleware_name\}' -or $rulesContent -match '\{语言 1\}' -or $rulesContent -match '\{spaces / tabs\}'
    # Only auto-fill on fresh install (no .bak = file was just created, not overwritten)
    $isFreshTemplate = $true
    $bakPath = "${rulesPath}.bak"
    if (Test-Path $bakPath) {
        $bakContent = Get-Content $bakPath -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
        if ($bakContent -and -not ($bakContent -match '\{auth_middleware_name\}')) {
            $isFreshTemplate = $false
        }
    }
    if ($hasPlaceholders -and $isFreshTemplate) {
        # Read design.md for tech stack inference
        $designPath = Join-Path $AiDir "design.md"
        $designContent = ""
        if (Test-Path $designPath) {
            $designContent = Get-Content $designPath -Raw -Encoding UTF8
        }
        # Also check DESIGN.md (uppercase)
        if ([string]::IsNullOrEmpty($designContent)) {
            $designPathUpper = Join-Path $AiDir "DESIGN.md"
            if (Test-Path $designPathUpper) {
                $designContent = Get-Content $designPathUpper -Raw -Encoding UTF8
            }
        }

        # C2: Back up RULES.md if it differs from source template before auto-fill
        $rulesTemplatePath = Join-Path $TemplatesDir "RULES.md"
        if (Test-Path $rulesTemplatePath) {
            $tplRaw = Get-Content $rulesTemplatePath -Raw -Encoding UTF8
            if ($rulesContent -ne $tplRaw) {
                Backup-File $rulesPath
                Write-Host "  [*] RULES.md differs from template, backed up as RULES.md.bak" -ForegroundColor Green
            }
        }

        # Only auto-fill if DESIGN.md exists and is NOT an unfilled template
        # NOTE: Keep these template marker patterns synced with templates/ai/DESIGN.md!
        $designIsReal = (-not [string]::IsNullOrWhiteSpace($designContent)) -and -not ($designContent -match '(?m)^# 项目名称|\[如 React|\[简述系统整体架构设计|\{项目名称\}|\{待填写\}|\{服务名称\}|\{核心技术选型\}')
        if (-not $designIsReal) {
            Write-Host "  [=] RULES.md kept template placeholders (DESIGN.md not filled yet, wait for Mode 0)" -ForegroundColor Yellow
        }
        else {
            # Heuristic: detect primary language from real design content (NO fabricated Python default; F5 React != TS)
            $lang = ""; $style = ""; $indent = ""
            if ($designContent -match "TypeScript|\.tsx?(?![A-Za-z])") {
                $lang = "TypeScript"; $style = "ESLint + Prettier"; $indent = "2 spaces"
            } elseif ($designContent -match "JavaScript|React|Vue|Angular|Node\.js|Express|Next\.js") {
                $lang = "JavaScript"; $style = "ESLint + Prettier"; $indent = "2 spaces"
            } elseif ($designContent -match "\bPython\b|FastAPI|Django|Flask") {
                $lang = "Python"; $style = "PEP 8 + mypy 类型检查"; $indent = "4 spaces"
            } elseif ($designContent -match "(?m)\bGo\b|Golang") {
                $lang = "Go"; $style = "gofmt + go vet"; $indent = "tabs"
            } elseif ($designContent -match "Rust") {
                $lang = "Rust"; $style = "rustfmt + clippy"; $indent = "4 spaces"
            } elseif ($designContent -match "\bJava\b|\bSpring\b") {
                $lang = "Java"; $style = "Google Java Style + Checkstyle"; $indent = "4 spaces"
            }

            if ([string]::IsNullOrEmpty($lang)) {
                Write-Host "  [=] RULES.md kept template placeholders (DESIGN.md matched no known tech stack)" -ForegroundColor Yellow
            }
            else {
                # F5: Only replace {auth_middleware_name} when an auth signal exists (no fabrication)
                $authMiddleware = ""
                if ($designContent -match "JWT|json.web.token") {
                    $authMiddleware = "JWT"
                } elseif ($designContent -match "OAuth") {
                    $authMiddleware = "OAuth 2.0"
                } elseif ($designContent -match "Session|session.based") {
                    $authMiddleware = "Session"
                }

                if (-not [string]::IsNullOrEmpty($authMiddleware)) {
                    $rulesContent = $rulesContent -replace '\{auth_middleware_name\}', $authMiddleware
                }
                $rulesContent = $rulesContent -replace '\{语言 1\}', $lang
                $rulesContent = $rulesContent -replace '\{风格指南，如 PEP 8 / ESLint \+ Prettier\}', $style
                $rulesContent = $rulesContent -replace '\{spaces / tabs\}', $indent
                $rulesContent = $rulesContent -replace '\{e\.g\., 120\}', '120'

                Set-Content $rulesPath -Value $rulesContent -Encoding UTF8 -NoNewline
                $authDisplay = if ($authMiddleware) { $authMiddleware } else { "unchanged" }
                Write-Host "  [+] RULES.md placeholders auto-filled (lang=$lang, auth=$authDisplay)" -ForegroundColor Green
            }
        }
    }
}

# ============================================================
# Install IDE adapters
# ============================================================

Write-Host ""
Write-Host "[AI] Installing IDE adapters" -ForegroundColor Cyan

# IDE detection map: IDE name -> { configDir, adapterFile, dstPath, label }
$ideConfigs = [ordered]@{
    "cursor"      = @{ Dst = ".cursor\rules\project-orchestrator.mdc";          Src = "cursor.mdc";             Label = ".cursor/rules/project-orchestrator.mdc" }
    "cursor-legacy"= @{ Dst = ".cursorrules";                                        Src = "cursorrules";            Label = ".cursorrules" }
    "cline"       = @{ Dst = ".clinerules\project-orchestrator.md";                Src = "clinerules.md";          Label = ".clinerules/project-orchestrator.md" }
    "windsurf"    = @{ Dst = ".windsurfrules";                                     Src = "windsurfrules.md";        Label = ".windsurfrules" }
    "claude"      = @{ Dst = "CLAUDE.md";                                           Src = "CLAUDE.md";              Label = "CLAUDE.md" }
    "gemini"      = @{ Dst = ".gemini\styleguide.md";                              Src = "gemini_styleguide.md";   Label = ".gemini/styleguide.md" }
    "agents"      = @{ Dst = "AGENTS.md";                                           Src = "AGENTS.md";              Label = "AGENTS.md" }
    "antigravity" = @{ Dst = ".agents\skills\project-orchestrator\SKILL.md";           Src = "ANTIGRAVITY.md";         Label = ".agents/skills/project-orchestrator/SKILL.md" }
    "kiro"        = @{ Dst = "KIRO_AGENT.md";                                      Src = "KIRO_AGENT.md";          Label = "KIRO_AGENT.md" }
}

# Detect which IDEs already have config directories in the target project
# This helps "auto" mode install only relevant adapters
$ideDetectMap = [ordered]@{
    "cursor"      = ".cursor"
    "cursor-legacy" = ".cursorrules"
    "cline"       = ".clinerules"
    "windsurf"    = ".windsurfrules"
    "gemini"      = ".gemini"
}

# All selectable IDE names (order matters for menu numbering)
$ideNames = @("cursor", "cursor-legacy", "cline", "windsurf", "claude", "gemini", "agents", "antigravity", "kiro")

# F5: Normalize $IDE to lowercase before checking auto/all
$IDE = $IDE.Trim().ToLower()
if ($IDE -eq "auto" -or $IDE -eq "all") {
    # Detect which IDEs already have config directories in the target project
    $ideDetectMap = @{
        "cursor"        = ".cursor"
        "cursor-legacy" = ".cursorrules"
        "cline"         = ".clinerules"
        "windsurf"      = ".windsurfrules"
        "gemini"        = ".gemini"
        "claude"        = "CLAUDE.md"
        "agents"        = "AGENTS.md"
        "antigravity"   = ".agents\skills\project-orchestrator\SKILL.md"
        "kiro"          = "KIRO_AGENT.md"
    }
    $detectedIdes = @()
    foreach ($name in $ideNames) {
        $checkPath = Join-Path $TargetPath $ideDetectMap[$name]
        if (Test-Path $checkPath) {
            $detectedIdes += $name
        }
    }

    # If user explicitly passed -IDE all, skip the menu and install everything
    if ($IDE -eq "all") {
        $ideList = $ideNames
    }
    else {
        # Interactive multi-select menu
        Write-Host ""
        Write-Host "  Select IDE adapters to install:" -ForegroundColor Cyan
        Write-Host "  (Enter numbers separated by commas/space, e.g. 1,3,5 — or 'all' — or press Enter for detected only)" -ForegroundColor DarkGray
        Write-Host ""
        Write-Host "  [0] other (copy AGENTS.md - universal format for any IDE)" -ForegroundColor DarkGray
        for ($i = 0; $i -lt $ideNames.Count; $i++) {
            $n = $i + 1
            $name = $ideNames[$i]
            $marker = if ($detectedIdes -contains $name) { " ✓ (detected)" } else { "" }
            $color = if ($detectedIdes -contains $name) { "Green" } else { "Gray" }
            Write-Host "  [$n] $name$marker" -ForegroundColor $color
        }
        Write-Host ""
        
        try {
            $ideInput = Read-Host "  Choice"
        }
        catch {
            $ideInput = $null
        }
        if ($null -eq $ideInput) {
            Write-Host ""
            Write-Host "  [!] Non-interactive environment detected (stdin EOF)." -ForegroundColor Red
            Write-Host "  Please specify with -IDE <list>, e.g.: .\init.ps1 -IDE cursor,cline" -ForegroundColor Yellow
            Write-Host "  Or use -IDE all to install all adapters: .\init.ps1 -IDE all" -ForegroundColor Yellow
            exit 1
        }
        $ideInput = $ideInput.Trim()
        
        if ([string]::IsNullOrWhiteSpace($ideInput)) {
            # Default: detected IDEs only. If none detected, warn and exit.
            if ($detectedIdes.Count -gt 0) {
                $ideList = $detectedIdes
            } else {
                Write-Host "  [!] No IDE detected and no selection made." -ForegroundColor Yellow
                Write-Host "  Please specify with -IDE <list>, e.g.: .\init.ps1 -IDE cursor,cline" -ForegroundColor Yellow
                Write-Host "  Or use -IDE all to install all adapters." -ForegroundColor Yellow
                exit 1
            }
        }
        elseif ($ideInput -eq "all") {
            $ideList = $ideNames
        }
        elseif ($ideInput -match '(^|[, ]+)0([, ]+|$)') {
            # C1: Reject mixing 0 with other numbers (e.g., 0,1)
            if ($ideInput -notmatch '^\s*0\s*$') {
                Write-Host "  [!] Invalid menu selection: '$ideInput' (0 cannot be combined with other numbers)" -ForegroundColor Red
                exit 1
            }
            $ideList = @("agents")
            Write-Host "  Installing AGENTS.md (universal format for any IDE)." -ForegroundColor Cyan
        }
        else {
            # Parse number selections — reject any invalid/out-of-range token (C1)
            $ideList = @()
            $tokens = $ideInput -split "[,\s]+" | Where-Object { $_ -ne "" }
            foreach ($n in $tokens) {
                if ($n -notmatch '^\d+$') {
                    Write-Host "  [!] Invalid menu item: '$n'" -ForegroundColor Red
                    exit 1
                }
                $idx = [int]$n - 1
                if ($idx -lt 0 -or $idx -ge $ideNames.Count) {
                    Write-Host "  [!] Menu number out of range: '$n' (allowed: 1-$($ideNames.Count) or 0)" -ForegroundColor Red
                    exit 1
                }
                $ideList += $ideNames[$idx]
            }
            if ($ideList.Count -eq 0) {
                Write-Host "  [!] No valid selection. Please specify with -IDE <list>." -ForegroundColor Red
                exit 1
            }
        }
    }
}
else {
    # User explicitly specified IDE list — reject empty (C1) and normalize case
    $ideClean = $IDE.Trim().ToLower()
    if ([string]::IsNullOrWhiteSpace($ideClean)) {
        Write-Host "  [!] -IDE cannot be empty. Specify e.g.: .\init.ps1 -IDE cursor,cline or -IDE all" -ForegroundColor Red
        exit 1
    }
    if ($ideClean -eq "other" -or $ideClean -eq "agents" -or $ideClean -eq "skill") {
        if ($ideClean -eq "skill") {
            # Legacy: skill mode copies skill.md to project root
            $ideList = @("other")
            Write-Host "  Copying skill.md to project root." -ForegroundColor Cyan
        } else {
            # New behavior: other/agents mode installs AGENTS.md (universal format)
            $ideList = @("agents")
            Write-Host "  Installing AGENTS.md (universal format for any IDE)." -ForegroundColor Cyan
        }
    }
    else {
        $ideList = @($ideClean -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
        if ($ideList.Count -eq 0) {
            Write-Host "  [!] -IDE contains no valid IDE names." -ForegroundColor Red
            exit 1
        }
    }
}

# B2/F4: Compare skill.md version against source MODE_REFERENCE.md, installed .ai/MODE_REFERENCE.md, and source adapters
$skillMdPath = Join-Path $SkillSource "skill.md"
if (Test-Path $skillMdPath) {
    $skillVerMatch = [regex]::Match((Get-Content $skillMdPath -Raw -Encoding UTF8), 'Skill (v\d+\.\d+(?:\.\d+)?)')
    if ($skillVerMatch.Success) {
        $skillVer = $skillVerMatch.Groups[1].Value
        $verTargets = @((Join-Path $TemplatesDir "MODE_REFERENCE.md"), (Join-Path $AiDir "MODE_REFERENCE.md"))
        if (Test-Path $AdaptersDir) {
            Get-ChildItem $AdaptersDir -File | Where-Object { $_.Extension -in ".md", ".mdc" } | ForEach-Object { $verTargets += $_.FullName }
        }
        foreach ($vt in $verTargets) {
            if (Test-Path $vt) {
                $m = [regex]::Match((Get-Content $vt -Raw -Encoding UTF8), 'Version\*\*:\s*(v\d+\.\d+(?:\.\d+)?)')
                if (-not $m.Success) {
                    Write-Host "  [!] Version unknown (missing Version header): $vt" -ForegroundColor Yellow
                } elseif ($m.Groups[1].Value -ne $skillVer) {
                    Write-Host "  [!] Version mismatch: skill.md=$skillVer vs $vt=$($m.Groups[1].Value). Run: python tools/adapter_generator.py" -ForegroundColor Yellow
                }
            }
        }
    }
}

# 安装 IDE 适配器函数，适配器（规则文件）在存在时总是强制覆盖更新
function Install-Adapter {
    param([string]$SrcFile, [string]$DstFile, [string]$Label)
    if (Test-Path $SrcFile) {
        $parentDir = Split-Path -Parent $DstFile
        if (-not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }
        $exists = Test-Path $DstFile
        if ($exists) { Backup-File $DstFile }
        Copy-Item $SrcFile $DstFile -Force
        if ($exists) {
            Write-Host "  [*] $Label (updated, backup as .bak)" -ForegroundColor Green
        } else {
            Write-Host "  [+] $Label" -ForegroundColor Green
        }
    }
    else {
        Write-Host "  [!] Adapter template missing: $Label" -ForegroundColor Red
        $script:MissingAdapters++
    }
}

# Function to install skill file (copy skill.md to project root)
function Install-SkillFiles {
    $skillSrc = Join-Path $SkillSource "skill.md"
    $skillDst = Join-Path $TargetPath "skill.md"
    if (Test-Path $skillSrc) {
        $exists = Test-Path $skillDst
        if ($exists) { Backup-File $skillDst }
        Copy-Item $skillSrc $skillDst -Force
        if ($exists) {
            Write-Host "  [*] skill.md (updated, backup as .bak)" -ForegroundColor Green
        } else {
            Write-Host "  [+] skill.md" -ForegroundColor Green
        }
    }
}

$installedAdapters = @()
foreach ($ideItem in $ideList) {
    $key = $ideItem.ToLower()
    if ($key -eq "other" -or $key -eq "skill") {
        Install-SkillFiles
        $installedAdapters += $key
    }
    elseif ($ideConfigs.Contains($key)) {
        $cfg = $ideConfigs[$key]
        $src = Join-Path $AdaptersDir $cfg.Src
        $dst = Join-Path $TargetPath $cfg.Dst
        Install-Adapter $src $dst $cfg.Label
        $installedAdapters += $key
    }
    else {
        Write-Host "  [!] Unknown IDE: $ideItem" -ForegroundColor Red
        $script:UnknownIdes++
    }
}

# Clean up adapters that exist in target but were NOT selected this run
# Only in auto mode (interactive menu) — not when user explicitly passed -IDE
if ($IDE -eq "auto") {
    foreach ($key in $ideConfigs.Keys) {
        if ($installedAdapters -notcontains $key) {
            $cfg = $ideConfigs[$key]
            $dst = Join-Path $TargetPath $cfg.Dst
            # Only remove if it's a ProjectOrchestrator adapter
            if (Test-Path $dst) {
                $content = Get-Content $dst -Raw -ErrorAction SilentlyContinue
                # Safety: require BOTH the adapter signature (MODE_REFERENCE.md reference)
                # AND the ProjectOrchestrator name, OR the canonical project-orchestrator filename
                # This prevents deleting user-authored files that merely mention "ProjectOrchestrator"
                if (($content -match "ProjectOrchestrator" -and $content -match "MODE_REFERENCE\.md") -or
                    $cfg.Label -match "project-orchestrator\.(mdc|md)$") {
                    Backup-File $dst
                    Remove-Item $dst -Force
                    Write-Host "  [-] $($cfg.Label) (removed — not selected, backup as .bak)" -ForegroundColor DarkGray
                }
            }
        }
    }
    # Also clean up legacy ANTIGRAVITY.md (old install path, now moved to .agents/skills/)
    $legacyAntigravity = Join-Path $TargetPath "ANTIGRAVITY.md"
    if (Test-Path $legacyAntigravity) {
        $content = Get-Content $legacyAntigravity -Raw -ErrorAction SilentlyContinue
        if ($content -match "ProjectOrchestrator" -and $content -match "MODE_REFERENCE\.md") {
            Backup-File $legacyAntigravity
            Remove-Item $legacyAntigravity -Force
            Write-Host "  [-] ANTIGRAVITY.md (removed — legacy path, backup as .bak)" -ForegroundColor DarkGray
        }
    }
    # Clean up empty IDE config directories left behind
    $ideDirsToCheck = @(
        ".cursor\rules",
        ".cursor",
        ".clinerules",
        ".gemini",
        ".agents\skills\project-orchestrator",
        ".agents\skills",
        ".agents"
    )
    foreach ($dir in $ideDirsToCheck) {
        $dirPath = Join-Path $TargetPath $dir
        if (Test-Path $dirPath) {
            $remaining = Get-ChildItem $dirPath -Recurse -File -ErrorAction SilentlyContinue
            if ($remaining.Count -eq 0) {
                Remove-Item $dirPath -Force -Recurse
                Write-Host "  [-] $dir/ (removed — empty directory)" -ForegroundColor DarkGray
            }
        }
    }
}

# ============================================================
# Post-init: Detect unpopulated template files
# ============================================================

# Check if source documents have real content (not just templates)
# All three template files share the H1 pattern: "# 项目名称 - <type>"
# This is the strongest indicator that a file is an unfilled template
$reqFile = Join-Path $AiDir "requirements.md"
$designFile = Join-Path $AiDir "DESIGN.md"
$tasksFile = Join-Path $AiDir "TASKS.md"
$statusFile = Join-Path $AiDir "STATUS.md"
$steeringFile = Join-Path $AiDir "STEERING.md"

# Template detection patterns:
# - "# 项目名称 -" appears in all three source template H1 headings (real projects use actual names)
# - "{待" appears in STATUS.md and STEERING.md templates
# - "预计总周期" appears in TASKS.md template
# - "[简述" appears in requirements.md and DESIGN.md templates
# - "[如 " appears in DESIGN.md template
$reqTemplatePattern = '\{待|# 项目名称 -|\[简述'
$designTemplatePattern = '\{待|# 项目名称 -|\[简述|\[如 '
$tasksTemplatePattern = '# 项目名称 -|预计总周期'

$hasRealRequirements = (Test-Path $reqFile) -and -not ((Get-Content $reqFile -Raw -ErrorAction SilentlyContinue) -match $reqTemplatePattern)
$hasRealDesign = (Test-Path $designFile) -and -not ((Get-Content $designFile -Raw -ErrorAction SilentlyContinue) -match $designTemplatePattern)
$hasRealTasks = (Test-Path $tasksFile) -and -not ((Get-Content $tasksFile -Raw -ErrorAction SilentlyContinue) -match $tasksTemplatePattern)
$statusIsTemplate = (Test-Path $statusFile) -and ((Get-Content $statusFile -Raw -ErrorAction SilentlyContinue) -match '\{待|0 / 0 任务')
$steeringIsTemplate = (Test-Path $steeringFile) -and ((Get-Content $steeringFile -Raw -ErrorAction SilentlyContinue) -match '\{待填写\}|\{项目名称\}|\{待提取\}')

# All three source docs must have real content to use auto-extraction.
# If ANY source doc is a template, the Interactive Setup Wizard must be launched instead.
$allSourcesReal = $hasRealRequirements -and $hasRealDesign -and $hasRealTasks
$anySourceTemplate = -not $allSourcesReal

if ($allSourcesReal -and ($statusIsTemplate -or $steeringIsTemplate)) {
    Write-Host ""
    Write-Host "⚠️ [Template Placeholder Detected]" -ForegroundColor Yellow
    Write-Host "  Source documents (requirements.md, DESIGN.md, TASKS.md) have real content," -ForegroundColor Yellow
    Write-Host "  but STATUS.md and/or STEERING.md are still template placeholders." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "📋 Copy the following command and send it to your AI assistant:" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  ┌─────────────────────────────────────────────────────────────────────┐" -ForegroundColor Cyan
    Write-Host "  │ 执行 Mode 0 初始化：检测到 STATUS.md 和 STEERING.md 仍是模板占位符。 │" -ForegroundColor White
    Write-Host "  │ 请从 requirements.md、DESIGN.md 和 TASKS.md 提取真实内容，填充：     │" -ForegroundColor White
    Write-Host "  │ 1. STEERING.md — 提取项目名称、核心价值、技术栈、架构模块、里程碑    │" -ForegroundColor White
    Write-Host "  │ 2. STATUS.md — 填充 TL;DR、项目进度、里程碑执行状态、当前活跃任务     │" -ForegroundColor White
    Write-Host "  │ 3. NEXT.md — 从 TASKS.md 找第一个未完成任务 [ ]，修正文件路径        │" -ForegroundColor White
    Write-Host "  │ 完成后输出初始化报告。                                               │" -ForegroundColor White
    Write-Host "  └─────────────────────────────────────────────────────────────────────┘" -ForegroundColor Cyan
    Write-Host ""
}
elseif ($anySourceTemplate -and ($statusIsTemplate -or $steeringIsTemplate)) {
    Write-Host ""
    Write-Host "⚠️ [Template Placeholder Detected]" -ForegroundColor Yellow
    Write-Host "  Source documents (requirements.md, DESIGN.md, TASKS.md) are still templates." -ForegroundColor Yellow
    Write-Host "  Runtime files (STATUS.md, STEERING.md) are also templates." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "📋 Copy the following command and send it to your AI assistant:" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  ┌─────────────────────────────────────────────────────────────────────┐" -ForegroundColor Cyan
    Write-Host "  │ 启动项目                                                             │" -ForegroundColor White
    Write-Host "  │                                                                       │" -ForegroundColor White
    Write-Host "  │ (触发 Mode 0 交互式初始化向导，AI 将询问 3 个问题后                   │" -ForegroundColor DarkGray
    Write-Host "  │  自动生成 requirements.md、DESIGN.md、TASKS.md，                     │" -ForegroundColor DarkGray
    Write-Host "  │  再填充 STEERING.md、STATUS.md、NEXT.md)                              │" -ForegroundColor DarkGray
    Write-Host "  └─────────────────────────────────────────────────────────────────────┘" -ForegroundColor Cyan
    Write-Host ""
}
elseif ($statusIsTemplate -or $steeringIsTemplate) {
    Write-Host ""
    Write-Host "⚠️ STATUS.md/STEERING.md contain template placeholders." -ForegroundColor Yellow
    Write-Host "  In your IDE, say: 启动项目  (to launch the Interactive Setup Wizard)" -ForegroundColor Yellow
    Write-Host ""
}

# ============================================================
# Install Git Pre-Commit Hook (optional, -InstallHook)
# ============================================================

if ($InstallHook) {
    $GitDir = Join-Path $TargetPath ".git"
    if (-not (Test-Path $GitDir -PathType Container)) {
        Write-Host ""
        Write-Host "❌  -InstallHook: No .git directory found at $TargetPath" -ForegroundColor Red
        Write-Host "   Initialize a git repository first: git init"
        $script:HookErrors++
    } else {
        $HookFile = Join-Path $GitDir "hooks\pre-commit"
        $HookContent = @'
#!/bin/sh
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
  LAST_UPDATE=$(grep "上次全局审计时间" .ai/STATUS.md | cut -d':' -f2 | xargs)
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
STAGED_PROD_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep -Ev '(^|/)(tests?|specs?|__tests__|__mocks__|\.ai|docs|templates)/|\.(test|spec)\.' || true)
if [ ! -z "$STAGED_PROD_FILES" ]; then
  MOCK_HITS=$(printf '%s\n' "$STAGED_PROD_FILES" | while IFS= read -r f; do git diff --cached -U0 -- "$f"; done | grep -E '^\+[^+]' | grep -viE 'allow-mock' | grep -iE '\b(mockData|fakeData|dummyData|sampleData|demoData|fallbackData|mockUsers|mockList|MOCK_[A-Z0-9_]+)\b|TODO:.*replace with (real|api|db)' || true)
  if [ ! -z "$MOCK_HITS" ]; then
    echo "❌ [ProjectOrchestrator Linter] Anti-Mock Guard FAILED: Mock/fake data detected in production staged files:"
    echo "$MOCK_HITS" | head -n 5
    echo "Remove mock data and connect to the real DB/API (or render an Empty State). Use '# allow-mock' only if explicitly authorized."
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
'@
        $HooksDir = Join-Path $GitDir "hooks"
        if (-not (Test-Path $HooksDir)) {
            New-Item -ItemType Directory -Path $HooksDir -Force | Out-Null
        }
        if (Test-Path $HookFile) {
            Backup-File $HookFile
            Write-Host "  [*] Existing pre-commit hook backed up as pre-commit.bak" -ForegroundColor Green
        }
        $HookContentLF = $HookContent -replace "`r`n", "`n"
        $Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($HookFile, $HookContentLF, $Utf8NoBom)
        Write-Host ""
        Write-Host "✅ Git pre-commit hook installed to $HookFile" -ForegroundColor Green
        Write-Host "   Features: NEXT/TASKS consistency, Audit Trail hash check, Anti-Mock Guard" -ForegroundColor DarkGray
    }
}

# ============================================================
# Done
# ============================================================

Write-Host ""
if ($script:MissingTemplates -gt 0 -or $script:MissingAdapters -gt 0 -or $script:UnknownIdes -gt 0 -or $script:HookErrors -gt 0) {
    Write-Host "[!] Initialization completed with errors." -ForegroundColor Red
    if ($script:MissingTemplates -gt 0) {
        Write-Host "  Missing template files: $($script:MissingTemplates)" -ForegroundColor Red
    }
    if ($script:MissingAdapters -gt 0) {
        Write-Host "  Missing adapter files: $($script:MissingAdapters)" -ForegroundColor Red
    }
    if ($script:UnknownIdes -gt 0) {
        Write-Host "  Unknown IDE values: $($script:UnknownIdes)" -ForegroundColor Red
    }
    if ($script:HookErrors -gt 0) {
        Write-Host "  Hook install errors (missing .git): $($script:HookErrors)" -ForegroundColor Red
    }
    Write-Host "  Please check source directory integrity and arguments: $SkillSource" -ForegroundColor Yellow
    exit 1
}

Write-Host "[OK] Initialization complete!" -ForegroundColor Green
Write-Host ""
Write-Host "ProjectOrchestrator Skill v2.0: 7-Mode自动化运作流程" -ForegroundColor Cyan
Write-Host ""
Write-Host "├─ MODE 1: Context Audit        (加载项目状态)" -ForegroundColor Gray
Write-Host "├─ MODE 2: One-Card Gate         (单卡开工契约，批准后冻结)" -ForegroundColor Gray
Write-Host "├─ MODE 3: Implementation       (执行编码 → Hard Stop 物理停机)" -ForegroundColor Yellow
Write-Host "├─ MODE 4: Tiered Validation    (分级验证 + 防同谋自验检查)" -ForegroundColor Gray
Write-Host "├─ MODE 5: Iron Triangle Gate   (铁三角门禁: 代码变更+Exit Code 0+Git Commit)" -ForegroundColor Green
Write-Host "├─ MODE 6: Skill Evolution      (提案改进，按需)" -ForegroundColor Gray
Write-Host "└─ New Conversation             (收口后推荐新开对话，切断上下文污染)" -ForegroundColor DarkGray
Write-Host ""
Write-Host "🚀 快速开始 (3步):" -ForegroundColor Cyan
Write-Host ""
Write-Host "  1️⃣  在您的IDE (已安装: $($installedAdapters -join ', ')) 打开对话" -ForegroundColor White
Write-Host ""
Write-Host "  2️⃣  说这条命令:" -ForegroundColor White
Write-Host ""
Write-Host '      继续项目' -ForegroundColor Yellow
Write-Host ""
Write-Host "  3️⃣  AI会自动执行 Mode 1 → Mode 2 (单卡契约) → 等待您说'执行' → Mode 3 (编码+硬停机) → Mode 4-5" -ForegroundColor White
Write-Host ""
Write-Host "💡 提示:" -ForegroundColor Green
Write-Host "  • Mode 2 生成单卡开工契约，批准后验收断言冻结，不可篡改" -ForegroundColor DarkGray
Write-Host "  • Mode 3 编码完成后物理硬停机，必须人工确认才进入验证" -ForegroundColor DarkGray
Write-Host "  • Mode 5 铁三角门禁: 需 Git Commit + Exit Code 0 才能收口" -ForegroundColor DarkGray
Write-Host "  • 如要调整规划，说'改一下'或'重新规划'" -ForegroundColor DarkGray
Write-Host ""
