import SwiftUI

struct WeatherView: View {
    @AppStorage("w.name") private var cityName = "呼和浩特"
    @AppStorage("w.lat") private var lat = 40.81056
    @AppStorage("w.lon") private var lon = 111.65222

    @State private var data: WeatherData?
    @State private var loading = false
    @State private var err = ""
    @State private var showSearch = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        if loading && data == nil {
                            ProgressView().tint(Theme.green).padding(.top, 60)
                        } else if let d = data {
                            nowCard(d)
                            daysCard(d)
                            Text("数据：open-meteo.com · 更新 \(d.updated)")
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.dim)
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "cloud.slash").font(.system(size: 36)).foregroundStyle(Theme.dim)
                                Text(err.isEmpty ? "没拿到天气" : err)
                                    .font(.footnote).foregroundStyle(Theme.dim)
                                    .multilineTextAlignment(.center)
                                Button("重试") { Task { await load() } }
                                    .font(.footnote.weight(.semibold))
                                    .padding(.horizontal, 16).padding(.vertical, 9)
                                    .background(Capsule().fill(Theme.green.opacity(0.2)))
                                    .foregroundStyle(Theme.text)
                            }
                            .padding(.top, 70)
                        }
                    }
                    .padding(14)
                }
                .refreshable { await load() }
            }
            .navigationTitle(cityName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSearch = true
                    } label: {
                        Image(systemName: "location.magnifyingglass")
                    }
                }
            }
            .sheet(isPresented: $showSearch) {
                CitySearchSheet(current: cityName) { hit in
                    cityName = hit.name
                    lat = hit.lat
                    lon = hit.lon
                    showSearch = false
                    Task { await load() }
                }
            }
        }
        .task {
            if data == nil { await load() }
        }
    }

    private func nowCard(_ d: WeatherData) -> some View {
        VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(cityName).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.dim)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(Int(d.now.temp.rounded()))")
                            .font(.system(size: 64, weight: .thin, design: .rounded))
                            .foregroundStyle(Theme.text)
                        Text("°C").font(.title3).foregroundStyle(Theme.dim)
                    }
                    Text("\(d.now.icon) \(d.now.text)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.text)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    infoLine("体感", "\(Int(d.now.feels.rounded()))°")
                    infoLine("湿度", "\(d.now.humidity)%")
                    infoLine("风", "\(d.now.windDir) \(String(format: "%.0f", d.now.wind))km/h")
                    infoLine("降水", String(format: "%.1f", d.now.precip) + "mm")
                }
            }
            if let today = d.days.first {
                Divider().overlay(Theme.line)
                HStack {
                    Label("日出 \(today.sunrise)", systemImage: "sunrise.fill")
                    Spacer()
                    Label("日落 \(today.sunset)", systemImage: "sunset.fill")
                }
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim)
            }
        }
        .cardStyle()
    }

    private func infoLine(_ k: String, _ v: String) -> some View {
        HStack(spacing: 6) {
            Text(k).font(.system(size: 11)).foregroundStyle(Theme.dim)
            Text(v).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text)
        }
    }

    private func daysCard(_ d: WeatherData) -> some View {
        VStack(spacing: 0) {
            ForEach(d.days.indices, id: \.self) { idx in
                let day = d.days[idx]
                HStack(spacing: 10) {
                    Text(idx == 0 ? "今天" : day.weekday)
                        .font(.footnote.weight(idx == 0 ? .semibold : .regular))
                        .foregroundStyle(idx == 0 ? Theme.text : Theme.dim)
                        .frame(width: 44, alignment: .leading)
                    Text(day.dateShort)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim)
                        .frame(width: 44, alignment: .leading)
                    Text(day.icon).font(.system(size: 16))
                    Text(day.text)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.text)
                        .frame(width: 62, alignment: .leading)
                    Spacer()
                    Text("\(Int(day.tmin.rounded()))° / \(Int(day.tmax.rounded()))°")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.text)
                    if day.rain > 0 {
                        Text("\(Int(day.rain))%")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.green)
                            .frame(width: 30, alignment: .trailing)
                    } else {
                        Spacer().frame(width: 30)
                    }
                }
                .padding(.vertical, 10)
                if idx < d.days.count - 1 {
                    Divider().overlay(Theme.line)
                }
            }
        }
        .cardStyle()
    }

    private func load() async {
        loading = true
        err = ""
        do {
            let got = try await fetchWeather(lat: lat, lon: lon)
            data = got
        } catch {
            err = error.localizedDescription
            data = nil
        }
        loading = false
    }
}

struct CitySearchSheet: View {
    let current: String
    var onPick: (CityHit) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    @State private var hits: [CityHit] = []
    @State private var loading = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.dim)
                        TextField("城市名，比如：呼和浩特", text: $q)
                            .submitLabel(.search)
                            .foregroundStyle(Theme.text)
                            .onSubmit { Task { await run() } }
                        Button("搜") { Task { await run() } }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.green)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
                    .padding(.horizontal, 14)

                    if loading {
                        ProgressView().tint(Theme.green).padding(.top, 30)
                        Spacer()
                    } else {
                        List {
                            ForEach(hits) { h in
                                Button {
                                    onPick(h)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(h.name).font(.footnote.weight(.medium)).foregroundStyle(Theme.text)
                                        Text(h.label).font(.system(size: 11)).foregroundStyle(Theme.dim)
                                    }
                                }
                                .listRowBackground(Theme.card)
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("换城市")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func run() async {
        loading = true
        hits = await searchCity(q)
        loading = false
    }
}
