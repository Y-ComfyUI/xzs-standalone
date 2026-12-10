import SwiftUI

struct WallView: View {
    @State private var cat = "bing"
    @State private var items: [WallItem] = []
    @State private var loading = false
    @State private var page = 1
    @State private var preview: WallItem?
    @State private var toast = ""

    // 手机竖屏比例（1290 : 2796）
    private let cardRatio: CGFloat = 1290.0 / 2796.0
    private let grid = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 8) {
                    catRow
                    content
                }
                if !toast.isEmpty {
                    VStack {
                        Spacer()
                        Text(toast)
                            .font(.footnote)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(Capsule().fill(Color.black.opacity(0.75)))
                            .foregroundStyle(.white)
                            .padding(.bottom, 28)
                    }
                    .transition(.opacity)
                }
            }
            .navigationTitle("壁纸")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        page = 1
                        Task { await load(reset: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(loading)
                }
            }
        }
        .task {
            if items.isEmpty { await load(reset: true) }
        }
        .sheet(item: $preview) { item in
            WallPreview(item: item) { msg in
                toast = msg
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    if toast == msg { toast = "" }
                }
            }
        }
    }

    private var catRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(WallCats.all) { c in
                    Button {
                        cat = c.id
                        page = 1
                        Task { await load(reset: true) }
                    } label: {
                        Text(c.name)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(cat == c.id ? Theme.green.opacity(0.22) : Theme.card))
                            .overlay(Capsule().stroke(cat == c.id ? Theme.green.opacity(0.55) : Theme.line, lineWidth: 1))
                            .foregroundStyle(cat == c.id ? Theme.text : Theme.dim)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
        }
    }

    @ViewBuilder
    private var content: some View {
        if loading && items.isEmpty {
            Spacer()
            ProgressView().tint(Theme.green)
            Text("正在找竖版壁纸…").font(.system(size: 11)).foregroundStyle(Theme.dim)
            Spacer()
        } else if items.isEmpty {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "photo").font(.system(size: 36)).foregroundStyle(Theme.dim)
                Text("这个分类没拿到图，换一个或刷新").font(.footnote).foregroundStyle(Theme.dim)
            }
            Spacer()
        } else {
            ScrollView {
                LazyVGrid(columns: grid, spacing: 10) {
                    ForEach(items) { it in
                        Button {
                            preview = it
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.bg2)
                                AsyncImage(url: URL(string: it.thumb)) { phase in
                                    if let img = phase.image {
                                        img.resizable().scaledToFill()
                                    } else if phase.error != nil {
                                        Image(systemName: "photo")
                                            .font(.system(size: 18))
                                            .foregroundStyle(Theme.dim)
                                    } else {
                                        ProgressView().tint(Theme.dim)
                                    }
                                }
                            }
                            .aspectRatio(cardRatio, contentMode: .fit)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Theme.line, lineWidth: 0.6))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)

                Button {
                    page += 1
                    Task { await load(reset: false) }
                } label: {
                    Text(loading ? "正在加载…" : "再多来点")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1))
                        .foregroundStyle(Theme.text)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .disabled(loading)
            }
        }
    }

    private func load(reset: Bool) async {
        loading = true
        if reset { items = [] }
        let got = await wallItems(cat: cat, page: page)
        if reset {
            items = got
        } else {
            let exist = Set(items.map { $0.id })
            items.append(contentsOf: got.filter { !exist.contains($0.id) })
        }
        loading = false
    }
}

struct WallPreview: View {
    let item: WallItem
    var onToast: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var saving = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            AsyncImage(url: URL(string: item.full)) { phase in
                if let img = phase.image {
                    img.resizable().aspectRatio(contentMode: .fit)
                } else if phase.error != nil {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.dim)
                        Text("这张图打不开").font(.footnote).foregroundStyle(Theme.dim)
                    }
                } else {
                    ProgressView().tint(.white)
                }
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("返回")
                        }
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("竖版 · 适配手机")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .foregroundStyle(Theme.green)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()

                VStack(spacing: 10) {
                    Text("存进相册后，去 设置 → 墙纸 → 选取新墙纸")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.7))
                    Button {
                        saving = true
                        Task {
                            let err = await saveImageToAlbum(item.full)
                            saving = false
                            if let e = err {
                                onToast(e)
                            } else {
                                onToast("已存进相册")
                                dismiss()
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: saving ? "hourglass" : "arrow.down.to.line")
                            Text(saving ? "正在存…" : "存到相册")
                        }
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(Capsule().fill(Theme.green))
                        .foregroundStyle(.black)
                    }
                    .disabled(saving)
                }
                .padding(.bottom, 30)
            }
        }
    }
}
