import Foundation

let WEATHER_TEXT: [Int: (String, String)] = [
    0: ("晴", "☀️"),
    1: ("晴间多云", "🌤️"),
    2: ("多云", "⛅"),
    3: ("阴", "☁️"),
    45: ("雾", "🌫️"),
    48: ("冻雾", "🌫️"),
    51: ("小毛毛雨", "🌦️"),
    53: ("毛毛雨", "🌦️"),
    55: ("大毛毛雨", "🌦️"),
    56: ("冻毛毛雨", "🌧️"),
    57: ("强冻毛毛雨", "🌧️"),
    61: ("小雨", "🌦️"),
    63: ("中雨", "🌧️"),
    65: ("大雨", "🌧️"),
    66: ("冻雨", "🌧️"),
    67: ("强冻雨", "🌧️"),
    71: ("小雪", "🌨️"),
    73: ("中雪", "🌨️"),
    75: ("大雪", "❄️"),
    77: ("雪粒", "🌨️"),
    80: ("阵雨", "🌦️"),
    81: ("中阵雨", "🌧️"),
    82: ("强阵雨", "⛈️"),
    85: ("阵雪", "🌨️"),
    86: ("强阵雪", "❄️"),
    95: ("雷阵雨", "⛈️"),
    96: ("雷阵雨伴冰雹", "⛈️"),
    99: ("强雷暴伴冰雹", "⛈️")
]

func weatherText(_ code: Int) -> (String, String) {
    WEATHER_TEXT[code] ?? ("未知", "🌡️")
}

struct WeatherNow {
    var temp = 0.0
    var feels = 0.0
    var humidity = 0
    var wind = 0.0
    var windDir = ""
    var precip = 0.0
    var text = ""
    var icon = ""
    var code = 0
    var isDay = true
}

struct WeatherDay: Identifiable {
    var date = ""
    var weekday = ""
    var text = ""
    var icon = ""
    var tmax = 0.0
    var tmin = 0.0
    var rain = 0.0
    var wind = 0.0
    var sunrise = ""
    var sunset = ""
    var id: String { date }

    var dateShort: String {
        let parts = date.components(separatedBy: "-")
        if parts.count == 3 {
            let m = Int(parts[1]) ?? 0
            let d = Int(parts[2]) ?? 0
            return "\(m)/\(d)"
        }
        return date
    }
}

struct WeatherData {
    var cityName = ""
    var now = WeatherNow()
    var days: [WeatherDay] = []
    var updated = ""
}

func windDirText(_ deg: Double) -> String {
    let dirs = ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
    let i = Int(deg.truncatingRemainder(dividingBy: 360) / 45 + 0.5) % 8
    return dirs[i] + "风"
}

func weekdayCN(_ dateStr: String) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    guard let d = f.date(from: dateStr) else { return "" }
    let cal = Calendar(identifier: .gregorian)
    let names = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
    let wd = cal.component(.weekday, from: d)
    return names[(wd + 5) % 7]
}

func fetchWeather(lat: Double, lon: Double) async throws -> WeatherData {
    let url = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
        + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,precipitation,is_day"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max,sunrise,sunset"
        + "&timezone=Asia%2FShanghai&forecast_days=7"
    let j = try await httpJSON(url, timeout: 12)
    guard let d = j as? JSONDict else { throw NetError.empty }
    var out = WeatherData()
    let cur = d.dict("current")
    var now = WeatherNow()
    now.temp = cur.dbl("temperature_2m")
    now.feels = cur.dbl("apparent_temperature")
    now.humidity = cur.int("relative_humidity_2m")
    now.wind = cur.dbl("wind_speed_10m")
    now.windDir = windDirText(cur.dbl("wind_direction_10m"))
    now.precip = cur.dbl("precipitation")
    now.code = cur.int("weather_code")
    let t = weatherText(now.code)
    now.text = t.0
    now.icon = t.1
    now.isDay = cur.int("is_day") == 1
    out.now = now

    let daily = d.dict("daily")
    let times = daily.arr("time").map { "\($0)" }
    let codes = daily.arr("weather_code").map { ($0 as? NSNumber)?.intValue ?? 0 }
    let maxs = daily.arr("temperature_2m_max").map { ($0 as? NSNumber)?.doubleValue ?? 0 }
    let mins = daily.arr("temperature_2m_min").map { ($0 as? NSNumber)?.doubleValue ?? 0 }
    let rains = daily.arr("precipitation_probability_max").map { ($0 as? NSNumber)?.doubleValue ?? 0 }
    let winds = daily.arr("wind_speed_10m_max").map { ($0 as? NSNumber)?.doubleValue ?? 0 }
    let rises = daily.arr("sunrise").map { "\($0)" }
    let sets = daily.arr("sunset").map { "\($0)" }

    var days: [WeatherDay] = []
    for (i, day) in times.enumerated() {
        var wd = WeatherDay()
        wd.date = day
        wd.weekday = weekdayCN(day)
        let code = i < codes.count ? codes[i] : 0
        let tt = weatherText(code)
        wd.text = tt.0
        wd.icon = tt.1
        wd.tmax = i < maxs.count ? maxs[i] : 0
        wd.tmin = i < mins.count ? mins[i] : 0
        wd.rain = i < rains.count ? rains[i] : 0
        wd.wind = i < winds.count ? winds[i] : 0
        if i < rises.count, rises[i].count >= 5 { wd.sunrise = String(rises[i].suffix(5)) }
        if i < sets.count, sets[i].count >= 5 { wd.sunset = String(sets[i].suffix(5)) }
        days.append(wd)
    }
    out.days = days

    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    out.updated = f.string(from: Date())
    return out
}

struct CityHit: Identifiable {
    let id = UUID()
    var name: String
    var admin: String
    var country: String
    var lat: Double
    var lon: Double
    var label: String
}

func searchCity(_ q: String) async -> [CityHit] {
    let kw = q.trimmingCharacters(in: .whitespacesAndNewlines)
    if kw.isEmpty { return [] }
    let url = "https://geocoding-api.open-meteo.com/v1/search?name=" + urlEnc(kw) + "&count=8&language=zh&format=json"
    guard let j = try? await httpJSON(url, timeout: 10),
          let d = j as? JSONDict else { return [] }
    return d.dicts("results").map { r in
        let name = r.str("name")
        let admin = r.str("admin1")
        let country = r.str("country")
        let label = [name, admin, country].filter { !$0.isEmpty }.joined(separator: " · ")
        return CityHit(name: name, admin: admin, country: country,
                       lat: r.dbl("latitude"), lon: r.dbl("longitude"), label: label)
    }
}
