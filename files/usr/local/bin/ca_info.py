#!/usr/bin/env python3
# 输出: 显示文本<TAB>聚合带宽(MHz)  例如 "2CC n78 200M\t200"
import asyncio, sys, re

def out(t, bw=0):
    sys.stdout.write("%s\t%d\n" % (t, bw))

async def q():
    import json, subprocess
    p = subprocess.run(['ubus','call','mt5700','at','{"cmd":"AT^HFREQINFO?"}'], capture_output=True, text=True, timeout=8)
    try:
        return json.loads(p.stdout).get('data') or ''
    except Exception:
        return ''

def main():
    try:
        r = asyncio.run(q())
    except Exception:
        out("未知", 0); return
    m = re.search(r'\^HFREQINFO:\s*([0-9,\-]+)', r)
    if not m:
        out("未知", 0); return
    f = [x for x in m.group(1).split(',') if x != '']
    if len(f) < 9:
        out("无服务", 0); return
    v = f[2:]
    n = len(v) // 7
    bws = [int(v[i*7+3]) for i in range(n)]
    tot = sum(bws) // 1000
    out("%dCC n%s %dM" % (n, v[0], tot), tot)

main()
