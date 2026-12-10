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
                            outfitCard(d)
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

    private func outfitCard(_ d: WeatherData) -> some View {
        let plan = outfitPlan(d)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "tshirt.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.green)
                Text("穿衣指南").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text(plan.range).font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            Text(plan.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)

            HStack(spacing: 6) {
                ForEach(plan.tags, id: \.self) { t in
                    Text(t)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.green.opacity(0.14)))
                        .foregroundStyle(Theme.green)
                }
            }

            Text(plan.tip)
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
    }

    private func outfitPlan(_ d: WeatherData) -> OutfitPlan {
        let today = d.days.first
        let tmin = today?.tmin ?? d.now.temp
        let tmax = today?.tmax ?? d.now.temp
        let mid = (tmin + tmax) / 2
        let diff = tmax - tmin
        let rain = today?.rain ?? 0
        let wind = today?.wind ?? d.now.wind

        var plan = OutfitPlan()
        plan.range = "\(Int(tmin.rounded()))° ~ \(Int(tmax.rounded()))°"

        if mid >= 30 {
            plan.title = "短袖短裤 / 连衣裙"
            plan.tags = ["速干", "透气", "防晒"]
        } else if mid >= 27 {
            plan.title = "短袖 T 恤 + 薄长裤"
            plan.tags = ["纯棉", "运动鞋"]
        } else if mid >= 24 {
            plan.title = "短袖或薄长袖都行"
            plan.tags = ["薄棉", "休闲鞋"]
        } else if mid >= 21 {
            plan.title = "长袖衬衫 / 薄卫衣"
            plan.tags = ["长裤", "单鞋"]
        } else if mid >= 17 {
            plan.title = "薄外套 + 长袖"
            plan.tags = ["开衫", "牛仔裤"]
        } else if mid >= 13 {
            plan.title = "夹克 / 风衣 + 毛衣"
            plan.tags = ["薄毛衣", "长裤"]
        } else if mid >= 9 {
            plan.title = "厚外套 / 呢子大衣"
            plan.tags = ["围巾", "厚裤"]
        } else if mid >= 4 {
            plan.title = "棉服 / 薄羽绒"
            plan.tags = ["保暖内衣", "手套"]
        } else if mid >= 0 {
            plan.title = "羽绒服 + 围巾手套"
            plan.tags = ["厚羽绒", "帽子", "手套"]
        } else {
            plan.title = "重羽绒 / 加绒全套"
            plan.tags = ["防风", "面罩", "厚袜"]
        }

        var tips: [String] = []
        if diff >= 10 {
            tips.append("早晚温差 \(Int(diff.rounded()))℃，里面穿薄一点，外面套一件好脱的")
        }
        if rain >= 50 {
            tips.append("降水概率 \(Int(rain.rounded()))%，记得带伞")
        } else if rain >= 20 {
            tips.append("可能有阵雨，包里放把折叠伞")
        }
        if wind >= 25 {
            tips.append("风偏大，外套挑防风的")
        }
        if d.now.feels <= tmin - 1 {
            tips.append("体感比温度还冷，比平时多穿一层")
        } else if d.now.feels >= tmax + 3 {
            tips.append("体感偏热，选宽松透气的")
        }
        if tips.isEmpty {
            tips.append("温度平稳，按上面的搭配穿就行")
        }
        plan.tip = tips.joined(separator: "；") + "。"
        return plan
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

struct OutfitPlan {
    var range = ""
    var title = ""
    var tags: [String] = []
    var tip = ""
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
