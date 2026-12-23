"""SQLite 数据库在线备份脚本（独立运行，不接入业务代码）。

用法：cd backend && python scripts/backup.py
"""
import os
import sqlite3
from datetime import datetime
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent


def main() -> None:
    env = os.getenv("CF_ENVIRONMENT", "DEV").strip().upper()
    default_db = BACKEND_DIR / "data" / f"campusflow_{env.lower()}.db"
    db_path = Path(os.getenv("CF_DATABASE_PATH", str(default_db))).expanduser().resolve()
    if not db_path.is_file():
        raise SystemExit(f"数据库文件不存在：{db_path}")

    backup_root = BACKEND_DIR / "data" / "backups"
    backup_root.mkdir(parents=True, exist_ok=True)
    target = backup_root / f"campusflow_{datetime.now().strftime('%Y%m%d_%H%M%S')}.db"

    src = sqlite3.connect(str(db_path))
    dst = sqlite3.connect(str(target))
    try:
        with dst:
            src.backup(dst)
    finally:
        dst.close()
        src.close()
    print(f"备份完成：{target}")


if __name__ == "__main__":
    main()
