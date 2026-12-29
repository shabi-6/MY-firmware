import socket, struct, time, sys, statistics

ip = sys.argv[1]
n = int(sys.argv[2]) if len(sys.argv) > 2 else 40
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_ICMP)
s.settimeout(1.5)
ts = []
lost = 0

for i in range(n):
    pkt = struct.pack("!BBHHH", 8, 0, 0, i, 0) + b"x" * 16
    t0 = time.perf_counter()
    try:
        s.sendto(pkt, (ip, 0))
        while True:
            d = s.recv(2048)
            if isinstance(d, tuple):
                d = d[0]
            if d and d[0] == 0:
                ts.append((time.perf_counter() - t0) * 1000.0)
                break
    except (socket.timeout, OSError):
        lost += 1
    time.sleep(0.4)

if not ts:
    print(ip + " ALL_TIMEOUT lost=" + str(lost))
    sys.exit()

ts.sort()
m = len(ts)
q = lambda x: ts[min(m - 1, int(m * x))]
print("%s n=%d lost=%d min=%.1f p50=%.1f p90=%.1f p99=%.1f avg=%.1f max=%.1f" % (
    ip, m, lost, ts[0], q(.5), q(.9), q(.99), statistics.mean(ts), ts[-1]))
