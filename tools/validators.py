import re
from pathlib import Path
from typing import List, Tuple, Dict, Optional
from abc import ABC, abstractmethod



class BaseValidator(ABC):
    """Base class for validators."""
    
    @abstractmethod
    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate content.
        
        Args:
            content (str): Content to validate.
            file_path (str): Path to the file being validated.
            
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        pass


class MarkdownValidator(BaseValidator):
    """Validates Markdown syntax."""
    
    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate Markdown syntax.
        
        Args:
            content (str): Markdown content to validate.
            file_path (str): Path to the file.
            
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        errors = []
        
        # Check for unclosed headers
        header_lines = [line for line in content.split('\n') if line.startswith('#')]
        if not header_lines:
            errors.append("No headers found in markdown file")
        
        # Check for matching brackets outside code blocks only
        in_code_block = False
        bracket_depth = 0
        for line in content.split('\n'):
            if line.strip().startswith('```'):
                in_code_block = not in_code_block
                continue
            if not in_code_block:
                bracket_depth += line.count('[') - line.count(']')
        if bracket_depth != 0:
            errors.append("Unmatched square brackets in markdown (outside code blocks)")
        
        # Check for matching braces in code blocks
        code_block_count = content.count('```')
        if code_block_count % 2 != 0:
            errors.append("Unclosed code blocks")
        
        # Check for proper link format
        invalid_links = re.findall(r'\[([^\]]+)\]\s*\((?!https?://|/|\w+\.|\.)', content)
        if invalid_links:
            errors.append(f"Invalid link format found: {invalid_links[:3]}")
        
        return len(errors) == 0, errors


class MDCValidator(BaseValidator):
    """Validates MDC (Markdown Cursor) format."""
    
    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate MDC format.
        
        Args:
            content (str): MDC content to validate.
            file_path (str): Path to the file.
            
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        errors = []
        
        # First check basic markdown syntax
        md_validator = MarkdownValidator()
        is_valid, md_errors = md_validator.validate(content, file_path)
        if not is_valid:
            errors.extend(md_errors)
        
        # MDC specific checks - validate against cursor-specific patterns
        # Check for proper frontmatter or comments if needed
        if not content.strip():
            errors.append("MDC file is empty")
        
        return len(errors) == 0, errors


class VersionValidator(BaseValidator):
    """Validates version format."""
    
    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate version format.
        
        Args:
            content (str): Content to validate for version.
            file_path (str): Path to the file.
            
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        errors = []
        
        # Look for version pattern (v1.0.2 or similar)
        version_match = re.search(r'v(\d+\.\d+(?:\.\d+)?)', content)
        if not version_match:
            errors.append("No version found in format v{major}.{minor} or v{major}.{minor}.{patch}")
        else:
            version = version_match.group(1)
            # Validate semantic versioning (2 or 3 parts)
            parts = version.split('.')
            if len(parts) not in (2, 3):
                errors.append(f"Invalid version format: {version}")
        
        return len(errors) == 0, errors


class FileReferenceValidator(BaseValidator):
    """Validates file references (e.g., no PRD.md, correct requirements.md)."""
    
    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate file references.
        
        Args:
            content (str): Content to validate.
            file_path (str): Path to the file.
            
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        errors = []
        
        # Check for old PRD.md reference
        if 'PRD.md' in content:
            # Count occurrences
            count = content.count('PRD.md')
            errors.append(f"Found {count} reference(s) to 'PRD.md' (should be 'requirements.md')")
        
        return len(errors) == 0, errors


class LanguageValidator(BaseValidator):
    """Validates language usage (no Chinese code comments)."""
    
    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate that code comments are not in Chinese.
        
        Args:
            content (str): Content to validate.
            file_path (str): Path to the file.
            
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        errors = []
        
        # Pattern to detect Chinese characters
        chinese_pattern = re.compile(r'[\u4e00-\u9fff]+')
        
        lines = content.split('\n')
        in_table = False
        in_code_block = False
        check_comments = False
        
        # Programming languages where we restrict Chinese code comments
        PROGRAMMING_LANGS = {
            'python', 'py', 'javascript', 'js', 'typescript', 'ts', 
            'bash', 'sh', 'powershell', 'ps1', 'go', 'golang',
            'rust', 'rs', 'cpp', 'c', 'java'
        }
        
        chinese_lines = []
        
        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            
            # Toggle code block status on ```
            if stripped.startswith('```'):
                if in_code_block:
                    in_code_block = False
                    check_comments = False
                else:
                    in_code_block = True
                    lang = stripped[3:].strip().lower()
                    if lang in PROGRAMMING_LANGS:
                        check_comments = True
                    else:
                        check_comments = False
                continue
            
            # Skip markdown tables (only outside code blocks)
            if not in_code_block:
                if stripped.startswith('|'):
                    in_table = True
                elif in_table and not stripped:
                    in_table = False
                
                if in_table:
                    continue
            else:
                in_table = False
            
            # Skip markdown headers outside code blocks
            if not in_code_block and stripped.startswith('#'):
                continue
            
            # Detect Chinese code comments inside programming code blocks
            if in_code_block and check_comments:
                if stripped.startswith('#') or stripped.startswith('//') or stripped.startswith('/*'):
                    if chinese_pattern.search(line):
                        chinese_lines.append((i, stripped))
        
        if chinese_lines:
            errors.append(f"Found Chinese code comments at lines: {[cl[0] for cl in chinese_lines[:5]]}")
        
        return len(errors) == 0, errors


class V2FeatureValidator(BaseValidator):
    """Validates that v2.0 core concepts are present in adapter/skill files."""

    # v2.0 core concept groups — each group must have at least one keyword match
    V2_KEYWORD_GROUPS = {
        'HardStop': ['Hard Stop', 'AWAITING_VERIFICATION', '物理停机', '物理硬停机'],
        'OneCardGate': ['One-Card', 'Contract Card', 'frozen', '单卡', '开工契约', 'Contract Freezing'],
        'IronTriangle': ['Iron Triangle', '铁三角', 'Git Commit', 'commit hash', '物理门禁'],
        'AntiCollusion': ['Anti-Collusion', '防自验作弊', '防同谋', 'Exit Code', 'Assertion Immutability'],
        'AntiMock': ['Anti-Mock', 'mockData', 'fakeData', 'dummyData', 'sampleData', 'demoData', 'fallbackData', '真实数据源铁律', 'allow-mock'],
    }

    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate that v2.0 core concept keywords are present.

        Checks for five v2.0 concept groups:
        - HardStop: Hard Stop / AWAITING_VERIFICATION
        - OneCardGate: One-Card / Contract / frozen
        - IronTriangle: Iron Triangle / Git Commit
        - AntiCollusion: Anti-Collusion / Exit Code
        - AntiMock: Anti-Mock / mockData / 真实数据源铁律

        Note: Thin-reference adapters (SSOT architecture) intentionally do NOT
        contain these keywords — they are in MODE_REFERENCE.md instead.
        Skip validation for thin-reference files.

        Args:
            content (str): Content to validate.
            file_path (str): Path to the file.

        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        # Skip thin-reference adapters (SSOT architecture — keywords are in MODE_REFERENCE.md)
        if 'MODE_REFERENCE.md' in content and content.count('\n') < 50:
            return True, []

        errors = []
        content_lower = content.lower()

        for group_name, keywords in self.V2_KEYWORD_GROUPS.items():
            found = False
            for kw in keywords:
                # Case-insensitive search for English keywords,
                # case-sensitive for Chinese (lowercase has no effect on CJK)
                if kw.lower() in content_lower:
                    found = True
                    break
            if not found:
                errors.append(
                    f"Missing v2.0 concept '{group_name}': "
                    f"none of {keywords} found in file"
                )

        return len(errors) == 0, errors


class AdapterValidator:
    """Main validator for adapter files."""

    def __init__(self):
        """Initialize validator with all sub-validators."""
        self.validators = [
            MarkdownValidator(),
            VersionValidator(),
            FileReferenceValidator(),
            LanguageValidator(),
            V2FeatureValidator(),
        ]
        self.mdc_validator = MDCValidator()
    
    def validate_file(self, file_path: str) -> Tuple[bool, Dict[str, List[str]]]:
        """
        Validate an adapter file.
        
        Args:
            file_path (str): Path to the adapter file.
            
        Returns:
            Tuple[bool, Dict]: (is_valid, errors_by_validator)
        """
        if not Path(file_path).exists():
            return False, {"file": [f"File not found: {file_path}"]}
        
        try:
            with open(file_path, 'r', encoding='utf-8') as f:
                content = f.read()
        except Exception as e:
            return False, {"file": [f"Failed to read file: {str(e)}"]}
        
        all_errors = {}
        all_valid = True
        
        for validator in self.validators:
            validator_name = validator.__class__.__name__
            is_valid, errors = validator.validate(content, file_path)
            
            if not is_valid:
                all_valid = False
                all_errors[validator_name] = errors
        
        # Run MDC validator for .mdc files
        if file_path.endswith('.mdc'):
            is_valid, errors = self.mdc_validator.validate(content, file_path)
            if not is_valid:
                all_valid = False
                all_errors['MDCValidator'] = errors
        
        return all_valid, all_errors
    
    def validate_directory(self, dir_path: str) -> Dict[str, Tuple[bool, Dict]]:
        """
        Validate all adapter files in a directory.
        
        Args:
            dir_path (str): Path to the directory containing adapters.
            
        Returns:
            Dict: Results for each file.
        """
        results = {}
        dir_obj = Path(dir_path)
        
        # Validate all .md and .mdc files
        for file_path in dir_obj.glob('*.md'):
            results[file_path.name] = self.validate_file(str(file_path))
        
        for file_path in dir_obj.glob('*.mdc'):
            results[file_path.name] = self.validate_file(str(file_path))
        
        return results


class AIStateValidator(BaseValidator):
    """Validates .ai/ state file consistency (P0-15)."""

    @staticmethod
    def _extract_mode_number(content: str) -> Optional[str]:
        match = re.search(r'(?:当前模式|current_mode)[^\n]*?(Mode\s+\d+(?:\.\d+)?)', content, re.IGNORECASE)
        return match.group(1) if match else None

    def validate(self, content: str, file_path: str) -> Tuple[bool, List[str]]:
        """
        Validate .ai/ state files for consistency.

        Checks:
        - NEXT.md: has current_mode field, has contract_status/契约批准 field
        - STATUS.md: has current_mode field, TL;DR is not template placeholder
        - TEST_LOG.md: entries have Exit Code field and latest entry did not fail unrecovered
        """
        errors = []
        fname = Path(file_path).name

        if fname == 'NEXT.md':
            if '当前模式' not in content and 'current_mode' not in content.lower():
                errors.append("NEXT.md missing '当前模式' (current_mode) field — required for state persistence")
            if ('契约状态' not in content and 'contract_status' not in content.lower()
                    and '契约批准' not in content and 'contract_approved' not in content.lower()):
                errors.append("NEXT.md missing '契约状态' (contract_status) field — required for Mode 2 gate")

        elif fname == 'STATUS.md':
            if '当前模式' not in content and 'current_mode' not in content.lower():
                errors.append("STATUS.md missing '当前模式' (current_mode) field — required for state persistence")
            tldr_match = re.search(r'## TL;DR\s*\n>?\s*(.+?)(?:\n\n|\n---)', content, re.DOTALL)
            if tldr_match:
                tldr_text = tldr_match.group(1).strip()
                if tldr_text.startswith('{') and '待' in tldr_text:
                    errors.append("STATUS.md TL;DR is still a template placeholder — Mode 0 should fill it")

        elif fname == 'TEST_LOG.md':
            entries = list(re.finditer(r'## \[.+?\] Task .+?: .+?', content))
            if entries:
                for idx_e, match in enumerate(entries):
                    start = match.start()
                    end = entries[idx_e + 1].start() if idx_e + 1 < len(entries) else len(content)
                    block = content[start:end]
                    if 'Exit Code' not in block:
                        errors.append(f"TEST_LOG.md entry '{match.group(0)[:50]}...' missing 'Exit Code' field")
                        break
                    if idx_e == 0:
                        # Latest entry (newest-first): reject non-zero Exit Code unless retest passed with 0
                        ec_match = re.search(r'Exit Code\**:\s*([0-9]+)', block)
                        retest_match = re.search(r'复测 Exit Code\**:\s*([0-9]+)', block)
                        if ec_match and ec_match.group(1) != '0':
                            if not (retest_match and retest_match.group(1) == '0'):
                                errors.append(f"TEST_LOG.md latest entry has non-zero Exit Code: {ec_match.group(1)}")

        return len(errors) == 0, errors

    def validate_directory(self, ai_dir: str) -> Tuple[bool, List[str]]:
        """Validate all required .ai/ state files and cross-file consistency."""
        target_dir = Path(ai_dir)
        errors: List[str] = []

        if not target_dir.exists() or not target_dir.is_dir():
            return False, [f"Directory not found: {ai_dir}"]

        # Require core state files (reject empty directories)
        for required in ('NEXT.md', 'STATUS.md'):
            if not (target_dir / required).exists():
                errors.append(f"Missing required state file: {required}")

        contents = {}
        for fname in ('NEXT.md', 'STATUS.md', 'TEST_LOG.md'):
            fpath = target_dir / fname
            if fpath.exists():
                content = fpath.read_text(encoding='utf-8')
                contents[fname] = content
                is_valid, file_errors = self.validate(content, str(fpath))
                if not is_valid:
                    errors.extend(file_errors)

        # Cross-file check: NEXT.md and STATUS.md mode must agree
        if 'NEXT.md' in contents and 'STATUS.md' in contents:
            next_mode = self._extract_mode_number(contents['NEXT.md'])
            status_mode = self._extract_mode_number(contents['STATUS.md'])
            if next_mode and status_mode and next_mode.lower() != status_mode.lower():
                errors.append(
                    f"Mode mismatch between NEXT.md ({next_mode}) and STATUS.md ({status_mode})"
                )

        return len(errors) == 0, errors


# CLI Interface
import click


@click.group()
def cli():
    """Adapter validation tools."""
    pass


@cli.command()
@click.argument('file_path', type=click.Path(exists=True))
def validate_file(file_path):
    """Validate a single adapter file."""
    validator = AdapterValidator()
    is_valid, errors = validator.validate_file(file_path)
    
    if is_valid:
        click.echo(f"✓ {file_path} is valid")
    else:
        click.echo(f"✗ {file_path} has validation errors:")
        for validator_name, error_list in errors.items():
            click.echo(f"  {validator_name}:")
            for error in error_list:
                click.echo(f"    - {error}")
    
    exit(0 if is_valid else 1)


@cli.command()
@click.argument('dir_path', type=click.Path(exists=True))
def validate_dir(dir_path):
    """Validate all adapters in a directory."""
    validator = AdapterValidator()
    results = validator.validate_directory(dir_path)
    
    if not results:
        click.echo(f"No adapter files found in {dir_path}")
        return
    
    all_valid = True
    for file_name, (is_valid, errors) in results.items():
        status = "✓" if is_valid else "✗"
        click.echo(f"{status} {file_name}")
        
        if not is_valid:
            all_valid = False
            for validator_name, error_list in errors.items():
                for error in error_list:
                    click.echo(f"    {validator_name}: {error}")
    
    exit(0 if all_valid else 1)


@cli.command(name='validate-ai-dir')
@click.argument('ai_dir', type=click.Path(exists=True, file_okay=False))
def validate_ai_dir(ai_dir):
    """Validate .ai/ state files (NEXT.md, STATUS.md, TEST_LOG.md) and cross-file consistency."""
    validator = AIStateValidator()
    is_valid, errors = validator.validate_directory(ai_dir)
    if is_valid:
        click.echo(f"✓ {ai_dir} state validation passed")
    else:
        click.echo(f"✗ {ai_dir} state validation failed:")
        for error in errors:
            click.echo(f"    - {error}")
    exit(0 if is_valid else 1)


if __name__ == '__main__':
    import sys
    import io
    # Force UTF-8 encoding for standard output on Windows to prevent UnicodeEncodeError
    if sys.platform.startswith('win'):
        sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')
        sys.stderr = io.TextIOWrapper(sys.stderr.buffer, encoding='utf-8', errors='replace')
    cli()
