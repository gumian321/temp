"""Jump to captured late-game load and screen performance variants serially.

Examples:
  python tools/run_stress_lab.py --tag lab-far --experiment far-motion
  python tools/run_stress_lab.py --tag lab-far-check --preset verify --candidate far3
  python tools/run_stress_lab.py --tag lab-cpu5 --experiment cpu5 --executable artifacts/cpu-depth-20261027-5/RunBuildPew.exe

This measures a real late-game workload immediately; it cannot establish a
thirty-minute average. No accelerated progression or wall-budget overrides.
"""
import argparse
import datetime
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys
import time

from run_checks import ROOT
from run_battle_replay import create_parser as replay_parser

PRESETS = {
    'native-probe': {'fixtures': ['late-loaded40', 'late-world', 'late-mining'], 'steps': ['native'], 'warmup': 30, 'samples': 60, 'order': 'legacy,optimized,optimized,legacy'},
    'screen': {'fixtures': ['late-world'], 'steps': ['30'], 'warmup': 45, 'samples': 180, 'order': 'legacy,optimized'},
    'quick': {'fixtures': ['late-world'], 'steps': ['30'], 'warmup': 60, 'samples': 240, 'order': 'legacy,optimized,optimized,legacy'},
    'verify': {'fixtures': ['late-world', 'late-modules', 'late-mining'], 'steps': ['30', '60', 'native'], 'warmup': 120, 'samples': 360, 'order': 'legacy,optimized,optimized,legacy'},
}
EXPERIMENTS = {
    'far-motion': {'baseline': 'current', 'baseline_env': {'RBPEW_ENABLE_FAR_MOTION': '1', 'RBPEW_FAR_MOTION_PERIOD': '6'}, 'candidates': {
        'far3': {'RBPEW_ENABLE_FAR_MOTION': '1', 'RBPEW_FAR_MOTION_PERIOD': '3'},
        'far-off': {'RBPEW_ENABLE_FAR_MOTION': '0'},
    }},
    'spatial-reuse': {'baseline': 'current', 'baseline_env': {}, 'candidates': {'reuse-off': {'RBPEW_ENABLE_SPATIAL_CELL_REUSE': '0'}}},
    'nav-memo': {'baseline': 'current', 'baseline_env': {}, 'candidates': {'memo-off': {'RBPEW_ENABLE_SHARED_NAV_PATHS': '0'}}},
    'wide-contact': {'baseline': 'current', 'baseline_env': {}, 'candidates': {'wide-off': {'RBPEW_ENABLE_WIDE_NEAR_CONTACT': '0'}}},
    'collision-working-set': {'baseline': 'current', 'baseline_env': {'RBPEW_ENABLE_COLLISION_WORKING_SET': '0'}, 'candidates': {
        'rows8k': {'RBPEW_ENABLE_COLLISION_WORKING_SET': '1', 'RBPEW_GEOMETRY_CAPACITY': '12000', 'RBPEW_COLLISION_ROW_CAPACITY': '8192'},
        'geometry32k': {'RBPEW_ENABLE_COLLISION_WORKING_SET': '1', 'RBPEW_GEOMETRY_CAPACITY': '32768', 'RBPEW_COLLISION_ROW_CAPACITY': '2048'},
        'both-caches': {'RBPEW_ENABLE_COLLISION_WORKING_SET': '1', 'RBPEW_GEOMETRY_CAPACITY': '32768', 'RBPEW_COLLISION_ROW_CAPACITY': '8192'},
    }},
    'endless-gate-keys': {'baseline': 'current', 'baseline_env': {'RBPEW_ENABLE_ENDLESS_GATE_KEYS': '0'}, 'candidates': {'gate-keys': {'RBPEW_ENABLE_ENDLESS_GATE_KEYS': '1'}}},
    'far-input-locals': {'baseline': 'current', 'baseline_env': {'RBPEW_ENABLE_FAR_INPUT_LOCALS': '0'}, 'candidates': {'input-locals': {'RBPEW_ENABLE_FAR_INPUT_LOCALS': '1'}}},
    'cpu5': {'baseline': 'candidate13', 'baseline_env': {}, 'candidates': {'cpu5': {}}},
    'repeatability': {'baseline': 'current', 'baseline_env': {}, 'candidates': {'same-code': {}}},
}


def identifier(value):
    if not value or not value.replace('-', '').isalnum() or len(value) > 64:
        raise argparse.ArgumentTypeError('Use letters, digits and hyphens, at most 64 characters')
    return value


def read_fixtures(path):
    data = json.loads(path.read_text(encoding='utf-8'))
    if data.get('format') != 1:
        raise ValueError('Unsupported fixture manifest')
    return {item['id']: item for item in data['fixtures']}


def summarize(comparison, target_fps=50):
    """Aggregate frame costs without averaging instantaneous frame rates."""
    lanes = {}
    for mode in ['legacy', 'optimized']:
        reports = [item['report'] for item in comparison['results'] if item['mode'] == mode]
        frames = sum(item['frame']['frames'] for item in reports)
        milliseconds = sum(item['frame']['mean_ms'] * item['frame']['frames'] for item in reports)
        mean = milliseconds / frames
        means = [item['frame']['mean_ms'] for item in reports]
        phases = {}
        for field in ['combat_phase_mean_ms', 'main_phase_mean_ms']:
            keys = set().union(*(item.get(field, {}) for item in reports))
            phases[field] = {key: sum(item.get(field, {}).get(key, 0) * item['frame']['frames'] for item in reports) / frames for key in sorted(keys)}
        lanes[mode] = {
            'repeat_count': len(reports),
            'frames': frames, 'mean_ms': mean, 'rendered_fps': 1000 / mean,
            'frame_mean_range_ms': [min(means), max(means)],
            'repeat_spread_percent': (max(means) / min(means) - 1) * 100,
            'p95_range_ms': [min(item['frame']['p95_ms'] for item in reports), max(item['frame']['p95_ms'] for item in reports)],
            'p99_range_ms': [min(item['frame']['p99_ms'] for item in reports), max(item['frame']['p99_ms'] for item in reports)],
            'draw_calls_mean': sum(item.get('draw_calls', {}).get('mean', item.get('counts', {}).get('draw_calls', 0)) * item['frame']['frames'] for item in reports) / frames,
            'counts': [item['counts'] for item in reports], 'phases': phases,
            'normal_work_budgets': all(not item['diagnostic_work_budgets']['enabled'] and item['diagnostic_work_budgets']['nav_prepare_wall_usec'] == 1200 and item['diagnostic_work_budgets']['spawn_prewarm_cells_per_call'] == 0 for item in reports),
        }
    change = (lanes['optimized']['mean_ms'] / lanes['legacy']['mean_ms'] - 1) * 100
    worst_spread = max(lane['repeat_spread_percent'] for lane in lanes.values())
    return {'lanes': lanes, 'frame_cost_change_percent': change,
            'repeat_noise_warning': any(lane['repeat_count'] < 2 for lane in lanes.values()) or worst_spread > 10 or abs(change) < worst_spread,
            'candidate_under_20ms_mean': lanes['optimized']['mean_ms'] < 20,
            'target_fps': target_fps, 'target_frame_ms': 1000 / target_fps,
            'candidate_within_target_mean': lanes['optimized']['mean_ms'] <= 1000 / target_fps,
            'acceptance': None}


def load_retained(expected, comparison):
    return all(
        item['report'].get('sampled_population', {}).get('parts_min', item['report']['counts']['parts']) >= expected['captured_player_parts'] * .8
        and item['report'].get('sampled_population', {}).get('actors_min', item['report']['counts']['actors']) >= expected['captured_actors'] * .8
        for item in comparison['results'])


def write_summary(folder, report):
    (folder / 'stress-report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    lines = ['# Late-game stress lab', '',
             'Captured real thirty-minute battles, restored immediately. Normal gameplay work budgets and full rendering. Short-run diagnostic only; thirty-minute average has not been established.', '',
             '| Fixture / step | Candidate | Baseline ms | Candidate ms | Change | Candidate FPS | Screening status |',
             '| --- | --- | ---: | ---: | ---: | ---: | --- |']
    for row in report['cases']:
        a, b = row['summary']['lanes']['legacy'], row['summary']['lanes']['optimized']
        status = 'population changed; exclude' if not row['summary'].get('late_load_retained_at_end', True) else ('navigation unchecked/stalled' if not row['summary'].get('navigation_progress_verified', False) else ('repeat needed' if row['summary']['repeat_noise_warning'] else 'within screening limit'))
        lines.append(f"| {row['fixture']} / {row['step']} | {row['candidate']} | {a['mean_ms']:.2f} | {b['mean_ms']:.2f} | {row['summary']['frame_cost_change_percent']:+.1f}% | {b['rendered_fps']:.2f} | {status} |")
    lines += ['', 'Lower frame time is better. P95/P99, inclusive CPU phases, actual population counts and per-process results are in stress-report.json and each comparison.json. Nested CPU phases overlap; do not add them together.', '',
              'Fixed simulation steps of 1/30 and 1/60 are uncapped rendering diagnostics. Native uses actual elapsed simulation time; lane trajectories can diverge. Derived caches are rebuilt and warmed before sampling. Source/editor runs are relative screening evidence; use a release executable before drawing absolute performance conclusions.']
    (folder / 'stress-report.md').write_text('\n'.join(lines) + '\n', encoding='utf-8')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--tag', type=identifier)
    parser.add_argument('--preset', choices=PRESETS, default='quick')
    parser.add_argument('--experiment', choices=EXPERIMENTS, default='far-motion')
    parser.add_argument('--candidate', action='append', help='Select candidate(s) from the experiment; default all')
    parser.add_argument('--variants', type=Path, help='JSON object: baseline, baseline_env and named candidates; same structure as built-in experiments')
    parser.add_argument('--fixture', action='append', help='Override preset fixture IDs')
    parser.add_argument('--step', action='append', choices=['30', '60', 'native'], help='Override preset simulation steps')
    parser.add_argument('--executable', type=Path)
    parser.add_argument('--baseline-executable', type=Path, help='Frozen baseline release; requires --executable for the candidate')
    parser.add_argument('--target-fps', type=float, default=50, help='Short-run frame budget only; does not establish longrun acceptance')
    parser.add_argument('--context-note', action='append', default=[], help='Record other running workloads or comparison conditions')
    parser.add_argument('--profile', action='store_true', help='Continuous CPU phase diagnostics; overhead changes frame timings, use separately from primary performance screening')
    parser.add_argument('--offscreen', action='store_true', help='Keep native test windows away from the desktop without minimizing or changing rendering')
    parser.add_argument('--input-direction', choices=['velocity', 'away-boss'], help='Override the fixture fixed input heading for every lane')
    parser.add_argument('--list', action='store_true')
    args = parser.parse_args()
    if not math.isfinite(args.target_fps) or not 0 < args.target_fps <= 240:
        parser.error('--target-fps must be finite and between 0 and 240')
    fixtures = read_fixtures(ROOT / 'tools/performance_lab_fixtures.json')
    if args.list:
        print(json.dumps({'fixtures': fixtures, 'presets': PRESETS, 'experiments': EXPERIMENTS}, ensure_ascii=False, indent=2)); return 0
    if not args.tag:
        parser.error('--tag is required unless --list is used')
    plan = dict(PRESETS[args.preset])
    if args.fixture: plan['fixtures'] = args.fixture
    if args.step: plan['steps'] = args.step
    experiment = json.loads(args.variants.read_text(encoding='utf-8')) if args.variants else EXPERIMENTS[args.experiment]
    candidates = args.candidate or list(experiment['candidates'])
    if not candidates: parser.error('At least one candidate is required')
    for candidate in candidates:
        identifier(candidate)
        if candidate not in experiment['candidates']: parser.error('Unknown candidate: ' + candidate)
    for name in plan['fixtures']:
        if name not in fixtures: parser.error('Unknown fixture: ' + name)
        path = ROOT / fixtures[name]['path']
        if not path.is_file(): parser.error('Missing captured fixture: ' + str(path))
        if hashlib.sha256(path.read_bytes()).hexdigest() != fixtures[name]['sha256']:
            parser.error('Fixture differs from immutable manifest: ' + name)
    executable = args.executable.resolve() if args.executable else None
    if executable and not executable.is_file(): parser.error('Missing executable')
    baseline_executable = args.baseline_executable.resolve() if args.baseline_executable else None
    if baseline_executable and (not executable or not baseline_executable.is_file()):
        parser.error('--baseline-executable requires existing baseline and candidate --executable')
    folder = ROOT / 'artifacts' / args.tag
    folder.mkdir(exist_ok=False)
    report = {'scope': __doc__, 'started_at_utc': datetime.datetime.now(datetime.timezone.utc).isoformat(),
              'preset': plan, 'experiment': experiment, 'executable': str(executable) if executable else None,
              'baseline_executable': str(baseline_executable) if baseline_executable else None,
              'target_fps': args.target_fps, 'context_notes': args.context_note,
              'continuous_phase_profiling': args.profile,
              'fixtures': [fixtures[name] for name in plan['fixtures']], 'cases': [], 'complete': False,
              'acceptance': None, 'rendering': 'native window, original resolution and effects; audio driver Dummy; serialized jobs'}
    began = time.monotonic()
    write_summary(folder, report)
    for name in plan['fixtures']:
        for step in plan['steps']:
            for candidate in candidates:
                case_tag = f'{args.tag}-{len(report["cases"])+1:02d}'
                command = [sys.executable, str(ROOT / 'tools/run_battle_replay.py'), str(ROOT / fixtures[name]['path']), '--tag', case_tag,
                           '--baseline', experiment.get('baseline', 'current'), '--production-defaults', '--no-activate', '--order', plan['order'],
                           '--warmup', str(plan['warmup']), '--samples', str(plan['samples']), '--timeout-seconds', '180']
                command += ['--native-dt'] if step == 'native' else ['--simulation-fps', step]
                command += ['--input-direction', args.input_direction or fixtures[name].get('input_direction', 'velocity')]
                if not args.profile: command += ['--performance-only']
                if args.offscreen: command += ['--offscreen']
                if executable: command += ['--executable', str(executable)]
                if baseline_executable: command += ['--baseline-executable', str(baseline_executable)]
                for lane, values in [('baseline', experiment.get('baseline_env', {})), ('optimized', experiment['candidates'][candidate])]:
                    for key, value in values.items(): command += [f'--{lane}-env', f'{key}={value}']
                # Validate every lane argument before launching the engine.
                replay_parser().parse_args(command[2:])
                print(json.dumps({'fixture': name, 'step': step, 'candidate': candidate, 'case': case_tag}), flush=True)
                subprocess.run(command, cwd=ROOT, check=True)
                comparison_path = ROOT / 'artifacts' / case_tag / 'comparison.json'
                comparison = json.loads(comparison_path.read_text(encoding='utf-8'))
                summary = summarize(comparison, args.target_fps)
                # A slower native replay advances further through combat for the
                # same frame count. Losing most modules changes the workload;
                # successful execution alone is not a valid performance result.
                expected = fixtures[name]
                workload_kept = load_retained(expected, comparison)
                summary['late_load_retained_at_end'] = workload_kept
                summary['navigation_progress_verified'] = all(item['report'].get('navigation_progress', {}).get('starvation_free', False) for item in comparison['results'])
                summary['suitable_for_performance_conclusion'] = workload_kept and summary['navigation_progress_verified'] and not summary['repeat_noise_warning']
                if not all(lane['normal_work_budgets'] for lane in summary['lanes'].values()):
                    raise RuntimeError('Stress lab unexpectedly used altered work budgets')
                report['cases'].append({'fixture': name, 'step': step, 'candidate': candidate, 'comparison': str(comparison_path), 'summary': summary})
                report['wall_seconds'] = time.monotonic() - began
                write_summary(folder, report)
                print(json.dumps({'candidate': candidate, 'change_percent': summary['frame_cost_change_percent'], 'candidate_ms': summary['lanes']['optimized']['mean_ms'], 'noise_warning': summary['repeat_noise_warning']}), flush=True)
    report['complete'] = True
    report['wall_seconds'] = time.monotonic() - began
    write_summary(folder, report)
    print(str(folder / 'stress-report.md'), flush=True)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
