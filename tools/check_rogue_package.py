"""Check a built core-rebuild executable without opening the player's save."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile

from run_checks import ROOT, isolated_environment


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    parser.add_argument("--report", required=True, type=Path)
    args = parser.parse_args()
    executable = args.executable.resolve()
    if not executable.is_relative_to(ROOT / "artifacts"):
        parser.error("Use a project artifact executable")
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = subprocess.SW_HIDE
    with tempfile.TemporaryDirectory(prefix="centipede-rogue-package-") as temporary:
        environment = isolated_environment(Path(temporary))
        result = subprocess.run(
            [str(executable), "--audio-driver", "Dummy", "--windowed", "--resolution", "1440x900",
             "--position", "-10000,-10000", "--fixed-fps", "60", "--", "--rogue-review-check"],
            cwd=executable.parent, env=environment, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=90, startupinfo=startup,
        )
    output = result.stdout + result.stderr
    records = [json.loads(line.split("ROGUE_PACKAGE_REVIEW=", 1)[1])
               for line in output.splitlines() if "ROGUE_PACKAGE_REVIEW=" in line]
    checked = re.sub(r"ERROR: Failed to read the root certificate store\.\r?\n\s+at: get_system_ca_certificates \(platform/windows/os_windows\.cpp:\d+\)\r?\n?", "", output)
    report = records[-1] if records else {"passed": False, "error": "No executable review report"}
    report["exit_code"] = result.returncode
    report["sha256"] = hashlib.sha256(executable.read_bytes()).hexdigest()
    report["isolated_user_data"] = "TEST_USER_DIR=" in output
    report["passed"] = bool(report.get("passed") and report.get("exported") and report["isolated_user_data"]
                            and not result.returncode and "ERROR:" not in checked)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    args.report.with_suffix(".log").write_text(output, encoding="utf-8")
    print(json.dumps(report, ensure_ascii=False), flush=True)
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
