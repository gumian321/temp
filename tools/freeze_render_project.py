"""Freeze an independently testable project while other chats edit the checkout."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--tag', required=True)
    args = parser.parse_args()
    if not args.tag.replace('-', '').isalnum():
        parser.error('Use a unique alphanumeric/hyphen tag')
    files = [ROOT / name for name in ['project.godot', 'main.tscn', 'expedition.tscn', 'export_presets.cfg']]
    for name in ['scripts', 'shaders', 'data', 'assets', 'native_runtime', 'tools', 'tests']:
        files += [p for p in (ROOT / name).rglob('*') if p.is_file() and '__pycache__' not in p.parts]
    before = {p.relative_to(ROOT).as_posix(): digest(p) for p in files}
    target = ROOT / 'artifacts' / args.tag
    target.mkdir(exist_ok=False)
    for p in files:
        out = target / p.relative_to(ROOT)
        out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(p, out)
    # Imported bitmap/font binaries avoid re-importing the live project's art.
    imported = ROOT / '.godot/imported'
    if imported.exists():
        shutil.copytree(imported, target / '.godot/imported')
    for name in ['global_script_class_cache.cfg', 'uid_cache.bin']:
        p = ROOT / '.godot' / name
        if p.is_file():
            shutil.copy2(p, target / '.godot' / name)
    templates = ROOT / 'artifacts/windows-build/templates'
    if templates.is_dir():
        shutil.copytree(templates, target / 'artifacts/windows-build/templates')
    after = {p.relative_to(ROOT).as_posix(): digest(p) for p in files}
    copied = {name: digest(target / name) for name in before}
    if before != after or before != copied:
        raise RuntimeError('Source changed during copy; retain this snapshot for diagnosis but do not test it')
    lab = json.loads((ROOT / 'tools/performance_lab_fixtures.json').read_text(encoding='utf-8'))
    for item in lab['fixtures']:
        p = ROOT / item['path']
        out = target / item['path']
        out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(p, out)
    (target / 'artifacts/.gdignore').touch()
    (target / 'frozen-inputs.json').write_text(json.dumps({'original_root': str(ROOT), 'files': before}, indent=2), encoding='utf-8')
    print(json.dumps({'root': str(target), 'files_verified': len(before)}), flush=True)


if __name__ == '__main__':
    main()
