#!/usr/bin/env python3
# 极简带认证的反向隧道代理：外网请求必须先过 Basic Auth，再转发到本机服务
import asyncio, base64, sys

CONF = "/usr/zz/authproxy.conf"

def load_conf():
    c = {"USER": "", "PASS": "", "LUCI": "127.0.0.1:80", "TTYD": "192.168.1.1:7681"}
    for ln in open(CONF):
        ln = ln.strip()
        if "=" in ln and not ln.startswith("#"):
            k, v = ln.split("=", 1)
            c[k.strip()] = v.strip()
    return c

CONF_V = load_conf()
AUTH = base64.b64encode((CONF_V["USER"] + ":" + CONF_V["PASS"]).encode()).decode()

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
            writer.write(b'HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic realm="xgp"\r\nContent-Length: 0\r\nConnection: close\r\n\r\n')
            await writer.drain()
            return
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
    tasks = []
    for key, lport in (("LUCI", 8081), ("TTYD", 8082)):
        host, port = CONF_V[key].split(":")
        srv = await asyncio.start_server(
            lambda r, w, h=host, p=int(port): handle(r, w, h, p), "127.0.0.1", lport)
        tasks.append(srv)
    await asyncio.gather(*[s.serve_forever() for s in tasks])

if __name__ == "__main__":
    asyncio.run(main())
