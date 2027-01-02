import SwiftUI

struct Item: Codable {
    let kind: String; let at: Double; let who: Person; let fresh: Bool; let words: String?
    var line: String {
        ["like": "liked your post", "reply": "replied to your post", "yes": "said yes. You're friends now.",
         "pick": "answered your poll", "mention": "mentioned you", "moved": "changed the time or place",
         "rsvp-yes": "is coming", "rsvp-maybe": "might come", "rsvp-no": "can't make it"][kind] ?? "did something"
    }
}
struct News: Codable { let items: [Item] }

/// What friends did with your things, newest first. The same list as News on the web.
struct NewsList: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var items: [Item] = []
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Text(item.who.display).bold()) \(item.line)")
                        if let words = item.words { Text(words).foregroundStyle(.secondary) }
                        Text(Date(timeIntervalSince1970: item.at / 1000), format: .relative(presentation: .named))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .listRowBackground(item.fresh ? Color.accentColor.opacity(0.1) : nil)
                }
                if loaded && items.isEmpty { Text("Nothing new.").foregroundStyle(.secondary) }
            }
            .navigationTitle("News")
            .toolbar { Button("Done") { dismiss() } }
            .task {
                await store.attempt {
                    let news: News = try await API.shared.get("/news")
                    items = news.items
                    loaded = true
                    if news.items.contains(where: \.fresh) { _ = try await API.shared.call("POST", "/news/seen") }
                }
            }
        }
    }
}
