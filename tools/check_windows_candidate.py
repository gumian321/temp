"""Verify an existing Windows package without rebuilding or touching player saves."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

from run_checks import ROOT, isolated_environment


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--package', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--checks', nargs='+', choices=['ui', 'exit', 'cave'], default=['ui', 'exit', 'cave'])
    args = parser.parse_args()
    package = args.package.resolve()
    output = args.output.resolve()
    if not output.is_relative_to((ROOT / 'artifacts').resolve()):
        parser.error('--output must stay inside project artifacts')
    executable = package / 'RunBuildPew.exe'
    if not executable.is_file():
        parser.error('Missing package executable')
    output.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    reports = []
    startup = None
    if os.name == 'nt':
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = subprocess.SW_HIDE
    with tempfile.TemporaryDirectory(prefix='centipede-release-check-') as directory:
        for case in args.checks:
            environment = isolated_environment(Path(directory) / case)
            environment['RBPEW_TEST_EXPORTED'] = '1'
            command = [str(executable), '--audio-driver', 'Dummy', '--windowed', '--resolution', '1440x900',
                       '--position', '-10000,-10000', '--fixed-fps', '60', '--', '--review-' + case + '-check']
            process = subprocess.run(command, cwd=package, env=environment, capture_output=True, text=True,
                                     encoding='utf-8', errors='replace', timeout=120, startupinfo=startup)
            log = process.stdout + process.stderr
            (output / (case + '.log')).write_text(log, encoding='utf-8')
            checked, warnings = re.subn(
                r'ERROR: Failed to read the root certificate store\.\r?\n\s+at: get_system_ca_certificates \(platform/windows/os_windows\.cpp:\d+\)\r?\n?',
                '', log) if os.name == 'nt' else (log, 0)
            records = []
            for line in log.splitlines():
                try:
                    value = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(value, dict) and 'checks' in value:
                    records.append(value)
            report = records[-1] if records else {}
            passed = (process.returncode == 0 and 'ERROR:' not in checked and report.get('passed', False)
                      and (report.get('startup_exit', False) if case == 'exit' else report.get('exported', False)))
            report = report | {'case': case, 'passed': passed, 'exit_code': process.returncode,
                               'isolated_user_data': True, 'platform_certificate_warnings': warnings}
            # Screenshots live only in the disposable profile; retain structured checks.
            report.pop('captures', None)
            reports.append(report)
            print(json.dumps({'case': case, 'passed': passed, 'checks': len(report.get('checks', []))}), flush=True)
    unchanged = hashlib.sha256(executable.read_bytes()).hexdigest() == digest
    result = {'passed': unchanged and all(item['passed'] for item in reports), 'executable_sha256': digest,
              'executable_unchanged': unchanged, 'reports': reports,
              'scope': 'Actual exported Windows entry points, isolated profiles, native renderer with fixed FPS. Functional checks, not performance acceptance.'}
    (output / 'report.json').write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
