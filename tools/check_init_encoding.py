"""Verify encoding, BOM, and line endings of init.ps1 and init.sh (M1)."""
from pathlib import Path
import sys


def check_init_encoding(root: Path) -> int:
    errors = []
    ps1_path = root / "init.ps1"
    sh_path = root / "init.sh"

    if ps1_path.exists():
        ps1 = ps1_path.read_bytes()
        if not ps1.startswith(b"\xef\xbb\xbf"):
            errors.append(
                "init.ps1 missing UTF-8 BOM (EF BB BF). Fix: "
                "python -c \"from pathlib import Path; p=Path('init.ps1'); "
                "b=p.read_bytes().lstrip(b'\\xef\\xbb\\xbf').replace(b'\\r\\n',b'\\n').replace(b'\\n',b'\\r\\n'); "
                "p.write_bytes(b'\\xef\\xbb\\xbf'+b)\""
            )
        if b"\n" in ps1.replace(b"\r\n", b""):
            errors.append("init.ps1 contains bare LF line endings (expected CRLF).")

    if sh_path.exists():
        sh = sh_path.read_bytes()
        if not sh.startswith(b"#"):
            errors.append("init.sh must start with '#' (no UTF-8 BOM allowed).")
        if b"\r" in sh:
            errors.append("init.sh contains CR/CRLF line endings (expected pure LF).")

    if errors:
        for err in errors:
            print(f"[encoding-check] ERROR: {err}", file=sys.stderr)
        return 1

    print("[encoding-check] OK: init.ps1 (BOM=1, CRLF) and init.sh (BOM=0, LF)")
    return 0


if __name__ == "__main__":
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()
    sys.exit(check_init_encoding(target))
