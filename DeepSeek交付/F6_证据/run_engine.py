import json, re, subprocess, sys, time
from pathlib import Path
root = Path('D:/sgs_Project')
name, script, *args = sys.argv[1:]
startup = subprocess.STARTUPINFO()
startup.lpDesktop = r'winsta0\default'
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
command = [str(root / '.tools/godot/Godot_v4.7.2-stable_win64_console.exe'), '--headless', '--path', str(root), '--script', script, '--', *args]
t = time.perf_counter()
with (root / f'.local/F6/{name}_stdout.txt').open('wb') as stdout, (root / f'.local/F6/{name}_stderr.txt').open('wb') as stderr:
    p = subprocess.Popen(command, cwd=root, stdout=stdout, stderr=stderr, startupinfo=startup)
    try:
        p.wait(timeout=1200)
    except subprocess.TimeoutExpired:
        p.kill()
        p.wait()
        print('TIMEOUT; not a passing run', flush=True)
        raise
def decode(raw):
    try: return raw.decode('utf-8')
    except UnicodeDecodeError: return raw.decode('gb18030', errors='replace')
out = decode((root / f'.local/F6/{name}_stdout.txt').read_bytes())
err = decode((root / f'.local/F6/{name}_stderr.txt').read_bytes())
errors = re.findall(r'SCRIPT ERROR|Parse Error|Compile Error', out + err)
result = {'command': command, 'desktop': startup.lpDesktop, 'elapsed_seconds': time.perf_counter()-t, 'exit': p.returncode, 'script_errors':len(errors)}
(root / f'.local/F6/{name}_execution.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
print(json.dumps(result), flush=True)
print(out[-2200:], flush=True)
if err: print(err[-2200:], flush=True)
sys.exit(1 if p.returncode or errors else 0)
