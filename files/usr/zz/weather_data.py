#!/usr/bin/env python3
# 天气数据采集：IPv4 自动定位（ipinfo）→ Open-Meteo → /tmp/weather.txt
import json, os, sys, time, socket, urllib.request, fcntl

CONF = "/usr/zz/weather.conf"
OUT = "/tmp/weather.txt"

# 固定兜底坐标（配置里可覆盖）
LAT, LON = 0, 0  # 0=未固定坐标，用IP自动定位；可在 /usr/zz/weather.conf 填 LAT/LON/CITY
CITY_FIXED = "本地"

# ipinfo 返回的英文/拼音地名 → 中文区名（深圳及周边常漂到的城市）
NAME_CN = {
    "Bao'an": "宝安", "Baoan": "宝安", "Tantou": "宝安", "Songgang": "宝安", "Fuyong": "宝安", "Xixiang": "宝安", "Nanshan": "南山", "Futian": "福田",
    "Luohu": "罗湖", "Longgang": "龙岗", "Longhua": "龙华", "Yantian": "盐田",
    "Pingshan": "坪山", "Guangming": "光明", "Dapeng": "大鹏",
    "Shenzhen": "深圳", "Dongguan": "东莞", "Guangzhou": "广州",
    "Huizhou": "惠州", "Zhuhai": "珠海", "Foshan": "佛山", "Hong Kong": "香港",
}

WMO = [
    (0, "晴"), (1, "少云"), (2, "多云"), (3, "阴"),
    (45, "雾"), (48, "雾凇"), (51, "毛毛雨"), (53, "毛毛雨"), (55, "毛毛雨"),
    (56, "冻毛毛雨"), (57, "冻毛毛雨"), (61, "小雨"), (63, "中雨"), (65, "大雨"),
    (66, "冻雨"), (67, "冻雨"), (71, "小雪"), (73, "中雪"), (75, "大雪"),
    (77, "米雪"), (80, "阵雨"), (81, "阵雨"), (82, "强阵雨"),
    (85, "阵雪"), (86, "强阵雪"), (95, "雷阵雨"), (96, "雷暴冰雹"), (99, "雷暴冰雹"),
]


def cond_cn(code):
    best = "阴"
    for c, t in WMO:
        if code >= c:
            best = t
    return best


def get(lat, lon, city_fixed):
    url = ("https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f"
           "&current=temperature_2m,relative_humidity_2m,weather_code,precipitation"
           "&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max"
           "&timezone=Asia%%2FShanghai&forecast_days=1" % (lat, lon))
    req = urllib.request.Request(url, headers={"User-Agent": "xgp-weather/1.0"})
    d = json.load(urllib.request.urlopen(req, timeout=12))
    cur = d["current"]
    daily = d["daily"]
    t = int(round(cur["temperature_2m"]))
    hum = int(round(cur["relative_humidity_2m"]))
    pop = daily["precipitation_probability_max"][0]
    pop = int(pop) if pop is not None else 0
    tmax = int(round(daily["temperature_2m_max"][0]))
    tmin = int(round(daily["temperature_2m_min"][0]))
    cond = cond_cn(int(cur["weather_code"]))
    rain_now = float(cur.get("precipitation") or 0) > 0
    if rain_now and pop < 40:
        pop = 55                      # 正在下就先按"可能下雨"提示
    # 建议文案（纯本地规则，两段短句，避开字体缺失字符）
    if pop >= 70:
        tip = "有雨 记得带伞"
    elif pop >= 40:
        tip = "下雨 备把伞"
    elif t >= 30:
        tip = "高温 注意防暑"
    elif t <= 10:
        tip = "偏冷 记得加衣"
    elif hum >= 85:
        tip = "潮湿 注意通风"
    else:
        tip = "出门天气不错"
    if pop < 70 and tmax - tmin >= 9:
        tip += " 昼夜温差大"
    return dict(city=city_fixed, temp=t, hum=hum, pop=pop, cond=cond, tips=tip)


def locate():
    """返回 (lat, lon, 显示名)。IPv4 定位失败或明显跑偏时回退固定坐标。"""
    try:
        req = urllib.request.Request("https://ipinfo.io/json",
                                     headers={"User-Agent": "xgp-weather/1.0"})
        d = json.load(urllib.request.urlopen(req, timeout=10))
        loc = d.get("loc", "")
        if "," not in loc:
            raise ValueError("no loc")
        lat, lon = [float(x) for x in loc.split(",")]
        city = d.get("city", "") or ""
        name = NAME_CN.get(city) or NAME_CN.get(city.replace(" ", "")) or ""
        # 防跑偏：离固定坐标超过 200 km 视为库出错，沿用固定坐标
        if LAT and (abs(lat - LAT) > 1.8 or abs(lon - LON) > 1.8):
            return LAT, LON, CITY_FIXED
        return lat, lon, (name or CITY_FIXED)
    except Exception:
        return LAT, LON, CITY_FIXED


def main():
    _lock = open('/tmp/weather.lock', 'w')
    try:
        fcntl.flock(_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return
    global LAT, LON, CITY_FIXED
    try:
        for ln in open(CONF):
            ln = ln.strip()
            if not ln or ln.startswith("#") or "=" not in ln:
                continue
            k, v = ln.split("=", 1)
            if k.strip() == "LAT":
                LAT = float(v)
            elif k.strip() == "LON":
                LON = float(v)
            elif k.strip() == "CITY":
                CITY_FIXED = v.strip()
    except FileNotFoundError:
        pass

    try:
        lat, lon, name = locate()
        r = get(lat, lon, name)
    except Exception as e:
        sys.stderr.write("weather fetch failed: %s\n" % e)
        sys.exit(1)

    r["ts"] = int(time.time())
    tmp = OUT + ".new"
    with open(tmp, "w") as f:
        for k in ("city", "temp", "hum", "pop", "cond", "tips", "ts"):
            f.write("W_%s=%s\n" % (k.upper(), r[k]))
    os.rename(tmp, OUT)


if __name__ == "__main__":
    main()
