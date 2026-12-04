from pathlib import Path

folder = Path("archive/独立审计与策略返修/F6_Bot策略优化交付_20261018/test_results")
for p in folder.glob("*.log"):
    try:
        content = p.read_bytes().decode("utf-16le", errors="ignore")
        p.write_text(content, encoding="utf-8")
        print(f"Converted {p.name} to UTF-8")
    except Exception as e:
        print(f"Error {p.name}: {e}")
