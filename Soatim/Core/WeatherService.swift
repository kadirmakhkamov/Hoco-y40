import CoreLocation
import Foundation

struct WeatherDay: Hashable {
    let min: Int
    let max: Int
    let type: Int
}

struct WeatherInfo {
    let city: String
    let temp: Int
    let min: Int
    let max: Int
    let type: Int
    let humidity: Int
    let uv: Int
    let pressure: Int
    let windScale: Int
    let forecast: [WeatherDay]
    let updated: Date

    var description: String { WeatherService.describe(type) }
}

/// Joylashuv bo'yicha ob-havoni (Open-Meteo, kalitsiz bepul xizmat) olib soatga yuboradi.
@MainActor
final class WeatherService: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = WeatherService()

    @Published private(set) var current: WeatherInfo?
    @Published private(set) var busy = false

    private let manager = CLLocationManager()
    private var silent = true

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func updateAndSend(silent: Bool) {
        guard !busy else { return }
        self.silent = silent
        switch manager.authorizationStatus {
        case .notDetermined:
            busy = true
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            if !silent {
                WatchStore.shared.show("Ob-havo uchun joylashuvga ruxsat bering: Sozlamalar → Soatim → Joylashuv")
            }
        default:
            busy = true
            manager.requestLocation()
        }
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            guard self.busy else { return }
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
            } else if status == .denied || status == .restricted {
                self.busy = false
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            await self.fetch(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.busy = false
            if !self.silent { WatchStore.shared.show("Joylashuv aniqlanmadi") }
        }
    }

    // MARK: - Open-Meteo

    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let relative_humidity_2m: Double?
            let weather_code: Int
            let surface_pressure: Double?
            let wind_speed_10m: Double?
            let is_day: Int?
        }
        struct Daily: Decodable {
            let weather_code: [Int]
            let temperature_2m_max: [Double]
            let temperature_2m_min: [Double]
            let uv_index_max: [Double?]?
        }
        let current: Current
        let daily: Daily
    }

    private func fetch(_ location: CLLocation) async {
        defer { busy = false }
        var comps = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        comps.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", location.coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", location.coordinate.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,weather_code,surface_pressure,wind_speed_10m,is_day"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,uv_index_max"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "7"),
        ]
        guard let url = comps.url else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let r = try JSONDecoder().decode(Response.self, from: data)
            let city = await cityName(for: location)
            let isDay = (r.current.is_day ?? 1) == 1
            var days: [WeatherDay] = []
            let count = min(r.daily.weather_code.count, r.daily.temperature_2m_max.count, r.daily.temperature_2m_min.count)
            for i in 0..<count {
                days.append(WeatherDay(min: Int(r.daily.temperature_2m_min[i].rounded()),
                                       max: Int(r.daily.temperature_2m_max[i].rounded()),
                                       type: Self.watchType(wmo: r.daily.weather_code[i], isDay: true)))
            }
            let uvToday = (r.daily.uv_index_max?.first ?? nil) ?? 0
            let info = WeatherInfo(
                city: city,
                temp: Int(r.current.temperature_2m.rounded()),
                min: days.first?.min ?? Int(r.current.temperature_2m.rounded()),
                max: days.first?.max ?? Int(r.current.temperature_2m.rounded()),
                type: Self.watchType(wmo: r.current.weather_code, isDay: isDay),
                humidity: Int((r.current.relative_humidity_2m ?? 0).rounded()),
                uv: Int(uvToday.rounded()),
                pressure: Int((r.current.surface_pressure ?? 0).rounded()),
                windScale: Self.beaufort(kmh: r.current.wind_speed_10m ?? 0),
                forecast: days,
                updated: Date())
            current = info
            send(info)
        } catch {
            if !silent { WatchStore.shared.show("Ob-havo olinmadi: internetni tekshiring") }
        }
    }

    private func cityName(for location: CLLocation) async -> String {
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location)
        let p = placemarks?.first
        return p?.locality ?? p?.administrativeArea ?? p?.name ?? ""
    }

    private func send(_ info: WeatherInfo) {
        let payload: [String: Any] = [
            "city": info.city,
            "temp": info.temp,
            "min": info.min,
            "max": info.max,
            "type": info.type,
            "humidity": info.humidity,
            "uv": info.uv,
            "pressure": info.pressure,
            "windScale": info.windScale,
            "visibility": 10000,
            "forecast": info.forecast.map { ["min": $0.min, "max": $0.max, "type": $0.type] },
        ]
        let quiet = silent
        FCBridge.sendWeather(payload) { ok, error in
            if !quiet || !ok {
                let text = ok
                    ? "Ob-havo soatga yuborildi: \(info.city) \(info.temp)°"
                    : "Ob-havo yuborilmadi: \(error?.localizedDescription ?? "soat javob bermadi")"
                Task { @MainActor in WatchStore.shared.show(text) }
            }
        }
    }

    // MARK: - Turlar

    /// WMO ob-havo kodini FitCloud turiga aylantiradi (FITCLOUDWEATHERTYPE qiymatlari).
    nonisolated static func watchType(wmo: Int, isDay: Bool) -> Int {
        switch wmo {
        case 0: return isDay ? 0x01 : 0x0f                 // ochiq osmon
        case 1, 2: return isDay ? 0x02 : 0x0e              // qisman bulutli
        case 3: return 0x03                                // bulutli
        case 45, 48: return 0x0c                           // tuman
        case 51, 53, 55, 61: return 0x06                   // mayda yomg'ir
        case 63, 65: return 0x07                           // kuchli yomg'ir
        case 56, 57, 66, 67: return 0x08                   // muzli yomg'ir / qor aralash
        case 71, 77, 85: return 0x09                       // yengil qor
        case 73, 75, 86: return 0x0a                       // kuchli qor
        case 80, 81, 82: return isDay ? 0x04 : 0x10        // jala
        case 95, 96, 99: return 0x05                       // momaqaldiroq
        default: return 0xff
        }
    }

    nonisolated static func describe(_ type: Int) -> String {
        switch type {
        case 0x01: return "Quyoshli"
        case 0x02: return "Qisman bulutli"
        case 0x03: return "Bulutli"
        case 0x04: return "Jala"
        case 0x05: return "Momaqaldiroq"
        case 0x06: return "Yengil yomg'ir"
        case 0x07: return "Kuchli yomg'ir"
        case 0x08: return "Qor aralash yomg'ir"
        case 0x09: return "Yengil qor"
        case 0x0a: return "Kuchli qor"
        case 0x0b: return "Chang bo'roni"
        case 0x0c: return "Tuman"
        case 0x0d: return "Shamolli"
        case 0x0e: return "Tungi bulutli"
        case 0x0f: return "Tungi ochiq osmon"
        case 0x10: return "Tungi jala"
        default: return "Noma'lum"
        }
    }

    nonisolated static func symbol(_ type: Int) -> String {
        switch type {
        case 0x01: return "sun.max.fill"
        case 0x02: return "cloud.sun.fill"
        case 0x03: return "cloud.fill"
        case 0x04, 0x10: return "cloud.heavyrain.fill"
        case 0x05: return "cloud.bolt.rain.fill"
        case 0x06: return "cloud.drizzle.fill"
        case 0x07: return "cloud.rain.fill"
        case 0x08: return "cloud.sleet.fill"
        case 0x09, 0x0a: return "cloud.snow.fill"
        case 0x0b: return "sun.dust.fill"
        case 0x0c: return "cloud.fog.fill"
        case 0x0d: return "wind"
        case 0x0e: return "cloud.moon.fill"
        case 0x0f: return "moon.stars.fill"
        default: return "questionmark.circle"
        }
    }

    nonisolated static func beaufort(kmh: Double) -> Int {
        let limits: [Double] = [1, 6, 12, 20, 29, 39, 50, 62, 75, 89, 103, 118]
        return limits.firstIndex { kmh < $0 } ?? 12
    }
}
