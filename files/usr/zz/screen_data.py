#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# 为小屏提供数据：在线客户端 / 蜂窝信号。输出简单 KEY=VALUE 文本，C 端逐行解析。
import json, subprocess, os, sys, time, fcntl

OUT = "/tmp/screen_data.txt"

def run(cmd):
    try:
        r = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=8)
        return r.stdout
    except Exception:
        return ""

def modem_fields():
    out = {}
    try:
        txt = run("/usr/local/bin/modem_info.sh")
        d = json.loads(txt)
        m = {"RSRP": "RSRP", "SINR": "SINR",
             "RSRQ": "RSRQ", "network_type": "network_mode"}
        for item in d.get("info", []):
            k = str(item.get("key", ""))
            v = str(item.get("value", "")).strip()
            if k in m and v and v != "N/A":
                out[m[k]] = v
    except Exception:
        pass
    return out

def ca_summary():
    """载波数 / 带宽：优先用 ca_info.py，失败则留空。"""
    txt = run("/usr/bin/python3 /usr/local/bin/ca_info.py 2>/dev/null")
    txt = txt.strip()
    if not txt:
        return "", ""
    parts = txt.split()
    cc = parts[0] if parts else ""
    bw = ""
    for p in parts:
        if p.isdigit():
            bw = p
    return cc, bw

def clients():
    leases = {}
    try:
        with open("/tmp/dhcp.leases") as f:
            for line in f:
                p = line.split()
                if len(p) >= 4:
                    ip, mac, name = p[2], p[1], p[3]
                    leases[mac.lower()] = (name if name != "*" else "", ip)
    except Exception:
        pass
    online = set()
    try:
        with open("/proc/net/arp") as f:
            next(f)
            for line in f:
                p = line.split()
                if len(p) >= 4 and p[2] == "0x2":
                    online.add(p[3].lower())
    except Exception:
        pass
    rows = []
    for mac, (name, ip) in leases.items():
        if mac in online:
            rows.append((ip, name or "设备"))
    rows.sort(key=lambda x: tuple(int(n) for n in x[0].split(".")))
    return rows

def cpu_temp():
    try:
        return "%d" % (int(open("/sys/class/thermal/thermal_zone0/temp").read().strip()) // 1000)
    except Exception:
        return ""
def main():
    _lock = open('/tmp/screen_data.lock', 'w')
    try:
        fcntl.flock(_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return
    fields = modem_fields()
    cc, bw = ca_summary()
    rows = clients()
    lines = []
    lines.append("N=%d" % len(rows))
    for i, (ip, name) in enumerate(rows[:7]):
        name = name.replace("|", "/")[:18]
        lines.append("D%d=%s|%s" % (i, name, ip))
    lines.append("RSRP=%s" % fields.get("RSRP", ""))
    lines.append("RSRQ=%s" % fields.get("RSRQ", ""))
    lines.append("SINR=%s" % fields.get("SINR", ""))
    lines.append("CA=%s" % cc)
    lines.append("BW=%s" % bw)
    lines.append("MODE=%s" % fields.get("network_mode", ""))
    lines.append("TEMP=%s" % cpu_temp())
    lines.append("PCI=%s" % fields.get("Physical Cell ID", ""))
    lines.append("TS=%d" % int(time.time()))
    tmp = OUT + ".tmp"
    with open(tmp, "w") as f:
        f.write("\n".join(lines) + "\n")
    os.replace(tmp, OUT)

if __name__ == "__main__":
    main()
