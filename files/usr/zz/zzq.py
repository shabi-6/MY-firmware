#!/usr/bin/env python3
import socket, struct, sys, time, random

def query(host, port, qtype=1, timeout=4):
    tid = random.randint(0, 65535)
    q = struct.pack('>HHHHHH', tid, 0x0100, 1, 0, 0, 0)
    for part in host.split('.'):
        q += bytes([len(part)]) + part.encode()
    q += b'\x00' + struct.pack('>HH', qtype, 1)
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(timeout)
    t0 = time.time()
    try:
        s.sendto(q, ('127.0.0.1', port))
        d, _ = s.recvfrom(2048)
        ms = int((time.time() - t0) * 1000)
        rcode = d[3] & 0xF
        an = struct.unpack('>H', d[6:8])[0]
        ip = ''
        i = 12
        while d[i] != 0:
            i += d[i] + 1
        i += 5
        for _ in range(an):
            if i + 10 > len(d):
                break
            if d[i] & 0xC0 == 0xC0:
                i += 2
            else:
                while d[i] != 0:
                    i += d[i] + 1
                i += 1
            typ, cls, ttl, rdl = struct.unpack('>HHIH', d[i:i + 10])
            i += 10
            if typ == 1 and rdl == 4:
                ip = socket.inet_ntoa(d[i:i + 4])
            i += rdl
        return ms, rcode, an, ip
    except socket.timeout:
        return -1, -3, 0, 'timeout'
    except Exception as e:
        return -1, -4, 0, str(e)[:18]
    finally:
        s.close()

if __name__ == '__main__':
    hosts = sys.argv[1].split(',')
    port = int(sys.argv[2]) if len(sys.argv) > 2 else 53
    cnt = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    for h in hosts:
        h = h.strip()
        if not h:
            continue
        ok = 0
        tot = 0
        for _ in range(cnt):
            ms, rc, an, ip = query(h, port)
            tot += ms if ms > 0 else 0
            if rc == 0:
                ok += 1
            if cnt == 1:
                print("%-34s %5dms rc=%d an=%d %s" % (h, ms, rc, an, ip))
        if cnt > 1:
            print("%-34s ok=%d/%d avg=%dms" % (h, ok, cnt, tot // max(ok, 1)))
