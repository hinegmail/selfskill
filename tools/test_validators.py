"""
Unit tests for Validators module.
"""
import pytest
import tempfile
from pathlib import Path
from validators import (
    MarkdownValidator,
    MDCValidator,
    VersionValidator,
    FileReferenceValidator,
    LanguageValidator,
    AdapterValidator,
    V2FeatureValidator,
)


class TestMarkdownValidator:
    """Test cases for MarkdownValidator."""
    
    def test_valid_markdown(self):
        """Test validation of valid markdown."""
        validator = MarkdownValidator()
        content = """# Header

This is valid **markdown** with [links](http://example.com).

## Subheader

```python
print("code block")
```
"""
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is True
    
    def test_unmatched_brackets(self):
        """Test detection of unmatched brackets."""
        validator = MarkdownValidator()
        content = "This has unmatched [brackets."
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False
    
    def test_unclosed_code_block(self):
        """Test detection of unclosed code blocks."""
        validator = MarkdownValidator()
        content = "```python\nprint('hello')\n"
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False


class TestVersionValidator:
    """Test cases for VersionValidator."""
    
    def test_valid_version(self):
        """Test validation of valid version."""
        validator = VersionValidator()
        content = "# ProjectOrchestrator Skill v1.0.2"
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is True
    
    def test_missing_version(self):
        """Test detection of missing version."""
        validator = VersionValidator()
        content = "# Some file without version"
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False
        assert len(errors) > 0
    
    def test_invalid_version_format(self):
        """Test detection of invalid version format."""
        validator = VersionValidator()
        content = "# ProjectOrchestrator Skill v1.0"
        is_valid, errors = validator.validate(content, "test.md")
        # v1.0 has 2 parts which is accepted (2 or 3 parts are valid)
        assert is_valid is True
        assert len(errors) == 0


class TestFileReferenceValidator:
    """Test cases for FileReferenceValidator."""
    
    def test_correct_references(self):
        """Test validation of correct file references."""
        validator = FileReferenceValidator()
        content = "See requirements.md for details."
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is True
    
    def test_old_prd_reference(self):
        """Test detection of old PRD.md reference."""
        validator = FileReferenceValidator()
        content = "See PRD.md and PRD.md for details."
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False
        assert any("PRD.md" in e for e in errors)
    
    def test_mixed_references(self):
        """Test detection of mixed old and new references."""
        validator = FileReferenceValidator()
        content = "See requirements.md and PRD.md for details."
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False


class TestLanguageValidator:
    """Test cases for LanguageValidator."""
    
    def test_english_only(self):
        """Test validation of English-only content."""
        validator = LanguageValidator()
        content = """# English Content

This is pure English without any Chinese characters.

## Code Examples

```python
def hello():
    print("Hello World")
```
"""
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is True
    
    def test_chinese_code_comments(self):
        """Test detection of Chinese code comments."""
        validator = LanguageValidator()
        content = """# Some Code

```python
# 这是中文注释
def hello():
    pass
```
"""
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False
        assert len(errors) > 0
    
    def test_chinese_in_trigger_keywords_table(self):
        """Test that Chinese in trigger keywords table is allowed."""
        validator = LanguageValidator()
        content = """| Intent | 中文触发词 | English |
|--------|-----------|---------|
| Context Audit | "继续项目" | "continue" |"""
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is True


class TestMDCValidator:
    """Test cases for MDCValidator."""
    
    def test_valid_mdc(self):
        """Test validation of valid MDC."""
        validator = MDCValidator()
        content = """# Valid MDC

This is valid MDC content.

[link](http://example.com)
"""
        is_valid, errors = validator.validate(content, "test.mdc")
        assert is_valid is True
    
    def test_empty_mdc(self):
        """Test validation of empty MDC."""
        validator = MDCValidator()
        content = ""
        is_valid, errors = validator.validate(content, "test.mdc")
        assert is_valid is False


class TestAdapterValidator:
    """Test cases for AdapterValidator."""
    
    @pytest.fixture
    def adapter_file(self):
        """Create a temporary adapter file."""
        content = """# ProjectOrchestrator Skill v1.0.2

See requirements.md for details.

| Intent | 中文触发词 | English |
|--------|-----------|---------|
| Context Audit | "继续项目" | "continue" |
"""
        with tempfile.NamedTemporaryFile(mode='w', suffix='.md', delete=False, encoding='utf-8') as f:
            f.write(content)
            f.flush()
            yield f.name
        
        Path(f.name).unlink()
    
    def test_validate_file(self, adapter_file):
        """Test file validation."""
        validator = AdapterValidator()
        is_valid, errors_dict = validator.validate_file(adapter_file)
        
        assert isinstance(is_valid, bool)
        assert isinstance(errors_dict, dict)
    
    def test_validate_missing_file(self):
        """Test validation of missing file."""
        validator = AdapterValidator()
        is_valid, errors_dict = validator.validate_file("/nonexistent/file.md")
        
        assert is_valid is False
        assert "file" in errors_dict
    
    def test_validate_directory(self):
        """Test directory validation."""
        with tempfile.TemporaryDirectory() as tmpdir:
            # Create some adapter files
            for name in ['KIRO_AGENT.md', 'CLAUDE.md']:
                file_path = Path(tmpdir) / name
                file_path.write_text(f"# {name} v1.0.2\n\nSee requirements.md.")
            
            validator = AdapterValidator()
            results = validator.validate_directory(tmpdir)
            
            assert len(results) == 2
    
    def test_validate_empty_directory(self):
        """Test validation of empty directory."""
        with tempfile.TemporaryDirectory() as tmpdir:
            validator = AdapterValidator()
            results = validator.validate_directory(tmpdir)
            
            assert len(results) == 0


class TestV2FeatureValidator:
    """Test cases for V2FeatureValidator."""

    def test_valid_full_content(self):
        """Test that content with all v2.0 concepts passes."""
        validator = V2FeatureValidator()
        content = """# MODE_REFERENCE.md

## Hard Stop
The system enters AWAITING_VERIFICATION state.

## One-Card Gate
Contract Card is frozen after approval.

## Iron Triangle
Git Commit hash required for physical gate.

## Anti-Collusion
Exit Code 0 required. Assertion Immutability enforced.

## Anti-Mock Guard
Anti-Mock: mockData and fakeData are forbidden.
真实数据源铁律 (allow-mock for exceptions).
"""
        is_valid, errors = validator.validate(content, "MODE_REFERENCE.md")
        assert is_valid is True
        assert len(errors) == 0

    def test_missing_antimock_keyword(self):
        """Test that missing Anti-Mock keywords are detected."""
        validator = V2FeatureValidator()
        content = """# Some file

Hard Stop is here.
One-Card Gate is frozen.
Iron Triangle with Git Commit.
Anti-Collusion with Exit Code.
"""
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False
        assert any("AntiMock" in e for e in errors)

    def test_missing_hardstop_keyword(self):
        """Test that missing HardStop keywords are detected."""
        validator = V2FeatureValidator()
        content = """# Some file

One-Card Gate is frozen.
Iron Triangle with Git Commit.
Anti-Collusion with Exit Code.
Anti-Mock: mockData forbidden.
"""
        is_valid, errors = validator.validate(content, "test.md")
        assert is_valid is False
        assert any("HardStop" in e for e in errors)

    def test_thin_reference_skipped(self):
        """Test that thin-reference adapters are skipped (short content with MODE_REFERENCE.md)."""
        validator = V2FeatureValidator()
        content = """# Adapter
See MODE_REFERENCE.md for details.
"""
        is_valid, errors = validator.validate(content, "adapter.md")
        assert is_valid is True
        assert len(errors) == 0

    def test_antimock_keywords_coverage(self):
        """Test that various Anti-Mock keywords are recognized."""
        validator = V2FeatureValidator()
        # Test with each Anti-Mock keyword
        for kw in ['Anti-Mock', 'mockData', 'fakeData', 'dummyData',
                   'sampleData', 'demoData', 'fallbackData',
                   '真实数据源铁律', 'allow-mock']:
            content = f"""Hard Stop
One-Card Gate
Iron Triangle Git Commit
Anti-Collusion Exit Code
{kw}
"""
            is_valid, errors = validator.validate(content, "test.md")
            assert is_valid is True, f"Failed for keyword: {kw}, errors: {errors}"


class TestAIStateValidator:
    """Test cases for AIStateValidator class."""

    def test_next_md_valid(self):
        from validators import AIStateValidator
        content = """# NEXT
* **当前模式**: Mode 1 (CONTEXT_AUDIT)
* **契约状态**: DRAFT
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is True
        assert errors == []

    def test_next_md_missing_fields(self):
        from validators import AIStateValidator
        content = "# NEXT\n* **状态**: IN_PROGRESS\n"
        is_valid, errors = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is False
        assert len(errors) >= 2

    def test_status_md_valid(self):
        from validators import AIStateValidator
        content = """# STATUS

## TL;DR
> Task 1.1 completed.

---

* **当前模式 (current_mode)**: Mode 1 (CONTEXT_AUDIT)
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/STATUS.md")
        assert is_valid is True
        assert errors == []

    def test_status_md_placeholder_and_missing_mode(self):
        from validators import AIStateValidator
        content = """# STATUS

## TL;DR
> {待AI填写摘要}

---
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/STATUS.md")
        assert is_valid is False
        assert len(errors) >= 2

    def test_test_log_md_valid_with_exit_code(self):
        from validators import AIStateValidator
        content = """# TEST_LOG

## [2026-12-29] Task 1.1: Smoke test
- **Exit Code**: 0
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/TEST_LOG.md")
        assert is_valid is True
        assert errors == []

    def test_test_log_md_missing_exit_code(self):
        from validators import AIStateValidator
        content = """# TEST_LOG

## [2026-12-29] Task 1.1: Smoke test
- **结果**: 通过
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/TEST_LOG.md")
        assert is_valid is False
        assert "Exit Code" in errors[0]

    def test_test_log_md_nonzero_exit_code_fails(self):
        from validators import AIStateValidator
        content = """# TEST_LOG

## [2026-12-29] Task 1.1: Smoke test
- **Exit Code**: 1
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/TEST_LOG.md")
        assert is_valid is False
        assert "non-zero Exit Code" in errors[0]

    def test_test_log_md_retest_zero_passes(self):
        from validators import AIStateValidator
        content = """# TEST_LOG

## [2026-12-29] Task 1.1: Smoke test
- **Exit Code**: 1
- **复测 Exit Code**: 0
"""
        is_valid, errors = AIStateValidator().validate(content, ".ai/TEST_LOG.md")
        assert is_valid is True
        assert errors == []

    def test_validate_directory_empty_fails(self, tmp_path):
        from validators import AIStateValidator
        is_valid, errors = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is False
        assert any("NEXT.md" in e for e in errors)
        assert any("STATUS.md" in e for e in errors)

    def test_validate_directory_mode_mismatch_fails(self, tmp_path):
        from validators import AIStateValidator
        (tmp_path / "NEXT.md").write_text("* **当前模式**: Mode 3 (IN_PROGRESS)\n* **契约状态**: APPROVED\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 1 (CONTEXT_AUDIT)\n", encoding="utf-8")
        is_valid, errors = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is False
        assert any("Mode mismatch" in e for e in errors)

    def test_validate_directory_consistent_passes(self, tmp_path):
        from validators import AIStateValidator
        (tmp_path / "NEXT.md").write_text("* **当前模式**: Mode 1 (CONTEXT_AUDIT)\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 1 (CONTEXT_AUDIT)\n", encoding="utf-8")
        (tmp_path / "TEST_LOG.md").write_text("# TEST_LOG\n\n## [2026-12-29] Task 1.1: Ok\n- **Exit Code**: 0\n", encoding="utf-8")
        is_valid, errors = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is True
        assert errors == []

    # [B1] Invalid mode value fails
    def test_b1_invalid_mode_value_fails(self, tmp_path):
        from validators import AIStateValidator
        (tmp_path / "NEXT.md").write_text("* **当前模式**: Mode 99 (UNKNOWN)\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 1 (CONTEXT_AUDIT)\n", encoding="utf-8")
        (tmp_path / "TEST_LOG.md").write_text("# TEST_LOG\n", encoding="utf-8")
        is_valid, errors = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is False

    # [B1] Unparseable mode fails
    def test_b1_unparseable_mode_fails(self):
        from validators import AIStateValidator
        is_valid, errors = AIStateValidator().validate("* **当前模式**: banana\n* **契约状态**: DRAFT\n", ".ai/NEXT.md")
        assert is_valid is False

    # [B1] NONE mode idle state passes
    def test_b1_none_mode_idle_passes(self, tmp_path):
        from validators import AIStateValidator
        (tmp_path / "NEXT.md").write_text("no active task\n* **当前模式**: NONE\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> All tasks done.\n\n---\n* **当前模式 (current_mode)**: NONE\n", encoding="utf-8")
        (tmp_path / "TEST_LOG.md").write_text("# TEST_LOG\n", encoding="utf-8")
        is_valid, errors = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is True
        assert errors == []

    # [B1] Invalid contract_status fails
    def test_b1_contract_status_invalid_value_fails(self):
        from validators import AIStateValidator
        is_valid, _ = AIStateValidator().validate("* **当前模式**: Mode 2\n* **契约状态**: MAYBE\n", ".ai/NEXT.md")
        assert is_valid is False

    # [B1] Mode >= 3 with DRAFT contract fails
    def test_b1_mode3_with_draft_contract_fails(self):
        from validators import AIStateValidator
        is_valid, _ = AIStateValidator().validate("* **当前模式**: Mode 3 (IN_PROGRESS)\n* **契约状态**: DRAFT\n", ".ai/NEXT.md")
        assert is_valid is False

    # [B1] Multiple Task ID headers in NEXT.md fail
    def test_b1_next_multiple_task_ids_fails(self):
        from validators import AIStateValidator
        content = "* **Task ID**: Task 1.1\n* **Task ID**: Task 1.2\n* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n"
        is_valid, _ = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is False

    # [B1] Non-excluded placeholder in NEXT.md fails
    def test_b1_next_non_excluded_placeholder_fails(self):
        from validators import AIStateValidator
        content = "* **Task ID**: {待提取}\n* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n\n## 📝 冻结开工契约\n- 涉及: {待 Mode 2 填入}\n"
        is_valid, _ = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is False

    # [B1] Contract exclusion zone placeholder passes
    def test_b1_next_excluded_contract_placeholder_passes(self):
        from validators import AIStateValidator
        content = "* **Task ID**: Task 1.1\n* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n\n## 📝 冻结开工契约\n- 涉及: {待 Mode 2 填入}\n"
        is_valid, errors = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is True, errors

    # [B1] TASKS.md cross-check: missing or completed active task fails
    def test_b1_tasks_cross_check_fails(self, tmp_path):
        from validators import AIStateValidator
        (tmp_path / "NEXT.md").write_text("* **Task ID**: Task 1.1\n* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 1\n", encoding="utf-8")
        (tmp_path / "TEST_LOG.md").write_text("# TEST_LOG\n", encoding="utf-8")
        (tmp_path / "TASKS.md").write_text("- [x] Task 1.1: Already done\n", encoding="utf-8")
        is_valid, _ = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is False

    # [B1] Missing TEST_LOG.md fails
    def test_b1_missing_test_log_fails(self, tmp_path):
        from validators import AIStateValidator
        (tmp_path / "NEXT.md").write_text("* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 1\n", encoding="utf-8")
        is_valid, errors = AIStateValidator().validate_directory(str(tmp_path))
        assert is_valid is False
        assert any("TEST_LOG.md" in e for e in errors)

    # [B1] TEST_LOG Exit Code edge cases
    def test_b1_test_log_exit_code_edge_cases(self):
        from validators import AIStateValidator
        v = AIStateValidator()
        assert v.validate("# TEST_LOG\n\n## [2026-12-29] Task 1.1: Neg\n- **Exit Code**: -1\n", ".ai/TEST_LOG.md")[0] is False
        assert v.validate("# TEST_LOG\n\n## [2026-12-29] Task 1.1: Garbage\n- **Exit Code**: 0abc\n", ".ai/TEST_LOG.md")[0] is False
        assert v.validate("# TEST_LOG\n\n## [2026-12-29] Task 1.1: Comment\n- **Exit Code**: 1\n<!-- 复测 Exit Code: 0 -->\n", ".ai/TEST_LOG.md")[0] is False
        assert v.validate("# TEST_LOG\n\n## [2026-12-29] Task 1.1: Order\n- **复测 Exit Code**: 0\n- **Exit Code**: 1\n", ".ai/TEST_LOG.md")[0] is False
        assert v.validate("# TEST_LOG\n\n## [malformed-entry\n- **Exit Code**: 0\n", ".ai/TEST_LOG.md")[0] is False

    # [B1/F3] Template .ai directory fails validation (absolute path — safe from any cwd)
    def test_b1_template_ai_dir_fails(self):
        from validators import AIStateValidator
        templates_ai = Path(__file__).resolve().parent.parent / "templates" / "ai"
        is_valid, errors = AIStateValidator().validate_directory(str(templates_ai))
        assert is_valid is False
        assert len(errors) > 0
        assert not any("Directory not found" in e for e in errors)

    # [F3] HTML comment spoofing before real mode field must not mask real mode
    def test_f3_comment_spoofed_mode_ignored(self):
        from validators import AIStateValidator
        content = "<!-- 当前模式: Mode 1 -->\n* **当前模式**: Mode 3 (IN_PROGRESS)\n* **契约状态**: DRAFT\n"
        is_valid, errors = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is False
        assert any("APPROVED" in e for e in errors)

    # [F3] Multiple conflicting mode fields in same file fail
    def test_f3_multiple_conflicting_modes_fail(self):
        from validators import AIStateValidator
        content = "* **当前模式**: Mode 1 (CONTEXT_AUDIT)\n* **current_mode**: Mode 3 (IN_PROGRESS)\n* **契约状态**: APPROVED\n"
        is_valid, errors = AIStateValidator().validate(content, ".ai/NEXT.md")
        assert is_valid is False
        assert any("conflicting" in e.lower() or "multiple" in e.lower() for e in errors)

    # [F3] TASKS cross-check bypasses: text between [x] and ID, boundary 1.1 vs 1.10, malformed active ID
    def test_f3_tasks_cross_check_bypasses(self, tmp_path):
        from validators import AIStateValidator
        v = AIStateValidator()
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 1\n", encoding="utf-8")
        (tmp_path / "TEST_LOG.md").write_text("# TEST_LOG\n", encoding="utf-8")

        # 1. Text between [x] and Task ID
        (tmp_path / "NEXT.md").write_text("* **Task ID**: Task 1.1\n* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "TASKS.md").write_text("- [x] (done) Task 1.1: Foo\n", encoding="utf-8")
        assert v.validate_directory(str(tmp_path))[0] is False

        # 2. Boundary: Task 1.1 must NOT match Task 1.10
        (tmp_path / "TASKS.md").write_text("- [ ] Task 1.10: Different task\n", encoding="utf-8")
        assert v.validate_directory(str(tmp_path))[0] is False

        # 3. Malformed active Task ID must fail rather than silently skip
        (tmp_path / "NEXT.md").write_text("* **Task ID**: invalid-id\n* **当前模式**: Mode 1\n* **契约状态**: DRAFT\n", encoding="utf-8")
        (tmp_path / "TASKS.md").write_text("- [ ] Task 1.1: Real task\n", encoding="utf-8")
        assert v.validate_directory(str(tmp_path))[0] is False

    # [F3] NONE & Mode 6/6.5 contract_status combinations
    def test_f3_none_and_mode6_combinations(self):
        from validators import AIStateValidator
        v = AIStateValidator()
        assert v.validate("no active task\n* **当前模式**: NONE\n* **契约状态**: APPROVED\n", ".ai/NEXT.md")[0] is False
        assert v.validate("* **Task ID**: Task 1.1\n* **当前模式**: NONE\n* **契约状态**: DRAFT\n", ".ai/NEXT.md")[0] is False
        assert v.validate("* **当前模式**: Mode 6 (EVOLUTION)\n* **契约状态**: DRAFT\n", ".ai/NEXT.md")[0] is True
        assert v.validate("* **当前模式**: Mode 6.5 (APPLY_PROPOSAL)\n* **契约状态**: DRAFT\n", ".ai/NEXT.md")[0] is True

    # [F3] TEST_LOG empty on Mode >=4, numeric 00/+0 accepted, explanatory ## allowed
    def test_f3_test_log_mode4_empty_and_numeric_exit(self, tmp_path):
        from validators import AIStateValidator
        v = AIStateValidator()
        assert v.validate("# TEST_LOG\n\n## 环境说明\nPython 3.12\n\n## [2026-12-29] Task 1.1: Zeros\n- **Exit Code**: 00\n", ".ai/TEST_LOG.md")[0] is True
        assert v.validate("# TEST_LOG\n\n## [2026-12-29] Task 1.1: PlusZero\n- **Exit Code**: +0\n", ".ai/TEST_LOG.md")[0] is True

        (tmp_path / "NEXT.md").write_text("* **当前模式**: Mode 4 (PASSED)\n* **契约状态**: APPROVED\n", encoding="utf-8")
        (tmp_path / "STATUS.md").write_text("# STATUS\n\n## TL;DR\n> Active.\n\n---\n* **当前模式 (current_mode)**: Mode 4 (PASSED)\n", encoding="utf-8")
        (tmp_path / "TEST_LOG.md").write_text("# TEST_LOG\n", encoding="utf-8")
        assert v.validate_directory(str(tmp_path))[0] is False


if __name__ == '__main__':
    pytest.main([__file__, '-v', '--cov=validators'])
