#!/usr/bin/env python3
# 通用 Basic Auth 网关：监听 127.0.0.1:LPORT，校验 Basic 后原样转发到 TARGET
# 用法: python3 basic_gw.py /usr/zz/gw_luci.conf
import asyncio, base64, sys

CONF = sys.argv[1] if len(sys.argv) > 1 else "/usr/zz/basic_gw.conf"


def load_conf():
    c = {"USER": "", "PASS": "", "TARGET": "127.0.0.1:80", "LPORT": "8081", "REALM": "xgp", "FORCE_HOST": ""}
    for ln in open(CONF):
        ln = ln.strip()
        if "=" in ln and not ln.startswith("#"):
            k, v = ln.split("=", 1)
            c[k.strip()] = v.strip()
    return c


CONF_V = load_conf()
AUTH = base64.b64encode((CONF_V["USER"] + ":" + CONF_V["PASS"]).encode()).decode()
REALM = CONF_V.get("REALM", "xgp")
TARGET = CONF_V["TARGET"]
LPORT = int(CONF_V.get("LPORT", "8081"))
FORCE_HOST = CONF_V.get("FORCE_HOST", "").strip()


async def handle(reader, writer, host, port):
    try:
        head = b""
        while b"\r\n\r\n" not in head:
            chunk = await asyncio.wait_for(reader.read(4096), 15)
            if not chunk:
                return
            head += chunk
            if len(head) > 16384:
                break
        ok = False
        for line in head.decode("latin1").split("\r\n"):
            if line.lower().startswith("authorization: basic "):
                try:
                    if line.split(" ", 2)[2].strip() == AUTH:
                        ok = True
                except Exception:
                    pass
        if not ok:
            writer.write(
                ('HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic realm="%s"\r\n'
                 'Content-Length: 0\r\nConnection: close\r\n\r\n' % REALM).encode()
            )
            await writer.drain()
            return
        if FORCE_HOST:
            lines = head.split(b"\r\n")
            origin = "http://" + FORCE_HOST
            for i, ln in enumerate(lines):
                low = ln.lower()
                if low.startswith(b"host:"):
                    lines[i] = ("Host: " + FORCE_HOST).encode()
                elif low.startswith(b"origin:"):
                    lines[i] = ("Origin: " + origin).encode()
                elif low.startswith(b"referer:"):
                    raw = ln.split(b":", 1)[1].strip().decode("latin1")
                    path = "/" + raw.split("://", 1)[-1].split("/", 1)[-1] if "://" in raw else raw
                    if "://" in raw:
                        rest = raw.split("://", 1)[1]
                        path = "/" + rest.split("/", 1)[1] if "/" in rest else "/"
                    else:
                        path = raw
                    lines[i] = ("Referer: " + origin + path).encode()
            head = b"\r\n".join(lines)
        r2, w2 = await asyncio.open_connection(host, port)
        w2.write(head)
        await w2.drain()

        async def pump(src, dst):
            try:
                while True:
                    d = await src.read(4096)
                    if not d:
                        break
                    dst.write(d)
                    await dst.drain()
            except Exception:
                pass
            try:
                dst.close()
            except Exception:
                pass

        await asyncio.gather(pump(reader, w2), pump(r2, writer), return_exceptions=True)
    except Exception:
        pass
    finally:
        try:
            writer.close()
        except Exception:
            pass


async def main():
    host, port = TARGET.split(":")
    port = int(port)
    while True:
        try:
            srv = await asyncio.start_server(
                lambda r, w, h=host, p=port: handle(r, w, h, p), "127.0.0.1", LPORT)
            break
        except Exception:
            await asyncio.sleep(2)
    await srv.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
