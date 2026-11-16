"""Build exact combat-presentation kernels with the already cached native toolchain."""
import hashlib
import json
import os
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]
def main():
    api=ROOT/'artifacts/native-api-4.6.3'
    compiler=ROOT/'artifacts/native-toolchain/zig-x86_64-windows-0.15.2/zig.exe'
    source=ROOT/'native/combat_math/combat_math.c'
    data=json.loads((api/'extension_api.json').read_text(encoding='utf-8'))
    sizes=next(x['sizes'] for x in data['builtin_class_sizes'] if x['build_configuration']=='float_64')
    sizes={x['name']:x['size'] for x in sizes}
    assert next(x['hash'] for x in data['utility_functions'] if x['name']=='exp')==2140049587
    assert next(x['hash'] for x in next(c for c in data['builtin_classes'] if c['name']=='Dictionary')['methods'] if x['name']=='erase')==1776646889
    assert all(sizes[k]==v for k,v in {'Variant':24,'Vector2':8,'Color':16,'Transform2D':24,'RID':8,'Array':8,'PackedVector2Array':16,'PackedColorArray':16,'PackedFloat32Array':16,'PackedInt32Array':16,'PackedByteArray':16,'PackedFloat64Array':16}.items())
    for item in data['builtin_classes']:
        if item['name'] in ['Array','PackedVector2Array','PackedColorArray','PackedFloat32Array','PackedInt32Array']:
            hashes={x['name']:x['hash'] for x in item['methods']}
            assert hashes['size']==3173160232 and hashes['resize']==848867239
            if item['name']=='Array':assert hashes['append']==3316032543
        if item['name']=='Vector2':assert next(x['hash'] for x in item['methods'] if x['name']=='rotated')==2544004089
    expected={'CanvasItem':{'get_transform':3814499831},'Node2D':{'set_position':743155724,'set_rotation':373806689},'RenderingServer':{'skeleton_bone_set_transform_2d':736082694,'skeleton_set_base_transform_2d':1246044741,'canvas_item_attach_skeleton':395945892},'Image':{'get_data':2362200018,'set_data':2740482212,'get_width':3905245786,'get_height':3905245786,'get_format':3847873762}}
    expected['Geometry2D']={'is_point_in_polygon':738277916,'get_closest_point_to_segment':4172901909}
    expected['Node2D'].update(get_position=3341600327,get_rotation=1740695150)
    for item in data['classes']:
        if item['name'] in expected:
            hashes={x['name']:x['hash'] for x in item['methods']}
            assert all(hashes[key]==value for key,value in expected[item['name']].items())
    destination=ROOT/'native_runtime/combat_math';destination.mkdir(parents=True,exist_ok=True)
    (destination/'.gdignore').touch()
    output=destination/'combat_math.windows.x86_64.dll'
    cache=ROOT/'artifacts/native-toolchain/cache'
    env=os.environ|{'ZIG_GLOBAL_CACHE_DIR':str(cache/'global'),'ZIG_LOCAL_CACHE_DIR':str(cache/'local')}
    command=[str(compiler),'cc','-target','x86_64-windows-gnu','-std=c11','-shared','-O2','-ffp-contract=off','-fno-fast-math','-fno-math-errno','-Wall','-Wextra','-I',str(api),str(source),'-o',str(output)]
    run=subprocess.run(command,cwd=ROOT,env=env,capture_output=True,text=True,timeout=240)
    print(run.stdout+run.stderr,end='');run.check_returncode()
    (destination/'combat_math.gdextension').write_text('[configuration]\nentry_symbol="combat_math_library_init"\ncompatibility_minimum="4.6"\nreloadable=false\n\n[libraries]\nwindows.debug.x86_64="./combat_math.windows.x86_64.dll"\nwindows.release.x86_64="./combat_math.windows.x86_64.dll"\n',encoding='utf-8')
    report={'source':'native/combat_math/combat_math.c','source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'binary_sha256':hashlib.sha256(output.read_bytes()).hexdigest(),'compiler':'Zig 0.15.2 cached','strict_float':True,'godot_api':'4.6.3 standard precision','command':command}
    (destination/'build-provenance.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps({'built':str(output),'bytes':output.stat().st_size}))
if __name__=='__main__':main()
