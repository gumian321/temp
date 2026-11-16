"""Run independent normal-rule skill routes in isolated Godot processes."""
import argparse
from concurrent.futures import ThreadPoolExecutor,as_completed
import json
import os
from pathlib import Path
import subprocess
import shutil
import sys
from build_deep_candidate import sources

ROOT=Path(__file__).resolve().parents[1]
ROUTES=['shotgun','flak','sniper','emp','flame','rocket','nuke','sonic','blackhole','mine','mine_spawner','drone_bay','toxin','boneblade','parasite']
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--routes',nargs='+',choices=ROUTES,default=ROUTES)
    parser.add_argument('--phase',required=True)
    parser.add_argument('--workers',type=int,default=3,choices=[1,2,3])
    parser.add_argument('--seed',type=int,default=20261107)
    parser.add_argument('--discover-before',type=float,default=0,help='Optional scenario sampling: end an attempt early when the route has not appeared by this game time; successful attempts still run all 600 seconds')
    parser.add_argument('--godot',default='D:/godot/Godot_v4.6.3-stable_win64.exe')
    args=parser.parse_args()
    if not 0<=args.discover_before<600:parser.error('--discover-before must be between zero and 600')
    if not args.phase.replace('-','').isalnum():parser.error('Invalid phase')
    target=ROOT/'artifacts/skills15-20261107'/args.phase
    target.mkdir(parents=True,exist_ok=True)
    task=target.parent
    if not (task/'profile-ready.json').is_file():
        original=Path(os.environ['APPDATA'])/'Godot/app_userdata/Run Build Pew! — Centipede/centipede-save.json'
        shutil.copy2(original,task/'profile-original.json')
        subprocess.run([sys.executable,str(ROOT/'tools/run_checks.py'),'skill_growth_profile','--godot',args.godot,'--artifact-dir','skills15-20261107','--report','profile-check.json'],cwd=ROOT,check=True)
    initial_sources=sources()
    if not (task/'source-before.json').is_file():(task/'source-before.json').write_text(json.dumps(initial_sources,indent=2),encoding='utf-8')
    (target/'source-start.json').write_text(json.dumps(initial_sources,indent=2),encoding='utf-8')
    def run(route):
        environment=os.environ|{'RBPEW_GROWTH_ROUTE':route,'RBPEW_GROWTH_PROFILE':'res://artifacts/skills15-20261107/profile-ready.json','RBPEW_GROWTH_OUTPUT':'res://'+target.relative_to(ROOT).as_posix(),'RBPEW_GROWTH_GAME_SEED':str(args.seed+ROUTES.index(route)*7919),'RBPEW_PILOT_AUTO_PAUSE':'0'}
        environment['RBPEW_GROWTH_DISCOVERY_BEFORE']=str(args.discover_before)
        command=[sys.executable,str(ROOT/'tools/run_checks.py'),'skill_growth_run','--godot',args.godot,'--timeout','1500','--artifact-dir',target.relative_to(ROOT/'artifacts').as_posix(),'--artifact-tag',route,'--report',route+'-check.json']
        process=subprocess.run(command,cwd=ROOT,env=environment,capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=1560)
        (target/(route+'-launcher.log')).write_text(process.stdout+process.stderr,encoding='utf-8')
        record={'route':route,'exit_code':process.returncode,'passed':process.returncode==0,'seed':int(environment['RBPEW_GROWTH_GAME_SEED'])}
        result=target/(route+'-run.json')
        if result.is_file():
            payload=json.loads(result.read_text(encoding='utf-8'));record.update({k:payload.get(k) for k in ['elapsed','ending_tier','milestones_seconds','observed_route_damage_samples','observed_tier4_damage_samples','sources_changed']})
        print(json.dumps(record),flush=True)
        return record
    results=[]
    with ThreadPoolExecutor(max_workers=args.workers) as executor:
        for future in as_completed([executor.submit(run,route) for route in args.routes]):results.append(future.result())
    changed=sources()!=initial_sources
    report={'passed':not changed and all(r['passed'] for r in results),'sources_changed':changed,'routes':results,'scope':'Default starter body; copied progression with normal paid research; normal enemies/economy/damage, fixed 1/60 ticks and declared RNG seeds. Headless compressed wall time, not real-time visual/FPS evidence.'}
    (target/'matrix.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    return 0 if report['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
