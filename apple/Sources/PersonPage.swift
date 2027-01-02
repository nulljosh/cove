import SwiftUI

/// What the server says about one member. Posts come only if you're friends.
struct Member: Decodable {
    let handle: String; let name: String; let bio: String?; let town: String?
    let since: Double?; let birthday: String?; let relation: String; let muted: Bool?
    let posts: [Post]?
}

struct PersonPage: View {
    @Environment(Store.self) private var store
    let person: Person
    @State private var member: Member?

    private var handle: String { person.handle ?? "" }

    var body: some View {
        List {
            if let member {
                VStack(alignment: .leading, spacing: 6) {
                    Text("@\(member.handle)").foregroundStyle(.secondary)
                    if let bio = member.bio, !bio.isEmpty { Text(bio) }
                    if let town = member.town { Text("Lives in \(town)").font(.subheadline).foregroundStyle(.secondary) }
                    if let since = member.since {
                        Text("Friends since \(Date(timeIntervalSince1970: since / 1000).formatted(.dateTime.month(.wide).year()))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let day = birthday(member.birthday) { Text("Birthday: \(day)").font(.subheadline).foregroundStyle(.secondary) }
                }
                if member.relation == "friends" {
                    NavigationLink("Message") { Conversation(person: person) }
                    Button(member.muted == true ? "Unmute" : "Mute") { mute(member.muted == true) }
                }
                if member.relation == "friends" || member.relation == "self" {
                    ForEach(store.shelves[handle] ?? []) { PostRow(post: $0, onTheirPage: true) }
                    if (store.shelves[handle] ?? []).isEmpty { Text("Nothing posted yet.").foregroundStyle(.secondary) }
                } else {
                    Text("Only friends see what they post.").foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(person.display)
        .refreshable { await load() }
        .task { await load() }
    }

    /// The server keeps only "MM-dd": never the year.
    private func birthday(_ value: String?) -> String? {
        let parts = (value ?? "").split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, let date = Calendar.current.date(from: DateComponents(year: 2000, month: parts[0], day: parts[1])) else { return nil }
        return date.formatted(.dateTime.month(.wide).day())
    }

    private func load() async {
        await store.attempt {
            let found: Member = try await API.shared.get("/members/\(handle)")
            store.shelves[handle] = found.posts ?? []
            member = found
        }
    }

    private func mute(_ muted: Bool) {
        Task {
            await store.attempt {
                _ = try await API.shared.call(muted ? "DELETE" : "PUT", "/mutes/\(handle)")
                try await store.reload()
            }
            await load()
        }
    }
}
