"""Weather from Open-Meteo (free, no account). Off until you name a city:
`hotcoffee set weather.city Istanbul`. Only the city name, and then its
latitude and longitude, are sent; nothing else about you."""
import json
import time
import urllib.parse
import urllib.request

AGENT = {"User-Agent": "hotcoffee-weather/1.0"}

# WMO weather codes -> (words, Nerd Font glyph by day, by night)
CODES = {
    0: ("Clear", "", ""), 1: ("Mostly clear", "", ""), 2: ("Partly cloudy", "", ""),
    3: ("Cloudy", "", ""), 45: ("Fog", "", ""), 48: ("Icy fog", "", ""),
    51: ("Light drizzle", "", ""), 53: ("Drizzle", "", ""), 55: ("Heavy drizzle", "", ""),
    56: ("Freezing drizzle", "", ""), 57: ("Freezing drizzle", "", ""),
    61: ("Light rain", "", ""), 63: ("Rain", "", ""), 65: ("Heavy rain", "", ""),
    66: ("Freezing rain", "", ""), 67: ("Freezing rain", "", ""),
    71: ("Light snow", "", ""), 73: ("Snow", "", ""), 75: ("Heavy snow", "", ""),
    77: ("Snow grains", "", ""), 80: ("Showers", "", ""), 81: ("Showers", "", ""),
    82: ("Heavy showers", "", ""), 85: ("Snow showers", "", ""), 86: ("Snow showers", "", ""),
    95: ("Thunderstorm", "", ""), 96: ("Thunderstorm, hail", "", ""), 99: ("Thunderstorm, hail", "", ""),
}


def get_json(url, opener=None):
    request = urllib.request.Request(url, headers=AGENT)
    with (opener or urllib.request.urlopen)(request, timeout=15) as response:
        return json.loads(response.read().decode())


def place(city, fetch=get_json):
    data = fetch("https://geocoding-api.open-meteo.com/v1/search?" +
                 urllib.parse.urlencode({"name": city, "count": 1, "format": "json"}))
    hits = data.get("results") or []
    if not hits:
        raise LookupError("No place called %s" % city)
    h = hits[0]
    return {"name": h["name"], "country": h.get("country", ""), "lat": h["latitude"], "lon": h["longitude"]}


def forecast(where, units="celsius", fetch=get_json):
    query = {"latitude": where["lat"], "longitude": where["lon"], "timezone": "auto", "forecast_days": 1,
             "current": "temperature_2m,apparent_temperature,weather_code,is_day",
             "daily": "temperature_2m_max,temperature_2m_min,precipitation_probability_max"}
    if units == "fahrenheit":
        query["temperature_unit"] = "fahrenheit"
    return summary(fetch("https://api.open-meteo.com/v1/forecast?" + urllib.parse.urlencode(query)), where, units)


def summary(data, where, units):
    cur, day = data.get("current", {}), data.get("daily", {})
    code = int(cur.get("weather_code", 0))
    words, sun, moon = CODES.get(code, ("", "", ""))
    first = lambda key: (day.get(key) or [None])[0]
    return {
        "ok": True, "place": where["name"], "updated": int(time.time()),
        "temp": round(cur.get("temperature_2m", 0)), "feels": round(cur.get("apparent_temperature", 0)),
        "high": round(first("temperature_2m_max") or 0), "low": round(first("temperature_2m_min") or 0),
        "rain": first("precipitation_probability_max") or 0,
        "words": words, "glyph": sun if cur.get("is_day", 1) else moon,
        "unit": "°F" if units == "fahrenheit" else "°C",
    }


def refresh(state_dir, settings, fetch=get_json):
    """Write weather.json; keep the place in it so the city is looked up once."""
    cfg = settings.get("weather") or {}
    city = (cfg.get("city") or "").strip()
    out = state_dir / "weather.json"
    if not city:
        out.write_text(json.dumps({"ok": False, "off": True}) + "\n")
        return None
    try:
        old = json.loads(out.read_text())
    except (OSError, ValueError):
        old = {}
    where = old.get("where") if old.get("city") == city else None
    try:
        where = where or place(city, fetch)
        data = forecast(where, cfg.get("units", "celsius"), fetch)
    except (OSError, ValueError, LookupError, KeyError) as e:
        data = dict(old, ok=bool(old.get("temp") is not None and old.get("ok")), error=str(e) or "No answer")
        out.write_text(json.dumps(data) + "\n")
        return data
    data.update(city=city, where=where)
    out.write_text(json.dumps(data, ensure_ascii=False) + "\n")
    return data
