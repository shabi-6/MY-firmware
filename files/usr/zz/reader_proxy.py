#!/usr/bin/env python3
# 独立的 reader 反向代理：只监听 127.0.0.1 的 LPORT，先过 Basic Auth，再转发到 reader
# 与 /usr/zz/authproxy.py 完全独立，互不影响
import asyncio, base64, sys

CONF = "/usr/zz/reader_proxy.conf"

def load_conf():
    c = {"USER": "", "PASS": "", "READER": "127.0.0.1:8085", "LPORT": "8083"}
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
            writer.write(b'HTTP/1.1 401 Unauthorized\r\nWWW-Authenticate: Basic realm="xgp-reader"\r\nContent-Length: 0\r\nConnection: close\r\n\r\n')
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
    host, port = CONF_V["READER"].split(":")
    port = int(port)
    lport = int(CONF_V.get("LPORT", "8083"))
    while True:
        try:
            srv = await asyncio.start_server(
                lambda r, w, h=host, p=port: handle(r, w, h, p), "127.0.0.1", lport)
            break
        except Exception:
            await asyncio.sleep(2)
    await srv.serve_forever()

if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
