"""
AdapterGenerator Module
Main orchestration tool for generating adapters from skill definitions.
"""
import json
import re
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional, Tuple
from dataclasses import dataclass, asdict
import yaml
import click

try:
    from .skill_parser import SkillParser
    from .template_engine import TemplateEngine
    from .validators import AdapterValidator, V2FeatureValidator
except ImportError:
    from skill_parser import SkillParser
    from template_engine import TemplateEngine
    from validators import AdapterValidator, V2FeatureValidator


@dataclass
class GenerationResult:
    """Result of adapter generation."""
    version: str
    generated_files: Dict[str, str]  # platform -> file path
    generation_timestamp: str
    duration_seconds: float
    success: bool
    errors: List[str]
    validation_warnings: List[str]  # post-generation adapter validation warnings
    validation_errors: List[str] = None  # post-generation validation errors (upgraded from warnings)

    def __post_init__(self):
        if self.validation_errors is None:
            self.validation_errors = []


class AdapterGenerator:
    """Main orchestration for adapter generation."""
    
    # Supported platforms
    PLATFORMS = [
        'kiro',
        'antigravity',
        'claude',
        'cursor',
        'clinerules',
        'windsurfer',
        'gemini',
        'agents',
    ]
    
    def __init__(
        self,
        skill_file: str,
        template_dir: str,
        output_dir: str,
        config_file: Optional[str] = None,
    ):
        """
        Initialize the AdapterGenerator.
        
        Args:
            skill_file (str): Path to the skill.md file.
            template_dir (str): Path to the templates directory.
            output_dir (str): Path to the output directory.
            config_file (str, optional): Path to a YAML configuration file.
            
        Raises:
            ValueError: If required files/directories don't exist.
        """
        self.skill_file = Path(skill_file)
        self.template_dir = Path(template_dir)
        self.output_dir = Path(output_dir)
        
        if not self.skill_file.exists():
            raise ValueError(f"Skill file not found: {skill_file}")
        if not self.template_dir.exists():
            raise ValueError(f"Template directory not found: {template_dir}")
        
        # Create output directory if needed
        self.output_dir.mkdir(parents=True, exist_ok=True)
        
        # Load configuration if provided
        self.config = self._load_config(config_file) if config_file else {}
        
        # Initialize parsers
        self.skill_parser = SkillParser(str(self.skill_file))
        self.template_engine = TemplateEngine(str(self.template_dir))
    
    def _load_config(self, config_file: str) -> Dict:
        """Load configuration from YAML file."""
        try:
            with open(config_file, 'r', encoding='utf-8') as f:
                return yaml.safe_load(f) or {}
        except Exception as e:
            raise ValueError(f"Failed to load config file {config_file}: {str(e)}")
    
    def generate(
        self,
        platforms: Optional[List[str]] = None,
        dry_run: bool = False,
        validate: bool = True,
        force_version: Optional[str] = None,
    ) -> GenerationResult:
        """
        Generate adapters for specified platforms.
        
        Args:
            platforms (List[str], optional): List of platforms to generate.
                If None, generates all platforms.
            dry_run (bool): If True, don't write files.
            validate (bool): If True, validate input before generation.
            force_version (str, optional): Override the version parsed from skill.md.
                
        Returns:
            GenerationResult: Result of generation.
        """
        start_time = time.time()
        errors = []
        generated_files = {}
        
        try:
            # Parse skill file
            try:
                skill_data = self.skill_parser.parse()
                version = force_version if force_version else skill_data['version']
            except Exception as e:
                return GenerationResult(
                    version="unknown",
                    generated_files={},
                    generation_timestamp="",
                    duration_seconds=time.time() - start_time,
                    success=False,
                    errors=[f"Failed to parse skill.md: {str(e)}"],
                    validation_warnings=[],
                    validation_errors=[],
                )
            
            # Validate if requested
            if validate:
                if not self.skill_parser.validate_syntax():
                    return GenerationResult(
                        version=version,
                        generated_files={},
                        generation_timestamp="",
                        duration_seconds=time.time() - start_time,
                        success=False,
                        errors=["Skill file failed syntax validation"],
                        validation_warnings=[],
                        validation_errors=[],
                    )
                mode_valid, mode_errors = self.skill_parser.validate_mode_count(skill_data['modes'])
                if not mode_valid:
                    return GenerationResult(
                        version=version,
                        generated_files={},
                        generation_timestamp="",
                        duration_seconds=time.time() - start_time,
                        success=False,
                        errors=mode_errors,
                        validation_warnings=[],
                        validation_errors=[],
                    )
            
            # Determine which platforms to generate
            target_platforms = platforms if platforms else self.PLATFORMS
            
            # Validate platform names
            invalid_platforms = [p for p in target_platforms if p not in self.PLATFORMS]
            if invalid_platforms:
                errors.append(f"Unknown platforms: {invalid_platforms}")
                return GenerationResult(
                    version=version,
                    generated_files={},
                    generation_timestamp="",
                    duration_seconds=time.time() - start_time,
                    success=False,
                    errors=errors,
                    validation_warnings=[],
                    validation_errors=[],
                )
            
            # Generate each adapter (stage into temp dir when not dry_run for atomic rollback — B3)
            context = {
                'version': version,
                'skill_data': skill_data,
                'config': self.config,
                'generation_timestamp': self._get_timestamp(),
            }

            import shutil
            import tempfile
            validation_warnings = []
            validation_errors = []  # P0-14: warnings upgraded to errors
            orig_output_dir = self.output_dir

            if dry_run:
                for platform in target_platforms:
                    try:
                        output_file = self._generate_adapter(platform, context, True)
                        generated_files[platform] = str(output_file)
                    except Exception as e:
                        errors.append(f"Failed to generate {platform}: {str(e)}")
                success = len(errors) == 0
            else:
                with tempfile.TemporaryDirectory() as staging_str:
                    staging_dir = Path(staging_str)
                    self.output_dir = staging_dir
                    staged_files = {}
                    try:
                        for platform in target_platforms:
                            try:
                                staged_file = self._generate_adapter(platform, context, False)
                                staged_files[platform] = staged_file
                                generated_files[platform] = str(orig_output_dir / staged_file.name)
                            except Exception as e:
                                errors.append(f"Failed to generate {platform}: {str(e)}")

                        success = len(errors) == 0

                        # Stage MODE_REFERENCE.md in temp dir
                        mode_ref_final = None
                        if success:
                            try:
                                mode_ref_content = self.template_engine.render("mode_reference.j2", context)
                                staged_mode_ref = staging_dir / "MODE_REFERENCE.md"
                                staged_mode_ref.write_text(mode_ref_content, encoding='utf-8')
                                staged_files['mode_reference'] = staged_mode_ref
                                templates_ai_dir = self.template_dir.parent / "ai"
                                if not templates_ai_dir.exists():
                                    templates_ai_dir = self.skill_file.parent / "templates" / "ai"
                                mode_ref_final = templates_ai_dir / "MODE_REFERENCE.md"
                                generated_files['mode_reference'] = str(mode_ref_final)
                            except Exception as e:
                                errors.append(f"Failed to generate MODE_REFERENCE.md: {str(e)}")
                                success = False

                        # Validate staged outputs BEFORE writing to final output dirs
                        if success:
                            adapter_validator = AdapterValidator()
                            v2_validator = V2FeatureValidator()
                            for platform, staged_path in staged_files.items():
                                if platform == 'mode_reference':
                                    try:
                                        content = staged_path.read_text(encoding='utf-8')
                                        is_valid, verrors = v2_validator.validate(content, str(staged_path))
                                        if not is_valid:
                                            for msg in verrors:
                                                validation_errors.append(f"{platform}/V2FeatureValidator: {msg}")
                                    except Exception as e:
                                        validation_warnings.append(f"{platform}/V2FeatureValidator: {str(e)}")
                                    continue
                                is_valid, validator_errors = adapter_validator.validate_file(str(staged_path))
                                if not is_valid:
                                    for vname, verrors in validator_errors.items():
                                        for msg in verrors:
                                            validation_errors.append(f"{platform}/{vname}: {msg}")

                        # Commit staged outputs ONLY if zero errors and zero validation_errors
                        if success and not validation_errors:
                            orig_output_dir.mkdir(parents=True, exist_ok=True)
                            for platform, staged_path in staged_files.items():
                                if platform == 'mode_reference' and mode_ref_final is not None:
                                    mode_ref_final.parent.mkdir(parents=True, exist_ok=True)
                                    shutil.copyfile(staged_path, mode_ref_final)
                                else:
                                    shutil.copyfile(staged_path, orig_output_dir / staged_path.name)
                            self._update_skill_version(version, generated_files)
                        else:
                            success = False
                    finally:
                        self.output_dir = orig_output_dir

        except Exception as e:
            errors.append(f"Generation failed: {str(e)}")
            success = False
            validation_warnings = []
            validation_errors = []
        
        duration = time.time() - start_time
        
        # P0-14: validation errors upgrade to failure
        if validation_errors:
            success = False
            errors.extend(validation_errors)
        
        return GenerationResult(
            version=version if 'version' in locals() else "unknown",
            generated_files=generated_files,
            generation_timestamp=self._get_timestamp(),
            duration_seconds=duration,
            success=success,
            errors=errors,
            validation_warnings=validation_warnings,
            validation_errors=validation_errors,
        )
    
    def _generate_adapter(
        self,
        platform: str,
        context: Dict,
        dry_run: bool,
    ) -> Path:
        """Generate a single adapter."""
        # Determine template name
        template_name = f"platforms/{platform}.j2"
        
        # Render template
        output_content = self.template_engine.render(template_name, context)
        
        # Determine output file
        file_extensions = {
            'cursor': '.mdc',
            'clinerules': '.md',
            'windsurfer': '.md',
        }
        ext = file_extensions.get(platform, '.md')
        
        platform_name_map = {
            'kiro': 'KIRO_AGENT.md',
            'antigravity': 'ANTIGRAVITY.md',
            'claude': 'CLAUDE.md',
            'cursor': 'cursor.mdc',
            'clinerules': 'clinerules.md',
            'windsurfer': 'windsurfrules.md',
            'gemini': 'gemini_styleguide.md',
            'agents': 'AGENTS.md',
        }
        
        output_file = self.output_dir / platform_name_map.get(platform, f"{platform}{ext}")
        
        # Write file if not dry run
        if not dry_run:
            with open(output_file, 'w', encoding='utf-8') as f:
                f.write(output_content)
        
        return output_file

    def _generate_mode_reference(self, context: Dict) -> Path:
        """Generate MODE_REFERENCE.md containing full mode output templates.

        Writes to the templates/ai/ directory so init scripts can install it
        into the user's .ai/ directory.
        """
        template_name = "mode_reference.j2"
        output_content = self.template_engine.render(template_name, context)

        # Output to templates/ai/ directory (sibling of template_dir's parent)
        # template_dir is tools/templates/adapter, so templates/ai is at ../../ai
        templates_ai_dir = self.template_dir.parent / "ai"
        # Fallback: project_root/templates/ai
        if not templates_ai_dir.exists():
            # Try relative to skill_file's parent (project root)
            project_root = self.skill_file.parent
            templates_ai_dir = project_root / "templates" / "ai"

        templates_ai_dir.mkdir(parents=True, exist_ok=True)
        output_file = templates_ai_dir / "MODE_REFERENCE.md"

        with open(output_file, 'w', encoding='utf-8') as f:
            f.write(output_content)

        return output_file

    def validate(self) -> Tuple[bool, List[str]]:
        """
        Validate the generation setup.
        
        Returns:
            Tuple[bool, List[str]]: (is_valid, error_messages)
        """
        errors = []
        
        # Check skill file
        if not self.skill_file.exists():
            errors.append(f"Skill file not found: {self.skill_file}")
        else:
            try:
                if not self.skill_parser.validate_syntax():
                    errors.append("Skill file failed syntax validation")
            except Exception as e:
                errors.append(f"Failed to validate skill file: {str(e)}")
        
        # Check templates
        for platform in self.PLATFORMS:
            template_name = f"platforms/{platform}.j2"
            try:
                self.template_engine.load(template_name)
            except Exception as e:
                errors.append(f"Template not found for {platform}: {str(e)}")
        
        return len(errors) == 0, errors
    
    def _update_skill_version(self, version: str, generated_files: Dict[str, str]) -> None:
        """
        Auto-update SKILL_VERSION.md with current version and timestamp.
        Looks for the file relative to skill.md's parent directory.
        Silently skips if the file does not exist.
        """
        skill_dir = self.skill_file.parent
        version_file = skill_dir / '.ai' / 'SKILL_VERSION.md'
        if not version_file.exists():
            return

        today = datetime.now(timezone.utc).strftime('%Y-%m-%d')
        content = version_file.read_text(encoding='utf-8')

        # Update version table rows: replace any v\d+\.\d+[\.\d]* cell values
        # in the three component rows (skill.md, adapters, templates)
        content = re.sub(
            r'(\|\s*\*\*skill\.md\*\*\s*\|\s*)v[\d.]+(\s*\|)',
            rf'\g<1>v{version}\g<2>',
            content,
        )
        content = re.sub(
            r'(\|\s*\*\*适配器\*\*\s*\|\s*)v[\d.]+(\s*\|)',
            rf'\g<1>v{version}\g<2>',
            content,
        )
        content = re.sub(
            r'(\|\s*\*\*模板\*\*\s*\|\s*)v[\d.]+(\s*\|)',
            rf'\g<1>v{version}\g<2>',
            content,
        )

        # Update all date cells in the version table (| YYYY-MM-DD |)
        content = re.sub(
            r'(\|\s*✅[^\|]*\|\s*)\d{4}-\d{2}-\d{2}(\s*\|)',
            rf'\g<1>{today}\g<2>',
            content,
        )

        # Update "最后更新" standalone line if present
        content = re.sub(
            r'(\*\*最后更新\*\*：)\d{4}-\d{2}-\d{2}',
            rf'\g<1>{today}',
            content,
        )

        version_file.write_text(content, encoding='utf-8')

    @staticmethod
    def _get_timestamp() -> str:
        """Get current timestamp in ISO format."""
        return datetime.now(timezone.utc).isoformat().replace('+00:00', 'Z')


@click.command()
@click.option(
    '--input',
    type=click.Path(exists=True),
    default='skill.md',
    help='Path to skill.md file'
)
@click.option(
    '--templates',
    type=click.Path(exists=True),
    default='tools/templates/adapter',
    help='Path to templates directory'
)
@click.option(
    '--output',
    type=click.Path(),
    default='adapters',
    help='Output directory for adapters'
)
@click.option(
    '--platforms',
    type=str,
    default=None,
    help='Comma-separated list of platforms (default: all)'
)
@click.option(
    '--config',
    type=click.Path(exists=True),
    default=None,
    help='Path to YAML configuration file'
)
@click.option(
    '--version',
    type=str,
    default=None,
    help='Force version number'
)
@click.option(
    '--dry-run',
    is_flag=True,
    help='Preview generation without writing files'
)
@click.option(
    '--validate/--no-validate',
    default=True,
    help='Validate input before generation (default: on)'
)
def main(input, templates, output, platforms, config, version, dry_run, validate):
    """Generate adapters from skill definition."""
    try:
        generator = AdapterGenerator(
            skill_file=input,
            template_dir=templates,
            output_dir=output,
            config_file=config,
        )
        
        # Parse platform list
        target_platforms = None
        if platforms:
            target_platforms = [p.strip() for p in platforms.split(',')]
        
        # Generate adapters
        result = generator.generate(
            platforms=target_platforms,
            dry_run=dry_run,
            validate=validate,
            force_version=version,
        )
        
        # Output results
        if result.success:
            click.echo(f"✓ Generation completed in {result.duration_seconds:.2f}s")
            click.echo(f"  Version: {result.version}")
            click.echo(f"  Generated files: {len(result.generated_files)}")
            for platform, path in result.generated_files.items():
                click.echo(f"    - {platform}: {path}")
            if result.validation_warnings:
                click.echo(f"\n⚠ Adapter validation warnings ({len(result.validation_warnings)}):")
                for w in result.validation_warnings:
                    click.echo(f"    {w}")
            # Remind user about cursorrules (manual maintenance, not auto-generated)
            cursorrules_file = Path(output) / "cursorrules"
            if cursorrules_file.exists():
                click.echo(f"\nℹ️ Note: 'cursorrules' (Cursor legacy format) is manually maintained and was NOT auto-generated.")
                click.echo(f"   If skill.md changed, manually review and update: {cursorrules_file}")
        else:
            click.echo("✗ Generation failed")
            for error in result.errors:
                click.echo(f"  ERROR: {error}")
            exit(1)
    
    except Exception as e:
        click.echo(f"✗ Error: {str(e)}", err=True)
        exit(1)


if __name__ == '__main__':
    import sys
    import io
    import logging
    from datetime import datetime
    from pathlib import Path

    # Determine log directory: tools/logs
    log_dir = Path(__file__).parent / "logs"
    log_dir.mkdir(parents=True, exist_ok=True)
    
    # Generate timestamped log file path
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    log_file = log_dir / f"project_orchestrator_{timestamp}.log"

    # Set up basic logging to both stdout and a file
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
        handlers=[
            logging.FileHandler(str(log_file), encoding='utf-8'),
            logging.StreamHandler(sys.stdout)
        ]
    )
    # Force UTF-8 encoding for standard output on Windows to prevent UnicodeEncodeError
    if sys.platform.startswith('win'):
        sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')
        sys.stderr = io.TextIOWrapper(sys.stderr.buffer, encoding='utf-8', errors='replace')
    main()
