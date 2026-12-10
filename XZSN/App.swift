import SwiftUI

@main
struct XZSNApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(.dark)
        }
    }
}

struct HomeView: View {
    var body: some View {
        TabView {
            VODView()
                .tabItem { Label("影视", systemImage: "play.rectangle.fill") }
            HotView()
                .tabItem { Label("热搜", systemImage: "flame.fill") }
            WallView()
                .tabItem { Label("壁纸", systemImage: "photo.on.rectangle.angled") }
            WeatherView()
                .tabItem { Label("天气", systemImage: "cloud.sun.fill") }
            MoreView()
                .tabItem { Label("更多", systemImage: "square.grid.2x2.fill") }
        }
        .tint(Theme.green)
    }
}
