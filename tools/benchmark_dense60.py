"""Compare complete old/new combat paths in the same frozen Windows release."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

from run_checks import ROOT, isolated_environment
from run_battle_replay import environment_assignment
from benchmark_environment import EnvironmentMonitor

LEGACY_FLAGS = [
    "CONTACT_INDEX", "STAMP_QUADS", "SPRITE_STREAM", "LAZY_FAMILY",
    "IMPACT_GATE", "SHARED_HIT_CONTACT", "CONTACT_STREAM", "BLAST_STREAM",
    "UNIQUE_NEAREST", "STRUGGLE_GATE", "POSE_ROWS", "ATTACHMENT_CACHE",
    "NATIVE_TRAIL_MESH", "NATIVE_SOFT_LATTICE", "NATIVE_FLIGHT_PAYLOAD", "NATIVE_STAMP_PAYLOAD", "NATIVE_BODY_POSE", "NATIVE_TARGET_RANK",
    "NATIVE_SURFACE_POINT", "ANATOMY_BORDER", "RIG_BINDING_CACHE", "NATIVE_SOFT_STEP", "NATIVE_TRAIL_PATH", "NATIVE_STROKES", "NATIVE_RUN_INDICES", "NATIVE_ATTACHMENTS", "FLIGHT_PROJECTION", "HOSTILE_DRAW_CUES",
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    parser.add_argument("--baseline-executable",type=Path,help="Optional frozen previous release; both releases use production defaults unless --legacy-flags is explicit")
    parser.add_argument("--tag", required=True)
    parser.add_argument("--load", choices=("upgrades", "barrage"), default="upgrades")
    parser.add_argument("--samples", type=int, default=600)
    parser.add_argument("--pairs", type=int, default=2)
    parser.add_argument("--actors", type=int, default=120)
    parser.add_argument("--cave", action="store_true", help="Keep production wall-clock navigation budgets; unequal signatures invalidate the comparison")
    parser.add_argument("--same-thread", choices=("safe", "separate"))
    parser.add_argument("--legacy-flags",nargs='+',choices=LEGACY_FLAGS,help="Compare only the selected exact paths; all unselected paths retain production defaults")
    parser.add_argument("--visible",action="store_true",help="Show the real test window without taking focus")
    parser.add_argument("--foreground",action="store_true",help="Show and activate each test window, matching normal foreground gameplay")
    parser.add_argument("--attribute",action="store_true",help="Collect phase attribution separately; changes overhead and is not the primary timing result")
    parser.add_argument("--baseline-env",action="append",type=environment_assignment,default=[])
    parser.add_argument("--candidate-env",action="append",type=environment_assignment,default=[])
    args = parser.parse_args()
    if not re.fullmatch(r"[A-Za-z0-9-]+", args.tag):
        parser.error("Invalid tag")
    if not 60 <= args.samples <= 1800 or not 1 <= args.pairs <= 4:
        parser.error("Use 60..1800 samples and 1..4 pairs")
    executable = args.executable.resolve()
    if not executable.is_file():
        parser.error("Missing executable")
    baseline=args.baseline_executable.resolve() if args.baseline_executable else executable
    if not baseline.is_file():parser.error('Missing baseline executable')
    selected_flags=args.legacy_flags if args.legacy_flags is not None else ([] if args.baseline_executable else LEGACY_FLAGS)
    folder = ROOT / "artifacts" / args.tag
    folder.mkdir(exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    baseline_digest=hashlib.sha256(baseline.read_bytes()).hexdigest()
    cases = []
    # Alternate the order to expose warmup/background-load bias.
    for pair in range(args.pairs):
        for optimized in ([False, True] if pair % 2 == 0 else [True, False]):
            name = f'{pair + 1}-{"optimized" if optimized else "legacy"}'
            output = folder / name
            output.mkdir()
            environment = isolated_environment(output / "profile")
            for key in list(environment):
                if key.startswith('RBPEW_') and key!='RBPEW_TEST_SANDBOX':environment.pop(key)
            environment.update({"RBPEW_LEGACY_" + key: "0" if optimized else "1" for key in selected_flags})
            environment.update(dict(args.candidate_env if optimized else args.baseline_env))
            environment.update({
                "RBPEW_PRESSURE_TAG": name,
                "RBPEW_PRESSURE_UPGRADE_SHAPES": "1" if args.load == "upgrades" else "0",
                "RBPEW_PRESSURE_OPEN_FIELD": "1" if args.load == "barrage" and not args.cave else "0",
                "RBPEW_PRESSURE_ENEMIES": str(args.actors),
                "RBPEW_PRESSURE_WARMUP": "90",
                "RBPEW_PRESSURE_SAMPLES": str(args.samples),
                "RBPEW_PRESSURE_ATTRIBUTION": "1" if args.attribute else "0",
                "RBPEW_PRESSURE_OUTPUT": (output / "report.json").as_posix(),
                "RBPEW_PRESSURE_FOREGROUND": "1" if args.foreground else "0",
            })
            thread = args.same_thread or ("separate" if optimized or args.baseline_executable else "safe")
            command = [str(executable if optimized else baseline), "--windowed", "--resolution", "1440x900",
                       "--position", "80,50" if args.visible or args.foreground else "-10000,-10000", "--audio-driver", "Dummy",
                       "--render-thread", thread, "--log-file", str(output / "engine.log"),
                       "--", "--review-dense-check"]
            startup = subprocess.STARTUPINFO()
            startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
            startup.wShowWindow = 5 if args.foreground else (4 if args.visible else subprocess.SW_HIDE)
            process = subprocess.Popen(command, cwd=ROOT, env=environment, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                       text=True, encoding="utf-8", errors="replace", startupinfo=startup)
            with EnvironmentMonitor(process.pid) as monitor:
                try: stdout, stderr = process.communicate(timeout=180)
                except subprocess.TimeoutExpired:
                    process.kill();process.communicate();raise
            (output / 'environment.json').write_text(json.dumps(monitor.rows, indent=2), encoding='utf-8')
            log = stdout + stderr
            (output / "stdout.log").write_text(log, encoding="utf-8")
            checked = re.sub(r"ERROR: Failed to read the root certificate store\.\r?\n\s+at: get_system_ca_certificates \(platform/windows/os_windows\.cpp:\d+\)\r?\n?", "", log)
            if process.returncode or "ERROR:" in checked or not (output / "report.json").is_file():
                raise RuntimeError(f"{name} failed: {log[-2500:]}")
            report = json.loads((output / "report.json").read_text(encoding="utf-8"))
            if report["debug_build"] or not report["exported"]:
                raise RuntimeError("A real release export is required")
            config = report["config"]
            separate = config["render_thread_id"] != config["main_thread_id"]
            if separate != (thread == "separate"):
                raise RuntimeError("Actual render thread does not match the requested mode")
            item = {key: report[key] for key in ["config", "renderer", "summary", "signature"]}
            item.update(case=name, optimized=optimized, render_thread=thread)
            cases.append(item)
            identical = all(case["signature"] == cases[0]["signature"] for case in cases)
            result = {"executable_sha256": digest, "load": args.load,
                      "baseline_executable_sha256":baseline_digest,"legacy_flags":selected_flags,"attribution":args.attribute,"visible":args.visible,"foreground":args.foreground,
                      "lane_overrides":{"baseline":dict(args.baseline_env),"candidate":dict(args.candidate_env)},
                      "scope": report["scope"], "same_thread": args.same_thread,
                      "identical_simulation": identical, "cases": cases}
            (folder / "comparison.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
            print(json.dumps({"case": name, "frame_ms": report["summary"]["frame_ms"],
                              "simulation_ms": report["summary"]["simulation_ms"]["mean"],
                              "sync_ms": report["summary"]["visual_sync_ms"]["mean"],
                              "identical_simulation": identical}), flush=True)
            if not identical:
                raise RuntimeError("Old/new simulation differs; timing must not be accepted")
    if hashlib.sha256(executable.read_bytes()).hexdigest() != digest:
        raise RuntimeError("Release changed during comparison")
    if hashlib.sha256(baseline.read_bytes()).hexdigest()!=baseline_digest:raise RuntimeError('Baseline changed during comparison')


if __name__ == "__main__":
    main()
