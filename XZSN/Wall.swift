import Foundation
import UIKit
import Photos

// 手机竖版尺寸：按 iPhone 14 Pro Max 的 1290×2796 裁切，缩略图按比例缩小
private let FULL_W = 1290
private let FULL_H = 2796
private let THUMB_W = 390
private let THUMB_H = 845

struct WallItem: Identifiable {
    var title: String
    var thumb: String
    var full: String
    var label: String
    var id: String { full }
}

struct WallCat: Identifiable {
    let id: String
    let name: String
}

enum WallCats {
    static let all: [WallCat] = [
        WallCat(id: "bing", name: "必应每日"),
        WallCat(id: "picsum", name: "摄影"),
        WallCat(id: "scenery", name: "风景"),
        WallCat(id: "city", name: "城市"),
        WallCat(id: "space", name: "星空"),
        WallCat(id: "portrait", name: "人像"),
        WallCat(id: "abstract", name: "抽象"),
        WallCat(id: "alt", name: "另类"),
        WallCat(id: "animal", name: "动物"),
        WallCat(id: "anime", name: "动漫"),
        WallCat(id: "minimal", name: "极简"),
        WallCat(id: "car", name: "汽车")
    ]

    static let searchWord: [String: String] = [
        "scenery": "风景 手机壁纸",
        "city": "城市夜景 手机壁纸",
        "space": "星空 手机壁纸",
        "portrait": "人像摄影 手机壁纸",
        "abstract": "抽象艺术 手机壁纸",
        "alt": "暗黑系 手机壁纸",
        "animal": "动物 手机壁纸",
        "anime": "动漫 手机壁纸",
        "minimal": "极简 手机壁纸",
        "car": "汽车 手机壁纸"
    ]
}

// 必应每日图 → 按手机竖屏比例裁切（c=7 是裁剪模式，不是拉伸）
func wallBing(page: Int = 1) async -> [WallItem] {
    let idx = max(0, (max(1, page) - 1) * 8)
    let url = "https://www.bing.com/HPImageArchive.aspx?format=js&idx=\(idx)&n=8&mkt=zh-CN"
    guard let j = try? await httpJSON(url, timeout: 12),
          let d = j as? JSONDict else { return [] }
    var out: [WallItem] = []
    for im in d.dicts("images") {
        let ub = im.str("urlbase")
        if !ub.hasPrefix("/th") { continue }
        let base = "https://cn.bing.com" + ub + "_UHD.jpg"
        var title = im.str("copyright")
        if title.count > 80 { title = String(title.prefix(80)) }
        out.append(WallItem(title: title.isEmpty ? "必应每日壁纸" : title,
                            thumb: "\(base)&w=\(THUMB_W)&h=\(THUMB_H)&c=7&rs=1&pid=hp",
                            full: "\(base)&w=\(FULL_W)&h=\(FULL_H)&c=7&rs=1&pid=hp",
                            label: "必应每日"))
    }
    return out
}

// Picsum：直接按竖版尺寸取，服务端裁好
func wallPicsum(page: Int = 1) async -> [WallItem] {
    let url = "https://picsum.photos/v2/list?page=\(max(1, page))&limit=12"
    guard let j = try? await httpJSON(url, timeout: 15),
          let list = j as? [Any] else { return [] }
    return list.dictList.compactMap { it in
        let pid = it.str("id")
        if pid.isEmpty { return nil }
        let author = it.str("author")
        return WallItem(title: "摄影作品 · " + (author.isEmpty ? "Unsplash" : author),
                        thumb: "https://picsum.photos/id/\(pid)/\(THUMB_W)/\(THUMB_H)",
                        full: "https://picsum.photos/id/\(pid)/\(FULL_W)/\(FULL_H)",
                        label: "随机摄影")
    }
}

// 必应图库：aspect-tall 只留竖图，imagesize-large 保证够清晰
func wallSearch(cat: String, page: Int = 1) async -> [WallItem] {
    let word = WallCats.searchWord[cat] ?? "手机壁纸"
    let q = urlEnc(word)
    let first = (max(1, page) - 1) * 35 + 1
    let url = "https://cn.bing.com/images/search?q=\(q)&first=\(first)&count=35&qft=+filterui:aspect-tall+filterui:imagesize-large&adlt=strict&form=IRFLTR"
    guard let html = try? await httpText(url, referer: "https://cn.bing.com/", timeout: 15) else { return [] }
    var out: [WallItem] = []
    var seen = Set<String>()
    let chunks = html.components(separatedBy: "murl&quot;:&quot;")
    for chunk in chunks.dropFirst() {
        guard let end = chunk.range(of: "&quot;") else { continue }
        var link = String(chunk[chunk.startIndex..<end.lowerBound])
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "\\u0026", with: "&")
        link = link.trimmingCharacters(in: .whitespacesAndNewlines)
        if !link.lowercased().hasPrefix("https://") { continue }
        let low = link.lowercased()
        if low.contains(".gif") || low.contains(".svg") || low.contains(".ico") { continue }
        if low.contains("w700d1q75cms") || low.contains("!0x") || low.contains("_thumb") { continue }
        if seen.contains(link) { continue }
        seen.insert(link)
        let short = word.replacingOccurrences(of: " 手机壁纸", with: "")
        out.append(WallItem(title: "\(short) · No.\(out.count + 1)",
                            thumb: link,
                            full: link,
                            label: short))
        if out.count >= 24 { break }
    }
    return out
}

func wallItems(cat: String, page: Int = 1) async -> [WallItem] {
    switch cat {
    case "bing": return await wallBing(page: page)
    case "picsum": return await wallPicsum(page: page)
    default:
        let got = await wallSearch(cat: cat, page: page)
        if got.isEmpty { return await wallBing(page: page) }
        return got
    }
}

// MARK: - 存相册

private func requestAddAuth() async -> PHAuthorizationStatus {
    await withCheckedContinuation { cont in
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            cont.resume(returning: status)
        }
    }
}

func saveImageToAlbum(_ urlString: String) async -> String? {
    guard let url = URL(string: urlString) else { return "地址不对" }
    var req = URLRequest(url: url)
    req.timeoutInterval = 30
    req.setValue(APP_UA, forHTTPHeaderField: "User-Agent")
    guard let (data, _) = try? await URLSession.shared.data(for: req) else { return "图片下载失败" }
    guard let img = UIImage(data: data) else { return "这张图解码不了" }

    let st = await requestAddAuth()
    guard st == .authorized || st == .limited else { return "没有相册权限，去设置里允许一下" }

    do {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: img)
            }, completionHandler: { ok, err in
                if ok { cont.resume() } else { cont.resume(throwing: err ?? NetError.empty) }
            })
        }
        return nil
    } catch {
        return error.localizedDescription
    }
}
