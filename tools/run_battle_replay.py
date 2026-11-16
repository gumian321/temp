"""Compare a diagnostic battle snapshot in isolated native-rendered processes."""
import argparse
import hashlib
import json
import math
import os
import re
from pathlib import Path
import shutil
import subprocess
import time

from run_checks import ROOT, isolated_environment
from analyze_playtest import read_rows
from build_deep_candidate import sources

INITIAL_FLAGS = [
    'RBPEW_LEGACY_MATERIAL_CERTIFICATES', 'RBPEW_LEGACY_NAV_ROW_SKIP',
    'RBPEW_LEGACY_PASSIVE_RENDER_SNAPSHOT', 'RBPEW_LEGACY_ORGAN_SUBMISSION',
    'RBPEW_LEGACY_SOFT_CLOCK', 'RBPEW_LEGACY_PARENT_POSE',
]
LATER_FLAGS = [
    'RBPEW_LEGACY_UID_HINTS', 'RBPEW_LEGACY_STATIONARY_ROOT',
    'RBPEW_LEGACY_ATTACHED_RECONCILE', 'RBPEW_LEGACY_ENEMY_GUN_INPUTS',
    'RBPEW_LEGACY_SWEEP_LOCAL_INVALIDATION', 'RBPEW_LEGACY_NAV_INVALIDATION',
    'RBPEW_LEGACY_SHIELD_PRESENTATION', 'RBPEW_LEGACY_HIDDEN_RIG_PARKING',
    'RBPEW_LEGACY_PIT_CLEARANCE',
    'RBPEW_LEGACY_FRACTURED_TEMPLATES',
    'RBPEW_LEGACY_VISUAL_SETTLING', 'RBPEW_LEGACY_SPATIAL_CELL_REUSE',
    'RBPEW_LEGACY_HOSTILE_GEOMETRY_BATCH', 'RBPEW_LEGACY_HOSTILE_INSTANCING',
    'RBPEW_LEGACY_TERRAIN_SURFACE_BATCH',
    'RBPEW_LEGACY_POD_GEOMETRY_BATCH',
    'RBPEW_LEGACY_RADAR_ICON_ATLAS',
    'RBPEW_LEGACY_EMPTY_WEAPON_NECK',
    'RBPEW_LEGACY_NECK_GEOMETRY_BATCH',
    'RBPEW_LEGACY_POINTER_GEOMETRY_BATCH',
    'RBPEW_LEGACY_REPAIR_TETHER_BATCH',
    'RBPEW_LEGACY_ACTOR_FLIGHT_BATCH',
    'RBPEW_LEGACY_RADAR_ICON_BATCH',
    'RBPEW_LEGACY_ENEMY_CORE_FRAME',
    'RBPEW_LEGACY_WALL_OVERLAP_MEMO',
    'RBPEW_LEGACY_AI_COMPONENT_FRAME', 'RBPEW_LEGACY_SPATIAL_BUILD',
    'RBPEW_LEGACY_NEAR_CONTACT_PROBE', 'RBPEW_LEGACY_ORBIT_OBSERVER_PRUNING',
    'RBPEW_LEGACY_NATIVE_CAVE_SWEEP', 'RBPEW_LEGACY_WIDE_NEAR_CONTACT',
    'RBPEW_LEGACY_NATIVE_OVERLAP', 'RBPEW_LEGACY_ABSENT_KNOCKBACK', 'RBPEW_LEGACY_OUTLINE_ONLY_GEOMETRY', 'RBPEW_LEGACY_FAR_MOTION', 'RBPEW_LEGACY_CONTACT_BOUNDS', 'RBPEW_LEGACY_SHARED_NAV_PATHS',
]
FLAGS = INITIAL_FLAGS + LATER_FLAGS
ENABLES = {'RBPEW_ENABLE_VISUAL_SETTLING': '1', 'RBPEW_ENABLE_SPATIAL_CELL_REUSE': '1',
           'RBPEW_ENABLE_HOSTILE_GEOMETRY_BATCH': '1', 'RBPEW_ENABLE_TERRAIN_SURFACE_BATCH': '1',
           'RBPEW_ENABLE_POD_GEOMETRY_BATCH': '1', 'RBPEW_ENABLE_RADAR_ICON_ATLAS': '1'}
ENABLES.update(RBPEW_ENABLE_NECK_GEOMETRY_BATCH='1', RBPEW_ENABLE_POINTER_GEOMETRY_BATCH='1')
ENABLES.update(RBPEW_ENABLE_REPAIR_TETHER_BATCH='1')
ENABLES.update(RBPEW_ENABLE_ACTOR_FLIGHT_BATCH='1')
ENABLES.update(RBPEW_ENABLE_RADAR_ICON_BATCH='1')
ENABLES.update(RBPEW_ENEMY_CORE_FRAME='1', RBPEW_ENABLE_WALL_OVERLAP_MEMO='1')
ENABLES.update(RBPEW_ENABLE_AI_COMPONENT_FRAME='1', RBPEW_ENABLE_SPATIAL_BUILD='1',
               RBPEW_ENABLE_NEAR_CONTACT_PROBE='1', RBPEW_ENABLE_ORBIT_OBSERVER_PRUNING='1')
ENABLES.update(RBPEW_ENABLE_NATIVE_CAVE_SWEEP='1', RBPEW_ENABLE_WIDE_NEAR_CONTACT='1')
ENABLES.update(RBPEW_ENABLE_NATIVE_OVERLAP='1', RBPEW_ENABLE_FAR_MOTION='1', RBPEW_ENABLE_CONTACT_BOUNDS='1', RBPEW_ENABLE_SHARED_NAV_PATHS='1')
EXPERIMENT_ENV = ['RBPEW_ENABLE_NATIVE_SMALL_SWEEPS', 'RBPEW_ENABLE_ORBIT_REACH_CACHE', 'RBPEW_ENABLE_WIDE_SWEEP_TILES', 'RBPEW_ENABLE_CLEAR_POINT_RING', 'RBPEW_CLEAR_POINT_CAPACITY',
                  'RBPEW_ENABLE_NATIVE_EDGE_PACK', 'RBPEW_ENABLE_FAR_INPUT_LOCALS',
                  'RBPEW_ENABLE_ENDLESS_GATE_KEYS', 'RBPEW_PROFILE_AI_DETAIL', 'RBPEW_PROFILE_MISSION_DETAIL', 'RBPEW_PROFILE_ORBIT_DETAIL']


EXPERIMENT_ENV += ['RBPEW_ENABLE_CENTIPEDE_BODY_BATCH', 'RBPEW_ENABLE_ORGAN_INSTANCE_BATCH',
                   'RBPEW_ENABLE_CAVE_DETAIL_BATCH', 'RBPEW_ENABLE_POINTER_INSTANCES',
                   'RBPEW_ENABLE_UI_REDRAW_CACHE', 'RBPEW_ENABLE_UNIFIED_CAVE_PASS',
                   'RBPEW_ENABLE_ORDERED_TEXTURE_RUNS', 'RBPEW_ENABLE_COMBINED_LIVING_PASSIVES',
                   'RBPEW_ENABLE_SHARED_HOSTILE_SPRITES']


def positive_seconds(value):
    """Reject invalid subprocess deadlines while parsing, before creating artifacts."""
    try:
        seconds = float(value)
    except ValueError as error:
        raise argparse.ArgumentTypeError('timeout-seconds must be a positive finite number') from error
    if not math.isfinite(seconds) or seconds <= 0:
        raise argparse.ArgumentTypeError('timeout-seconds must be a positive finite number')
    return seconds


def environment_assignment(value):
    """Parse one literal environment assignment; values are never shell commands."""
    key, separator, setting = value.partition('=')
    if not separator or not re.fullmatch(r'RBPEW_[A-Z0-9_]+', key):
        raise argparse.ArgumentTypeError('lane environment must be RBPEW_NAME=VALUE')
    if len(setting) > 4096 or any(ord(char) < 32 or ord(char) == 127 for char in setting):
        raise argparse.ArgumentTypeError('lane environment values must be printable and at most 4096 characters')
    return key, setting


def feature_environment(production_defaults, enabled, disabled):
    """Production mode lets the runtime choose defaults, including opt-in experiments."""
    result = {} if production_defaults else dict(ENABLES)
    result.update({flag: '1' for flag in enabled})
    result.update({flag: '0' for flag in disabled})
    return result


def configure_lane_environment(environment, mode, feature_enables, baseline_flags, lane_overrides):
    """Apply comparison features without carrying inherited enable flags into a lane."""
    result = dict(environment)
    for flag in list(ENABLES) + EXPERIMENT_ENV:
        result.pop(flag, None)
    result.update({flag: '0' for flag in FLAGS})
    result.update(feature_enables)
    if mode == 'legacy':
        result.update({flag: '1' for flag in baseline_flags})
    result.update(lane_overrides[mode])
    return result


def process_memory_high_water(process):
    """Windows process high-water counters, including restore and warmup."""
    if os.name != 'nt' or not getattr(process, '_handle', None):
        return None
    try:
        import ctypes
        from ctypes import wintypes
        class Counters(ctypes.Structure):
            _fields_ = [('cb', wintypes.DWORD), ('faults', wintypes.DWORD)] + [
                (name, ctypes.c_size_t) for name in ['peak_ws', 'ws', 'peak_paged', 'paged', 'peak_nonpaged', 'nonpaged', 'commit', 'peak_commit']]
        counters = Counters(); counters.cb = ctypes.sizeof(counters)
        query = ctypes.WinDLL('psapi', use_last_error=True).GetProcessMemoryInfo
        query.argtypes = [wintypes.HANDLE, ctypes.POINTER(Counters), wintypes.DWORD]
        query.restype = wintypes.BOOL
        if not query(wintypes.HANDLE(int(process._handle)), ctypes.byref(counters), counters.cb):
            return None
        return {'peak_working_set_bytes': counters.peak_ws, 'peak_commit_bytes': counters.peak_commit,
                'scope': 'Windows process high-water; includes loading, warmup and final screenshot, not steady-state RAM alone.'}
    except (AttributeError, OSError, ValueError):
        return None


def create_parser():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('--tag', required=True)
    parser.add_argument('--executable', type=Path)
    parser.add_argument('--baseline-executable', type=Path, help='Frozen baseline release for legacy lanes; requires --executable for candidate lanes')
    parser.add_argument('--godot', default='D:/godot/Godot_v4.6.3-stable_win64.exe')
    parser.add_argument('--order', default='legacy,optimized,optimized,legacy')
    parser.add_argument('--input-direction', choices=['velocity', 'away-boss'], default='velocity', help='Fixed input heading derived once from the captured state; never changes gameplay rules')
    parser.add_argument('--warmup', type=int, default=120)
    parser.add_argument('--samples', type=int, default=180)
    parser.add_argument('--timeout-seconds', type=positive_seconds, default=120.0, help='Positive per-process timeout; default: 120 seconds')
    parser.add_argument('--only', choices=FLAGS)
    parser.add_argument('--baseline', choices=['current', 'initial', 'candidate1', 'candidate3', 'candidate4', 'candidate5', 'candidate6', 'candidate7', 'candidate8', 'candidate9', 'candidate10', 'candidate11', 'candidate12', 'candidate13'], default='initial')
    parser.add_argument('--terrain-kernels', action='store_true', help='Instrument nested terrain calls; diagnostic overhead changes timing')
    parser.add_argument('--performance-only', action='store_true', help='Keep normal runtime logging but disable continuous per-actor phase instrumentation')
    parser.add_argument('--cpu-clock', action='store_true', help='Opt-in main-thread CPU-time diagnostic; needs a build with the native timing method')
    parser.add_argument('--render-timing', action='store_true', help='Request engine CPU/GPU render timers when supported')
    parser.add_argument('--render-thread-comparison', action='store_true', help='Keep CPU features identical; compare render-thread safe (legacy) with separate (optimized)')
    parser.add_argument('--world-mode', choices=['production', 'capacity', 'empty', 'segmented', 'native-sweep'], default='production', help='Compare an isolated source-only geometry prototype against production')
    parser.add_argument('--geometry-capacity', type=int, default=32768)
    parser.add_argument('--row-capacity', type=int, default=4096)
    parser.add_argument('--headless', action='store_true')
    parser.add_argument('--offscreen', action='store_true')
    parser.add_argument('--no-activate', action='store_true', help='Show a visible replay window without activating it or taking foreground focus')
    parser.add_argument('--native-dt', action='store_true')
    parser.add_argument('--simulation-fps', type=int, default=60, help='Fixed diagnostic simulation step; never used for native acceptance')
    parser.add_argument('--deterministic-nav', action='store_true', help='Replay-only fixed navigation/spawn work quotas; changes diagnostic workload, never acceptance')
    parser.add_argument('--production-defaults', action='store_true', help='Use runtime defaults instead of enabling diagnostic experiments; explicit feature and lane overrides still apply')
    parser.add_argument('--enable-feature', action='append', choices=sorted(ENABLES), default=[], help='Enable an optional feature on both sides before legacy comparison flags')
    parser.add_argument('--disable-feature', action='append', choices=sorted(ENABLES), default=[], help='Keep this experimental enable flag off on both sides of the comparison')
    parser.add_argument('--baseline-env', action='append', type=environment_assignment, default=[], metavar='RBPEW_NAME=VALUE', help='Repeatable literal environment override for the legacy lane, after comparison flags')
    parser.add_argument('--optimized-env', action='append', type=environment_assignment, default=[], metavar='RBPEW_NAME=VALUE', help='Repeatable literal environment override for the optimized lane, after comparison flags')
    return parser


def main():
    parser = create_parser()
    args = parser.parse_args()
    if args.baseline_executable and not args.executable:
        parser.error('--baseline-executable requires candidate --executable')
    executable_files = {}
    if args.executable:
        for mode, path in [('legacy', args.baseline_executable or args.executable), ('optimized', args.executable)]:
            path = path.resolve()
            if not path.is_file():parser.error('Missing executable: ' + str(path))
            executable_files[mode] = {'path': str(path), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), 'bytes': path.stat().st_size}
    if args.render_thread_comparison and (args.only or args.world_mode != 'production'):
        parser.error('Render-thread comparison cannot combine with --only or world prototypes')
    if not 1 <= args.simulation_fps <= 240:parser.error('simulation-fps must be 1..240')
    if args.world_mode != 'production' and (args.executable or args.terrain_kernels or args.only):
        parser.error('World prototypes require source execution and cannot combine with terrain-kernels or --only')
    if not args.tag.replace('-', '').isalnum():
        parser.error('Invalid tag')
    modes = args.order.split(',')
    if any(m not in ['legacy', 'optimized'] for m in modes):
        parser.error('Order must contain legacy/optimized')
    snapshot = args.snapshot.resolve()
    if not snapshot.is_file():
        parser.error('Missing snapshot')
    context = snapshot.parent.parent if snapshot.parent.name == 'stop-states' else snapshot.parent
    view = {}
    if (context / 'collected-logs').is_dir():
        rows, _ = read_rows(context)
        counted = [r for r in rows if r.get('counts') and 'zoom' in r['counts']]
        # An archived checkpoint uses the elapsed prefix, rather than a later
        # overwritten status file from the same continued battle.
        elapsed = float(snapshot.name.split('-')[0]) if snapshot.parent.name == 'stop-states' else 0
        if counted:
            closest = min(counted, key=lambda r: abs(r.get('run_elapsed', 0) - elapsed))
            view = {'zoom': closest['counts']['zoom']}
    folder = ROOT / 'artifacts' / args.tag
    folder.mkdir(exist_ok=False)
    source_manifest = sources() if not args.executable else None
    if source_manifest is not None:
        (folder / 'source-manifest.json').write_text(json.dumps(source_manifest, indent=2), encoding='utf-8')
    results = []
    feature_enables = feature_environment(args.production_defaults, args.enable_feature, args.disable_feature)
    lane_overrides = {'legacy': dict(args.baseline_env), 'optimized': dict(args.optimized_env)}
    baseline_flags = [args.only] if args.only else (LATER_FLAGS if args.baseline == 'candidate1' else FLAGS)
    if not args.only and args.baseline == 'current':
        baseline_flags = []
    if not args.only and args.baseline == 'candidate3':
        baseline_flags = ['RBPEW_LEGACY_VISUAL_SETTLING', 'RBPEW_LEGACY_SPATIAL_CELL_REUSE']
    if not args.only and args.baseline == 'candidate4':
        baseline_flags = ['RBPEW_LEGACY_HOSTILE_GEOMETRY_BATCH', 'RBPEW_LEGACY_HOSTILE_INSTANCING',
                          'RBPEW_LEGACY_TERRAIN_SURFACE_BATCH', 'RBPEW_LEGACY_POD_GEOMETRY_BATCH',
                          'RBPEW_LEGACY_RADAR_ICON_ATLAS', 'RBPEW_LEGACY_EMPTY_WEAPON_NECK']
    if not args.only and args.baseline == 'candidate5':
        baseline_flags = ['RBPEW_LEGACY_NECK_GEOMETRY_BATCH', 'RBPEW_LEGACY_POINTER_GEOMETRY_BATCH',
                          'RBPEW_LEGACY_REPAIR_TETHER_BATCH', 'RBPEW_LEGACY_ACTOR_FLIGHT_BATCH', 'RBPEW_LEGACY_RADAR_ICON_BATCH']
    if not args.only and args.baseline == 'candidate6':
        baseline_flags = ['RBPEW_LEGACY_ENEMY_CORE_FRAME', 'RBPEW_LEGACY_WALL_OVERLAP_MEMO']
    if not args.only and args.baseline == 'candidate7':
        baseline_flags = ['RBPEW_LEGACY_AI_COMPONENT_FRAME', 'RBPEW_LEGACY_SPATIAL_BUILD',
                          'RBPEW_LEGACY_NEAR_CONTACT_PROBE', 'RBPEW_LEGACY_ORBIT_OBSERVER_PRUNING']
    if not args.only and args.baseline == 'candidate8':
        baseline_flags = ['RBPEW_LEGACY_NATIVE_CAVE_SWEEP', 'RBPEW_LEGACY_WIDE_NEAR_CONTACT']
    if not args.only and args.baseline == 'candidate9':
        baseline_flags = ['RBPEW_LEGACY_NATIVE_CAVE_SWEEP', 'RBPEW_LEGACY_WIDE_NEAR_CONTACT', 'RBPEW_LEGACY_NATIVE_OVERLAP']
    if not args.only and args.baseline == 'candidate10':
        baseline_flags = ['RBPEW_LEGACY_ABSENT_KNOCKBACK', 'RBPEW_LEGACY_NATIVE_OVERLAP']
    if not args.only and args.baseline == 'candidate11':
        baseline_flags = ['RBPEW_LEGACY_ABSENT_KNOCKBACK', 'RBPEW_LEGACY_OUTLINE_ONLY_GEOMETRY']
    if not args.only and args.baseline == 'candidate12':
        baseline_flags = ['RBPEW_LEGACY_FAR_MOTION', 'RBPEW_LEGACY_SPATIAL_CELL_REUSE']
    if not args.only and args.baseline == 'candidate13':
        baseline_flags = ['RBPEW_LEGACY_FAR_MOTION', 'RBPEW_LEGACY_SPATIAL_CELL_REUSE', 'RBPEW_LEGACY_CONTACT_BOUNDS', 'RBPEW_LEGACY_SHARED_NAV_PATHS', 'RBPEW_LEGACY_WIDE_NEAR_CONTACT']
    if args.world_mode != 'production' or args.render_thread_comparison:
        baseline_flags = []
    for index, mode in enumerate(modes):
        case = folder / f'{index+1:02d}-{mode}'
        case.mkdir()
        env = isolated_environment(case)
        env.update(RBPEW_REPLAY_ROOT=case.as_posix(), RBPEW_BATTLE_SNAPSHOT=str(snapshot),
                   RBPEW_REPLAY_WARMUP=str(args.warmup), RBPEW_REPLAY_SAMPLES=str(args.samples),
                   RBPEW_RUNTIME_LOG='1', RBPEW_PROFILE='0' if args.performance_only else '1', RBPEW_REPLAY_VIEW=json.dumps(view))
        env['RBPEW_REPLAY_DETERMINISTIC_NAV'] = '1' if args.deterministic_nav else '0'
        env['RBPEW_REPLAY_CPU_CLOCK'] = '1' if args.cpu_clock else '0'
        env['RBPEW_REPLAY_INPUT_DIRECTION'] = args.input_direction
        if args.terrain_kernels:
            env['RBPEW_REPLAY_TERRAIN_KERNELS'] = '1'
        if args.render_timing:
            env['RBPEW_REPLAY_RENDER_TIMING'] = '1'
        env = configure_lane_environment(env, mode, feature_enables, baseline_flags, lane_overrides)
        if args.world_mode != 'production':
            env['RBPEW_REPLAY_WORLD_MODE'] = args.world_mode if mode == 'optimized' else 'production'
            env['RBPEW_GEOMETRY_CAPACITY'] = str(args.geometry_capacity)
            env['RBPEW_COLLISION_ROW_CAPACITY'] = str(args.row_capacity)
        relative = Path('Godot/app_userdata/Run Build Pew! — Centipede/centipede-save.json')
        source = context / 'original-save-copy.json'
        if not source.is_file():
            source = Path(os.environ['APPDATA']) / relative
        target = Path(env['APPDATA']) / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
        executable_file = executable_files.get(mode)
        if executable_file and hashlib.sha256(Path(executable_file['path']).read_bytes()).hexdigest() != executable_file['sha256']:
            raise RuntimeError('Executable changed before comparison lane: ' + mode)
        command = [executable_file['path']] if executable_file else [args.godot, '--path', str(ROOT)]
        command += ['--audio-driver', 'Dummy', '--log-file', str(case/'engine.log')]
        if args.headless:
            command += ['--headless']
        else:
            command += ['--windowed', '--resolution', '1440x900', '--position', '-10000,-10000' if args.offscreen else '80,50']
        if not args.native_dt:
            command += ['--fixed-fps', str(args.simulation_fps)]
        if args.render_thread_comparison:
            command += ['--render-thread', 'safe' if mode == 'legacy' else 'separate']
        command += ['--', '--battle-replay']
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = subprocess.SW_HIDE if args.headless or args.offscreen else (4 if args.no_activate else 5)
        try:
            with subprocess.Popen(command, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                  text=True, encoding='utf-8', errors='replace', startupinfo=startup) as child:
                try:
                    deadline = time.monotonic() + args.timeout_seconds
                    while True:
                        try:
                            stdout, stderr = child.communicate(timeout=min(5, max(.001, deadline - time.monotonic())))
                            break
                        except subprocess.TimeoutExpired:
                            engine_log = case / 'engine.log'
                            diagnostic = engine_log.read_text(encoding='utf-8', errors='replace') if engine_log.is_file() else ''
                            fatal_markers = ('SCRIPT ERROR:', 'ERROR: Failed to load script',
                                             'ERROR: Attempt to open script', 'ERROR: Failed loading resource:')
                            if any(marker in diagnostic for marker in fatal_markers):
                                child.kill()
                                stdout, stderr = child.communicate()
                                (case / 'stdout.log').write_text(stdout + stderr + diagnostic, encoding='utf-8')
                                raise RuntimeError(f'Replay script failure: {case}; {diagnostic[-2500:]}')
                            if time.monotonic() >= deadline:
                                raise
                except subprocess.TimeoutExpired:
                    child.kill(); child.communicate(); raise
                process_memory = process_memory_high_water(child)
                process = subprocess.CompletedProcess(command, child.returncode, stdout, stderr)
            output = process.stdout + process.stderr
        except subprocess.TimeoutExpired as error:
            output = ''.join(value.decode('utf-8', 'replace') if isinstance(value, bytes) else value or ''
                             for value in [error.stdout, error.stderr])
            (case/'stdout.log').write_text(output, encoding='utf-8')
            raise RuntimeError(f'Replay timeout: {case}; {output[-3000:]}') from error
        (case/'stdout.log').write_text(output, encoding='utf-8')
        path = case / 'replay-report.json'
        checked = re.sub(r'ERROR: Failed to read the root certificate store\.\r?\n\s+at: get_system_ca_certificates \(platform/windows/os_windows\.cpp:\d+\)\r?\n?', '', output)
        if process.returncode or 'ERROR:' in checked or not path.is_file():
            raise RuntimeError(f'Replay failed: {case}; {output[-4000:]}')
        report = json.loads(path.read_text(encoding='utf-8'))
        if not report['passed']:
            raise RuntimeError(f'Replay did not complete: {case}')
        if executable_file and hashlib.sha256(Path(executable_file['path']).read_bytes()).hexdigest() != executable_file['sha256']:
            raise RuntimeError('Executable changed during comparison lane: ' + mode)
        results.append({'mode': mode, 'report': report, 'command': command,
                        'environment_overrides': lane_overrides[mode], 'executable': executable_file, 'process_memory': process_memory,
                        'continuous_phase_profiling': env.get('RBPEW_PROFILE') == '1'})
        if source_manifest is not None and sources() != source_manifest:
            raise RuntimeError('Runtime sources changed during the comparison; do not use mixed-source timings')
        print(json.dumps({'mode': mode, 'frame': report['frame'], 'actors': report['counts']['actors'], 'parts': report['counts']['parts']}, ensure_ascii=False), flush=True)
    result = {'scope': 'Same snapshot and frame-indexed input, rebuilt derived caches, fixed simulation step unless native-dt requested. Diagnostic fixture, not real-clock thirty-minute acceptance.',
              'snapshot': str(snapshot), 'snapshot_sha256': hashlib.sha256(snapshot.read_bytes()).hexdigest(),
              'view': view, 'headless': args.headless, 'no_activate': args.no_activate, 'native_dt': args.native_dt, 'simulation_fps': args.simulation_fps, 'flags': FLAGS,
              'input_direction': args.input_direction,
              'only': args.only, 'baseline': args.baseline, 'baseline_flags': baseline_flags,
              'feature_enables': feature_enables, 'production_defaults': args.production_defaults,
              'executables': executable_files,
              'lane_environment_overrides': lane_overrides, 'timeout_seconds': args.timeout_seconds,
              'terrain_kernels': args.terrain_kernels, 'results': results}
    result['performance_only']=args.performance_only
    result['cpu_clock_requested']=args.cpu_clock
    result['deterministic_nav'] = args.deterministic_nav
    result['render_timing'] = args.render_timing
    result['render_thread_comparison'] = args.render_thread_comparison
    if args.render_thread_comparison:
        result['scope'] += ' Backend render-thread modes: safe versus separate; no legacy CPU feature flags are set.'
        result['render_thread_modes'] = {'legacy': 'safe', 'optimized': 'separate'}
    result['world_prototype'] = {'mode': args.world_mode, 'geometry_capacity': args.geometry_capacity, 'row_capacity': args.row_capacity}
    (folder/'comparison.json').write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')


if __name__ == '__main__':
    main()
