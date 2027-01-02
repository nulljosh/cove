import SwiftUI

struct CoveGroup: Codable, Identifiable, Hashable { let id: Int; let name: String }
struct GroupAsk: Codable, Identifiable { let id: Int; let name: String; let from: Person }
struct MyGroups: Codable { var groups: [CoveGroup] = []; var invites: [GroupAsk] = [] }
struct GroupDetail: Decodable {
    let name: String; let quiet: Bool?; let members: [Person]; let invited: [Person]
    let posts: [Post]; let more: Bool
}

struct GroupsList: View {
    @Environment(Store.self) private var store
    @State private var mine = MyGroups()
    @State private var name = ""
    @State private var showing = CoveApp.opens("group") // only shots.sh

    var body: some View {
        NavigationStack {
            List {
                if !mine.invites.isEmpty {
                    Section("Asking you") {
                        ForEach(mine.invites) { ask in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(ask.name).font(.headline)
                                Text("From \(ask.from.display)").font(.caption).foregroundStyle(.secondary)
                                HStack {
                                    Button("Join") { join(ask) }.buttonStyle(.borderedProminent)
                                    Button("Not now") { decline(ask) }.buttonStyle(.bordered)
                                }
                            }
                        }
                    }
                }
                Section("Your groups") {
                    ForEach(mine.groups) { group in
                        NavigationLink(group.name) { GroupPage(group: group) }
                    }
                    if mine.groups.isEmpty { Text("No groups yet.").foregroundStyle(.secondary) }
                }
                Section("Start a group") {
                    TextField("Its name", text: $name).submitLabel(.done).onSubmit(start)
                }
            }
            .navigationTitle("Groups")
            .navigationDestination(isPresented: $showing) { GroupPage(group: CoveGroup(id: 1, name: "Flats walkers")) }
            .refreshable { await load() }
            .onAppear { Task { await load() } }
        }
    }

    private func load() async {
        await store.attempt { mine = try await API.shared.get("/groups") }
    }

    private func join(_ ask: GroupAsk) {
        Task {
            await store.attempt { _ = try await API.shared.call("POST", "/groups/\(ask.id)/join"); try await store.reload() }
            await load()
        }
    }

    private func decline(_ ask: GroupAsk) {
        Task {
            await store.attempt {
                let me: Me = try await API.shared.get("/me")
                _ = try await API.shared.call("DELETE", "/groups/\(ask.id)/members/\(me.handle ?? "")")
            }
            await load()
        }
    }

    private func start() {
        let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return }
        Task {
            await store.attempt { _ = try await API.shared.call("POST", "/groups", ["name": wanted]); name = "" }
            await load()
        }
    }
}

struct GroupPage: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let group: CoveGroup
    @State private var detail: GroupDetail?
    @State private var friends: [Person] = []
    @State private var writing = false
    @State private var leaving = false

    private var shelf: String { "group \(group.id)" }

    var body: some View {
        List {
            if let detail {
                VStack(alignment: .leading, spacing: 6) {
                    Text(detail.members.map(\.display).formatted(.list(type: .and))).font(.subheadline).foregroundStyle(.secondary)
                    if !detail.invited.isEmpty {
                        Text("Asked: \(detail.invited.map(\.display).formatted(.list(type: .and)))").font(.caption).foregroundStyle(.secondary)
                    }
                }
                ForEach(store.shelves[shelf] ?? []) { PostRow(post: $0) }
                if (store.shelves[shelf] ?? []).isEmpty { Text("Nothing posted here yet.").foregroundStyle(.secondary) }
                else if detail.more { Link("Older posts on the web", destination: URL(string: "https://cove.jaybulb.com/#/g/\(group.id)")!) }
            }
        }
        .listStyle(.plain)
        .navigationTitle(detail?.name ?? group.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { writing = true } label: { Label("Write to this group", systemImage: "square.and.pencil") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Menu("Invite a friend") {
                        ForEach(outsiders, id: \.self) { p in Button(p.display) { invite(p) } }
                    }
                    Button(detail?.quiet == true ? "Show in Home" : "Hide from Home") { hush(detail?.quiet == true) }
                    Button("Leave group", role: .destructive) { leaving = true }
                } label: { Label("Group", systemImage: "ellipsis.circle") }
            }
        }
        .confirmationDialog("Leave \(group.name)?", isPresented: $leaving, titleVisibility: .visible) {
            Button("Leave", role: .destructive) { leave() }
        }
        .sheet(isPresented: $writing, onDismiss: { Task { await load() } }) { Write(group: group.id) }
        .refreshable { await load() }
        .task { await load() }
    }

    private var outsiders: [Person] {
        let there = Set(((detail?.members ?? []) + (detail?.invited ?? [])).compactMap(\.handle))
        return friends.filter { !there.contains($0.handle ?? "") }
    }

    private func load() async {
        await store.attempt {
            let found: GroupDetail = try await API.shared.get("/groups/\(group.id)")
            store.shelves[shelf] = found.posts
            detail = found
            let people: Friends = try await API.shared.get("/friends")
            friends = people.friends
        }
    }

    private func invite(_ p: Person) {
        Task {
            await store.attempt { _ = try await API.shared.call("POST", "/groups/\(group.id)/members/\(p.handle ?? "")") }
            await load()
        }
    }

    private func hush(_ quiet: Bool) {
        Task {
            await store.attempt {
                _ = try await API.shared.call(quiet ? "DELETE" : "PUT", "/groups/\(group.id)/quiet")
                try await store.reload()
            }
            await load()
        }
    }

    private func leave() {
        Task {
            await store.attempt {
                let me: Me = try await API.shared.get("/me")
                _ = try await API.shared.call("DELETE", "/groups/\(group.id)/members/\(me.handle ?? "")")
                try await store.reload()
                dismiss()
            }
        }
    }
}
