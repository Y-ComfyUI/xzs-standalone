import Foundation

struct LunarDate: Codable, Hashable {
    var m: Int
    var d: Int
}

struct Anniv: Codable, Identifiable {
    var id: String
    var name: String
    var date: String
    var yearly: Bool
    var lunar: LunarDate?
    var calendarName: String { lunar == nil ? "公历" : "农历" }
}

final class AnnivStore: ObservableObject {
    static let shared = AnnivStore()
    private let key = "xzsn.anniv"

    @Published var items: [Anniv] = []

    init() { load() }

    func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([Anniv].self, from: data) else { return }
        items = list
    }

    func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func add(_ item: Anniv) {
        items.append(item)
        save()
    }

    func remove(_ item: Anniv) {
        items.removeAll { $0.id == item.id }
        save()
    }
}

func annivNextDate(_ item: Anniv) -> Date? {
    let cal = Calendar(identifier: .gregorian)
    let today = cal.startOfDay(for: Date())

    if let lu = item.lunar {
        let ccal = Calendar(identifier: .chinese)
        for offset in 0...420 {
            guard let d = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let comps = ccal.dateComponents([.month, .day], from: d)
            if comps.month == lu.m && comps.day == lu.d { return d }
        }
        return nil
    }

    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    guard let base = f.date(from: item.date) else { return nil }
    if !item.yearly {
        return base >= today ? base : nil
    }
    let md = cal.dateComponents([.month, .day], from: base)
    let thisYear = cal.component(.year, from: today)
    for i in 0..<30 {
        var c = DateComponents()
        c.year = thisYear + i
        c.month = md.month
        c.day = md.day
        if let cand = cal.date(from: c), cand >= today { return cand }
    }
    return nil
}

func annivDaysLeft(_ item: Anniv) -> Int? {
    guard let next = annivNextDate(item) else { return nil }
    let cal = Calendar(identifier: .gregorian)
    let today = cal.startOfDay(for: Date())
    return cal.dateComponents([.day], from: today, to: next).day
}

func annivDateText(_ item: Anniv) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    if let lu = item.lunar {
        return "农历 \(lu.m)月\(lu.d)日"
    }
    if let d = f.date(from: item.date) {
        let out = DateFormatter()
        out.locale = Locale(identifier: "zh_CN")
        out.dateFormat = item.yearly ? "M月d日" : "yyyy年M月d日"
        return out.string(from: d)
    }
    return item.date
}
