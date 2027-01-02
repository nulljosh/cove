import SwiftUI

@main @MainActor
struct CoveApp: App {
    @State private var store = Store()
    @State private var tab = CoveApp.firstTab
    /// For screenshots (shots.sh): a sheet to have open from the start. Always false in the store build.
    static func opens(_ sheet: String) -> Bool {
#if DEBUG
        ProcessInfo.processInfo.environment["COVE_OPEN"] == sheet
#else
        false
#endif
    }
    private static var firstTab: String {
#if DEBUG
        ProcessInfo.processInfo.environment["COVE_TAB"] ?? "home"
#else
        "home"
#endif
    }
    var body: some Scene {
        WindowGroup {
            Group {
                switch store.screen {
                case .loading: ProgressView()
                case .door: Door()
                case .welcome: Welcome()
                case .home:
                    TabView(selection: $tab) {
                        Home().tabItem { Label("Home", systemImage: "house") }.tag("home")
                        FriendsList().tabItem { Label("Friends", systemImage: "person.2") }.tag("friends")
                        GroupsList().tabItem { Label("Groups", systemImage: "person.3") }.tag("groups")
                        ChatList().tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }.tag("chat")
                        EventsList().tabItem { Label("Events", systemImage: "calendar") }.tag("events")
                    }
                }
            }
            .environment(store)
            .tint(Color(red: 0.04, green: 0.38, blue: 0.76))
            .task { await store.start() }
            .alert("That didn't work", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(store.error ?? "") }
        }
    }
}

@MainActor @Observable
final class Store {
    enum Screen { case loading, door, welcome, home }
    var screen = Screen.loading
    var posts: [Post] = []
    /// The posts on each person or group page, by page.
    var shelves: [String: [Post]] = [:]
    var more = false
    var error: String?

    /// Runs one thing and shows what went wrong in plain words.
    func attempt(_ work: @MainActor () async throws -> Void) async {
        do { try await work() }
        catch let problem as Problem where problem.status == 401 { await leave() }
        catch is CancellationError {}
        catch { self.error = error.localizedDescription }
    }

    func start() async {
        guard await API.shared.signedIn else { screen = .door; return }
        await attempt { try await enter() }
        if screen == .loading { screen = .door }
    }

    func enter() async throws {
        let me: Me = try await API.shared.get("/me")
        if me.new == true { screen = .welcome; return }
        try await reload()
        screen = .home
    }

    func reload() async throws {
        let feed: Feed = try await API.shared.get("/feed")
        posts = feed.posts
        more = feed.more
    }

    func older() async {
        guard let last = posts.last?.id else { return }
        await attempt {
            let feed: Feed = try await API.shared.get("/feed?before=\(last)")
            posts += feed.posts
            more = feed.more
        }
    }

    /// Changes something, then reads that one post again so older pages stay put.
    func change(_ id: Int, _ method: String, _ path: String, _ body: [String: Any]? = nil) async {
        await attempt {
            _ = try await API.shared.call(method, path, body)
            let post: Post = try await API.shared.get("/posts/\(id)")
            swap(in: post)
        }
    }

    func remove(_ id: Int) async {
        await attempt {
            _ = try await API.shared.call("DELETE", "/posts/\(id)")
            posts = posts.filter { $0.id != id }
            shelves = shelves.mapValues { $0.filter { $0.id != id } }
        }
    }

    private func swap(in post: Post) {
        posts = posts.map { $0.id == post.id ? post : $0 }
        shelves = shelves.mapValues { $0.map { $0.id == post.id ? post : $0 } }
    }

    func leave() async {
        await API.shared.signOut()
        posts = []
        shelves = [:]
        screen = .door
    }
}
