"""Compatibility launcher. Requires Node.js, Playwright and a Chromium browser."""
import os
import subprocess
from pathlib import Path

if __name__ == "__main__":
    if os.getenv("CHROMIUM"):
        os.environ.setdefault("CHROME_PATH",os.environ["CHROMIUM"])
    subprocess.run(["node",str(Path(__file__).with_suffix(".cjs"))],check=True)
