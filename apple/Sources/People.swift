import SwiftUI

struct Friends: Codable { var friends: [Person] = []; var incoming: [Person] = []; var requested: [Person] = [] }
struct Line: Codable, Identifiable { let id: Int; let body: String; let mine: Bool; let photo: String? }
struct Thread: Codable { let messages: [Line] }
struct Chat: Codable, Identifiable {
    let with: Person; let words: String; let fresh: Bool
    var id: String { with.handle ?? "" }
}
struct Chats: Codable { let threads: [Chat] }

struct FriendsList: View {
    @Environment(Store.self) private var store
    @State private var people = Friends()
    @State private var handle = ""
    @State private var asked = false

    var body: some View {
        NavigationStack {
            List {
                Section("Add a friend") {
                    TextField("Their handle", text: $handle)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .submitLabel(.send)
                        .onSubmit(add)
                    if asked { Text("Asked. They have to say yes too.").foregroundStyle(.secondary) }
                }
                if !people.incoming.isEmpty {
                    Section("Asking you") {
                        ForEach(people.incoming, id: \.self) { p in
                            HStack {
                                Text(p.display)
                                Spacer()
                                Button("Say yes") { change("POST", p) }.buttonStyle(.borderedProminent)
                                Button("Not now") { change("DELETE", p) }.buttonStyle(.bordered)
                            }
                        }
                    }
                }
                Section("Friends") {
                    ForEach(people.friends, id: \.self) { p in
                        NavigationLink(p.display) { Conversation(person: p) }
                            .swipeActions {
                                Button("Unfriend", role: .destructive) { change("DELETE", p) }
                            }
                    }
                    if people.friends.isEmpty { Text("No friends here yet.").foregroundStyle(.secondary) }
                }
            }
            .navigationTitle("Friends")
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func load() async {
        await store.attempt { people = try await API.shared.get("/friends") }
    }

    private func change(_ method: String, _ p: Person) {
        Task {
            await store.attempt { _ = try await API.shared.call(method, "/friends/\(p.handle ?? "")") }
            await load()
        }
    }

    private func add() {
        let wanted = handle.trimmingCharacters(in: CharacterSet(charactersIn: " @")).lowercased()
        guard !wanted.isEmpty, let safe = wanted.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "_"))) else { return }
        Task {
            await store.attempt {
                _ = try await API.shared.call("POST", "/friends/\(safe)")
                handle = ""
                asked = true
                people = try await API.shared.get("/friends")
            }
        }
    }
}

struct ChatList: View {
    @Environment(Store.self) private var store
    @State private var chats: [Chat] = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(chats) { chat in
                    NavigationLink {
                        Conversation(person: chat.with)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(chat.with.display).font(.headline)
                            Text(chat.words).lineLimit(1).foregroundStyle(chat.fresh ? .primary : .secondary)
                        }
                    }
                }
                if chats.isEmpty { Text("No messages yet. Open a friend to write one.").foregroundStyle(.secondary) }
            }
            .navigationTitle("Chat")
            .refreshable { await load() }
            .onAppear { Task { await load() } }
        }
    }

    private func load() async {
        await store.attempt {
            let all: Chats = try await API.shared.get("/messages")
            chats = all.threads
        }
    }
}

struct Conversation: View {
    @Environment(Store.self) private var store
    let person: Person
    @State private var lines: [Line] = []
    @State private var words = ""
    @State private var sending = false

    private var path: String { "/messages/\(person.handle ?? "")" }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(lines) { line in
                    VStack(alignment: line.mine ? .trailing : .leading) {
                        if let photo = line.photo { Photo(id: photo, words: nil).frame(maxWidth: 240) }
                        if !line.body.isEmpty {
                            Text(line.body)
                                .padding(10)
                                .background(line.mine ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.quaternary), in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: line.mine ? .trailing : .leading)
                    .contextMenu {
                        if line.mine {
                            Button("Delete", role: .destructive) { remove(line) }
                        } else {
                            Menu("Report") { Reasons { report(line, $0) } }
                        }
                    }
                }
            }
            .padding()
        }
        .defaultScrollAnchor(.bottom)
        .safeAreaInset(edge: .bottom) {
            HStack {
                TextField("Message", text: $words, axis: .vertical).textFieldStyle(.roundedBorder)
                Button("Send", action: send)
                    .disabled(sending || words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
            .background(.bar)
        }
        .navigationTitle(person.display)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Looks again every few seconds while the chat is open; ends when it closes.
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func load() async {
        await store.attempt {
            let thread: Thread = try await API.shared.get(path)
            lines = thread.messages
        }
    }

    private func send() {
        sending = true
        Task {
            await store.attempt {
                _ = try await API.shared.call("POST", path, ["body": words])
                words = ""
            }
            await load()
            sending = false
        }
    }

    private func remove(_ line: Line) {
        Task {
            await store.attempt { _ = try await API.shared.call("DELETE", "\(path)/\(line.id)") }
            await load()
        }
    }

    private func report(_ line: Line, _ reason: String) {
        Task { await store.attempt { _ = try await API.shared.call("POST", "/reports", ["kind": "message", "id": line.id, "reason": reason]) } }
    }
}

struct Reasons: View {
    let pick: (String) -> Void
    private let all = [("cruelty", "Cruel or threatening"), ("minors", "Sexual, involving a child"), ("private", "Someone's private things"), ("spam", "Selling or spam"), ("pretending", "Pretending to be someone"), ("other", "Something else")]

    var body: some View {
        ForEach(all, id: \.0) { code, label in
            Button(label) { pick(code) }
        }
    }
}
