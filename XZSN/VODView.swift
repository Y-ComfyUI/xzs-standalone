import SwiftUI

struct VODView: View {
    @State private var keyword = ""
    @State private var mode = "latest"
    @State private var cards: [VodCard] = []
    @State private var loading = false
    @State private var message = ""

    private let grid = [GridItem(.adaptive(minimum: 104), spacing: 10)]
    private let modes: [(String, String)] = [
        ("latest", "最新"), ("movie", "电影"), ("tv", "剧集"), ("show", "综艺"), ("anime", "动漫")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 8) {
                    searchRow
                    modeRow
                    contentArea
                }
            }
            .navigationTitle("在线影视")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            if cards.isEmpty { await reload() }
        }
    }

    private var searchRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.footnote).foregroundStyle(Theme.dim)
                TextField("搜片名，比如：甄嬛传", text: $keyword)
                    .font(.footnote)
                    .submitLabel(.search)
                    .onSubmit { Task { await doSearch() } }
                    .foregroundStyle(Theme.text)
                if !keyword.isEmpty {
                    Button {
                        keyword = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").font(.footnote).foregroundStyle(Theme.dim)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1))

            Button("搜索") { Task { await doSearch() } }
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.green.opacity(0.22)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.green.opacity(0.6), lineWidth: 1))
                .foregroundStyle(Theme.text)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var modeRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(modes.indices, id: \.self) { i in
                    let m = modes[i]
                    Button {
                        mode = m.0
                        keyword = ""
                        Task { await reload() }
                    } label: {
                        Text(m.1)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(mode == m.0 ? Theme.green.opacity(0.22) : Theme.card))
                            .overlay(Capsule().stroke(mode == m.0 ? Theme.green.opacity(0.55) : Theme.line, lineWidth: 1))
                            .foregroundStyle(mode == m.0 ? Theme.text : Theme.dim)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    @ViewBuilder
    private var contentArea: some View {
        if loading && cards.isEmpty {
            Spacer()
            VStack(spacing: 10) {
                ProgressView().tint(Theme.green)
                Text("正在 16 个源里找…").font(.footnote).foregroundStyle(Theme.dim)
            }
            Spacer()
        } else if cards.isEmpty {
            ScrollView {
                VStack(spacing: 10) {
                    Image(systemName: "film").font(.system(size: 38)).foregroundStyle(Theme.dim)
                    Text(message.isEmpty ? "搜个片名，或者点上面的分类" : message)
                        .font(.footnote)
                        .foregroundStyle(Theme.dim)
                        .multilineTextAlignment(.center)
                }
                .padding(40)
            }
        } else {
            ScrollView {
                LazyVGrid(columns: grid, spacing: 14) {
                    ForEach(cards) { c in
                        NavigationLink {
                            VODDetailView(card: c)
                        } label: {
                            VodCardCell(card: c)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .padding(.bottom, 26)
            }
            .refreshable { await reload() }
        }
    }

    private func doSearch() async {
        let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if kw.isEmpty {
            await reload()
            return
        }
        loading = true
        message = ""
        cards = []
        let got = await vodSearch(kw)
        cards = got
        loading = false
        if got.isEmpty { message = "没搜到「\(kw)」，换个词或换个源试试" }
    }

    private func reload() async {
        loading = true
        message = ""
        if keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if mode == "latest" {
                cards = await vodLatest()
            } else {
                cards = await vodCat(mode)
            }
        }
        loading = false
        if cards.isEmpty { message = "这次没拿到片单，下拉刷新试试" }
    }
}

struct VodCardCell: View {
    let card: VodCard

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: URL(string: card.pic)) { phase in
                    if let img = phase.image {
                        img.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Rectangle()
                            .fill(Theme.bg2)
                            .overlay(Image(systemName: "film").font(.system(size: 22)).foregroundStyle(Theme.dim))
                    }
                }
                .frame(height: 148)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if !card.badge.isEmpty {
                    Text(card.badge)
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.62)))
                        .foregroundStyle(Theme.green)
                        .padding(6)
                }
            }
            Text(card.name)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(card.sub)
                .font(.system(size: 10))
                .foregroundStyle(Theme.dim)
                .lineLimit(1)
        }
    }
}

struct VODDetailView: View {
    let card: VodCard

    @State private var pick: VodPick
    @State private var detail: VodDetail?
    @State private var loading = true
    @State private var lineIdx = 0
    @State private var playing: PlayTarget?

    init(card: VodCard) {
        self.card = card
        let first = card.picks.first ?? VodPick(site: "", siteName: "", vid: "", score: "")
        _pick = State(initialValue: first)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if card.picks.count > 1 { sourceRow }
                    if loading {
                        ProgressView().tint(Theme.green)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    } else if let d = detail, !d.lines.isEmpty {
                        lineArea(d)
                    } else {
                        Text("这个源取不到详情，换个源试试")
                            .font(.footnote)
                            .foregroundStyle(Theme.dim)
                            .padding(.vertical, 16)
                    }
                }
                .padding(14)
                .padding(.bottom, 20)
            }
        }
        .navigationTitle(card.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .fullScreenCover(item: $playing) { t in
            PlayerScreen(target: t)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncImage(url: URL(string: card.pic)) { phase in
                if let img = phase.image {
                    img.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Rectangle().fill(Theme.bg2)
                        .overlay(Image(systemName: "film").foregroundStyle(Theme.dim))
                }
            }
            .frame(width: 108, height: 152)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                Text(card.name)
                    .font(.headline)
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                Text(card.sub)
                    .font(.caption)
                    .foregroundStyle(Theme.dim)
                if !card.badge.isEmpty {
                    Text(card.badge)
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.green.opacity(0.18)))
                        .foregroundStyle(Theme.green)
                }
                Text("\(card.picks.count) 个源可用")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.dim)
                Spacer(minLength: 0)
            }
        }
    }

    private var sourceRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("换源").font(.caption.weight(.semibold)).foregroundStyle(Theme.dim)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(card.picks, id: \.self) { p in
                        Button {
                            pick = p
                            Task { await load() }
                        } label: {
                            Text(p.siteName)
                                .font(.system(size: 12, weight: .medium))
                                .padding(.horizontal, 11).padding(.vertical, 6)
                                .background(Capsule().fill(p == pick ? Theme.green.opacity(0.22) : Theme.card))
                                .overlay(Capsule().stroke(p == pick ? Theme.green.opacity(0.55) : Theme.line, lineWidth: 1))
                                .foregroundStyle(p == pick ? Theme.text : Theme.dim)
                        }
                    }
                }
            }
        }
    }

    private func lineArea(_ d: VodDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !d.brief.isEmpty {
                Text(d.brief)
                    .font(.caption)
                    .foregroundStyle(Theme.dim)
                    .lineSpacing(3)
            }

            if d.lines.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(d.lines.indices, id: \.self) { idx in
                            let ln = d.lines[idx]
                            Button {
                                lineIdx = idx
                            } label: {
                                Text(ln.from)
                                    .font(.system(size: 12, weight: .medium))
                                    .padding(.horizontal, 11).padding(.vertical, 6)
                                    .background(Capsule().fill(lineIdx == idx ? Theme.green.opacity(0.22) : Theme.card))
                                    .overlay(Capsule().stroke(lineIdx == idx ? Theme.green.opacity(0.55) : Theme.line, lineWidth: 1))
                                    .foregroundStyle(lineIdx == idx ? Theme.text : Theme.dim)
                            }
                        }
                    }
                }
            }

            if lineIdx < d.lines.count {
                let ln = d.lines[lineIdx]
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], spacing: 8) {
                    ForEach(ln.episodes) { ep in
                        Button {
                            playing = PlayTarget(url: ep.url,
                                                 title: "\(card.name) · \(ep.name)",
                                                 referer: nil)
                        } label: {
                            Text(ep.name)
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(ep.playable ? Theme.card : Theme.card.opacity(0.4)))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Theme.line, lineWidth: 1))
                                .foregroundStyle(ep.playable ? Theme.text : Theme.dim)
                        }
                    }
                }
                if let first = ln.episodes.first(where: { $0.playable }) {
                    Button {
                        playing = PlayTarget(url: first.url, title: "\(card.name) · \(first.name)", referer: nil)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                            Text(ln.episodes.count > 1 ? "从第 1 集开始" : "播放")
                        }
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.green))
                        .foregroundStyle(.black)
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private func load() async {
        loading = true
        lineIdx = 0
        detail = await vodDetail(site: pick.site, vid: pick.vid)
        loading = false
    }
}
