#!/usr/bin/env python3
# 隧道地址推送 + 活性看门狗 v2
import base64, hashlib, hmac, os, re, subprocess, time, urllib.request

def _read_secret(path):
    try:
        return open(path).read().strip()
    except Exception:
        return ""
# Personal ntfy topic/key are NOT baked in; create these files to enable push.
TOPIC = _read_secret("/root/.ntfy_topic")
KEY = _read_secret("/root/.ntfy_key")
STATE = "/tmp/tunnel_urls.txt"
PAIRS = [("cf-luci2", "LUCI"), ("cf-ttyd2", "TTYD")]
PAT = re.compile(r"https://[a-z0-9-]+\.trycloudflare\.com")


def logs(name):
    try:
        r = subprocess.run(["docker", "logs", "--since", "72h", name],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           text=True, timeout=25)
        return r.stdout or ""
    except Exception:
        return ""


def url_of(name):
    m = PAT.findall(logs(name))
    return m[-1] if m else ""


def alive(u):
    try:
        r = subprocess.run(["curl", "-s", "-o", "/dev/null", "-w", "%{http_code}",
                            "-m", "8", u], stdout=subprocess.PIPE,
                           text=True, timeout=15)
        return (r.stdout or "000").strip() != "000"
    except Exception:
        return False


def restart(name):
    try:
        subprocess.run(["docker", "restart", name], stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=60)
    except Exception:
        pass


def post(body):
    if not TOPIC:
        return
    try:
        req = urllib.request.Request("https://ntfy.sh/" + TOPIC, data=body.encode(),
                                     method="POST")
        urllib.request.urlopen(req, timeout=12).read()
    except Exception as e:
        try:
            with open("/tmp/tw_err.log", "a") as f:
                f.write("%d %r\n" % (int(time.time()), e))
        except Exception:
            pass


def main():
    try:
        if float(open("/proc/uptime").read().split()[0]) < 60:
            return
    except Exception:
        pass

    urls, healed = {}, []
    for name, tag in PAIRS:
        u = url_of(name)
        if not u:
            restart(name)
            healed.append(name)
            urls[tag] = ""
            continue
        if not alive(u):
            f = "/tmp/tw_fail_" + name
            n = (int(open(f).read() or 0) if os.path.exists(f) else 0) + 1
            open(f, "w").write(str(n))
            if n >= 2:
                restart(name)
                healed.append(name)
                open(f, "w").write("0")
            urls[tag] = ""
            continue
        open("/tmp/tw_fail_" + name, "w").write("0")
        urls[tag] = u

    payload = "TTYD=%s LUCI=%s TS=%d" % (urls.get("TTYD", ""), urls.get("LUCI", ""), int(time.time()))
    old = ""
    if os.path.exists(STATE):
        try:
            old = open(STATE).read().split("\n")[0]
        except Exception:
            old = ""
    changed = old.split(" TS=")[0] != payload.split(" TS=")[0]
    if not changed and not healed:
        return
    open(STATE, "w").write(payload + "\n")
    if not urls.get("TTYD") and not urls.get("LUCI"):
        return

    b64 = base64.urlsafe_b64encode(payload.encode()).decode()
    sig = hmac.new(KEY.encode(), payload.encode(), hashlib.sha256).hexdigest()
    stamp = time.strftime("%m-%d %H:%M")
    lines = ["%s" % stamp,
             "管理面板 %s" % (urls.get("LUCI") or "未获取"),
             "命令行 %s" % (urls.get("TTYD") or "未获取")]
    if healed:
        lines.append("已自动重启 %s" % "、".join(healed))
    lines.append("v1|%s|%s" % (b64, sig))
    lines.insert(0, "\U0001F517 " + ("隧道已重启" if healed else "隧道地址已变更"))
    post("\n".join(lines))


if __name__ == "__main__":
    main()
