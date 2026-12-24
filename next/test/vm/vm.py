#!/usr/bin/env python3
"""Drive the throwaway machine the way a person would: keyboard, mouse and screen only.

  vm.py DIR start            boot it (work happens on DIR/run.qcow2, a layer over debian.qcow2)
  vm.py DIR shot NAME        picture of the screen to DIR/NAME.png
                             HEADS=2 for both: a second screen. The system in it must be told, with
                             the kernel option video=Virtual-2:1280x800e; its picture is NAME-2.png
  vm.py DIR key ret|ctrl-a.. press keys        vm.py DIR type TEXT
  vm.py DIR move|click|rclick X Y   on a 1600x1000 screen; drag X Y X2 Y2 [NAME] takes a picture before letting go
  vm.py DIR sh COMMAND       run over SSH      vm.py DIR stop
"""
import json, os, socket, subprocess, sys, time
d, cmd, *a = sys.argv[1:]; d = os.path.abspath(d); sock = f'{d}/qmp'; PORT = '22422'
ARM = not os.path.exists(f'{d}/arch') or open(f'{d}/arch').read().strip() == 'arm64'   # what build.sh made
HEADS = int(os.environ.get('HEADS', '1'))
FW = os.environ.get('FIRMWARE', '/opt/homebrew/share/qemu')
def qmp(*cmds):
    s = socket.socket(socket.AF_UNIX); s.connect(os.path.relpath(sock)); f = s.makefile('rw'); f.readline()
    for c in ({'execute': 'qmp_capabilities'},) + cmds:
        if isinstance(c, float): time.sleep(c); continue
        f.write(json.dumps(c) + '\n'); f.flush()
        while True:
            r = json.loads(f.readline())
            if 'error' in r: sys.exit(r['error']['desc'])
            if 'return' in r: break
def keys(*names): return {'execute': 'send-key', 'arguments': {'keys': [{'type': 'qcode', 'data': n} for n in names], 'hold-time': 40}}
def move(x, y): return {'execute': 'input-send-event', 'arguments': {'events': [{'type': 'abs', 'data': {'axis': ax, 'value': int(v * 32767 / (m - 1))}} for ax, v, m in (('x', float(x), 1600), ('y', float(y), 1000))]}}
def button(down, which='left'): return {'execute': 'input-send-event', 'arguments': {'events': [{'type': 'btn', 'data': {'button': which, 'down': down}}]}}
NAMES = {' ': 'spc', '-': 'minus', '.': 'dot', '/': 'slash', '\n': 'ret'}
if cmd == 'start':
    if not os.path.exists(f'{d}/run.qcow2'): subprocess.check_call(['qemu-img', 'create', '-q', '-f', 'qcow2', '-b', 'debian.qcow2', '-F', 'qcow2', 'run.qcow2'], cwd=d)
    if not os.path.exists(f'{d}/vars.fd'): open(f'{d}/vars.fd', 'wb').write(open(f'{FW}/edk2-{"arm" if ARM else "i386"}-vars.fd', 'rb').read())
    machine = ['qemu-system-aarch64', '-M', 'virt', '-accel', 'hvf', '-cpu', 'host'] if ARM else ['qemu-system-x86_64', '-M', 'q35', '-accel', 'tcg,thread=multi', '-cpu', 'max', '-vga', 'none']   # emulated, so slow
    p = subprocess.Popen(machine + ['-smp', '4' if ARM else '8', '-m', '4096',
        '-drive', f'if=pflash,format=raw,readonly=on,file={FW}/edk2-{"aarch64" if ARM else "x86_64"}-code.fd', '-drive', f'if=pflash,format=raw,file={d}/vars.fd',
        '-drive', f'file={d}/run.qcow2,if=virtio,format=qcow2', '-device', f'virtio-gpu-pci,id=gpu,xres=1600,yres=1000,max_outputs={HEADS}',
        '-device', 'qemu-xhci', '-device', 'usb-kbd', '-device', 'usb-tablet', '-netdev', f'user,id=n,hostfwd=tcp:127.0.0.1:{PORT}-:22',
        '-device', 'virtio-net-pci,netdev=n' if ARM else 'e1000e,netdev=n,romfile=',   # one the firmware cannot use, or it tries to boot from the network
       
        '-display', 'none', '-serial', f'file:{d}/serial.log', '-qmp', 'unix:qmp,server=on,wait=off'], cwd=d, stdout=open(f'{d}/qemu.log', 'w'), stderr=subprocess.STDOUT, start_new_session=True)
    open(f'{d}/pid', 'w').write(str(p.pid))
elif cmd == 'shot': qmp(*[{'execute': 'screendump', 'arguments': {'filename': f'{d}/{a[0]}{"" if h == 0 else f"-{h + 1}"}.png', 'format': 'png', 'device': 'gpu', 'head': h}} for h in range(HEADS)])
elif cmd == 'key': qmp(*[x for k in a for x in (keys(*k.split('-')), .12)])
elif cmd == 'type': qmp(*[x for c in a[0] for x in (keys(*(['shift', c.lower()] if c.isupper() else [NAMES.get(c, c)])), .09)])
elif cmd == 'move': qmp(move(*a))
elif cmd == 'drag':
    x, y, x2, y2 = map(float, a[:4]); steps = [s for i in range(1, 21) for s in (move(x + (x2 - x) * i / 20, y + (y2 - y) * i / 20), .05)]
    qmp(move(x, y), .2, button(True), .15, *[s for i in range(1, 7) for s in (move(x + i * 4, y + i * 3), .06)], .5, *steps, .4,
        *([{'execute': 'screendump', 'arguments': {'filename': f'{d}/{a[4]}.png', 'format': 'png', 'device': 'gpu', 'head': 0}}] if a[4:] else []), button(False))
elif cmd == 'click': qmp(move(*a), .15, button(True), .08, button(False))
elif cmd == 'rclick': qmp(move(*a), .15, button(True, 'right'), .08, button(False, 'right'))
elif cmd == 'sh': sys.exit(subprocess.call(['ssh', '-q', '-i', f'{d}/key', '-p', PORT, '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=/dev/null', '-o', 'ConnectTimeout=5', 'tenshi@127.0.0.1', a[0]]))
elif cmd == 'stop': qmp({'execute': 'system_powerdown'})
