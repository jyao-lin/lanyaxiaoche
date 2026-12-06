"""pytest 配置：让 tests/ 能直接 import app.*（不用装包）。

运行：pytest -v
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
