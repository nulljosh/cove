import SwiftUI

struct Door: View {
    @Environment(Store.self) private var store
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Email", text: $email)
                        .textContentType(.username).keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Password", text: $password).textContentType(.password)
                } footer: {
                    Text("A quiet place for the people you actually know.")
                }
                Button("Sign in") {
                    busy = true
                    Task {
                        await store.attempt {
                            do { try await API.shared.signIn(email: email, password: password) }
                            catch { throw Problem(errorDescription: error.localizedDescription) }
                            try await store.enter()
                        }
                        busy = false
                    }
                }
                .disabled(busy || email.isEmpty || password.isEmpty)
                Link("New here? Make an account", destination: URL(string: "https://cove.jaybulb.com")!)
                Link("Rules", destination: URL(string: "https://cove.jaybulb.com/rules")!)
                Link("Privacy", destination: URL(string: "https://cove.jaybulb.com/privacy")!)
            }
            .navigationTitle("Cove")
        }
    }
}

struct Welcome: View {
    @Environment(Store.self) private var store
    @State private var name = ""
    @State private var handle = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Your name", text: $name).textContentType(.name)
                TextField("Handle", text: $handle).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Come in") {
                    Task {
                        await store.attempt {
                            _ = try await API.shared.call("PUT", "/me", ["name": name, "handle": handle])
                            try await store.enter()
                        }
                    }
                }
                .disabled(name.isEmpty || handle.isEmpty)
            }
            .navigationTitle("Welcome")
        }
    }
}

struct Home: View {
    @Environment(Store.self) private var store
    @State private var writing = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.posts) { PostRow(post: $0) }
                if store.more {
                    Button("Older posts") { Task { await store.older() } }
                } else {
                    Text(store.posts.isEmpty ? "It's quiet in here. Find friends on cove.jaybulb.com." : "You're all caught up.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .listStyle(.plain)
            .refreshable { await store.attempt { try await store.reload() } }
            .navigationTitle("Cove")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Link("Friends and more", destination: URL(string: "https://cove.jaybulb.com")!)
                        Link("Rules", destination: URL(string: "https://cove.jaybulb.com/rules")!)
                        Link("Privacy", destination: URL(string: "https://cove.jaybulb.com/privacy")!)
                        Button("Sign out", role: .destructive) { Task { await store.leave() } }
                    } label: { Label("Menu", systemImage: "line.3.horizontal") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { writing = true } label: { Label("Write a post", systemImage: "square.and.pencil") }
                }
            }
            .sheet(isPresented: $writing) { Write() }
        }
    }
}

struct Write: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var sending = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .focused($focused)
                .padding()
                .accessibilityLabel("Write a post")
                .navigationTitle("New post")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Post") {
                            sending = true
                            Task {
                                await store.attempt {
                                    _ = try await API.shared.call("POST", "/posts", ["body": text])
                                    dismiss()
                                    try await store.reload()
                                }
                                sending = false
                            }
                        }
                        .disabled(sending || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onAppear { focused = true }
        }
    }
}

struct PostRow: View {
    @Environment(Store.self) private var store
    let post: Post
    @State private var reply = ""
    @State private var blocking = false

    private func name(_ p: Person) -> String { p.name ?? p.handle ?? "Someone" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading) {
                    Text(name(post.author)).font(.headline)
                    Text(Date(timeIntervalSince1970: post.at / 1000), format: .relative(presentation: .named))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !post.mine { safety }
            }
            if !post.body.isEmpty { Text(post.body) }
            ForEach(post.photos, id: \.self) { Photo(id: $0, words: post.photoWords?[$0]) }
            Button {
                Task { await store.change(post.id, post.liked ? "DELETE" : "POST", "/posts/\(post.id)/like") }
            } label: { Label(post.liked ? "Liked" : "Like", systemImage: post.liked ? "heart.fill" : "heart") }
            .buttonStyle(.borderless)
            if !post.likedBy.isEmpty {
                Text(post.likedBy.map(name).formatted(.list(type: .and))).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(post.replies) { r in
                Text("\(Text(name(r.author)).bold()) \(r.body)").font(.subheadline)
                    .contextMenu {
                        if !r.mine { reasons { reason in await report("reply", r.id, reason) } }
                    }
            }
            TextField("Write a reply", text: $reply)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.send)
                .onSubmit {
                    let words = reply.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !words.isEmpty else { return }
                    Task {
                        await store.change(post.id, "POST", "/posts/\(post.id)/replies", ["body": words])
                        if store.error == nil { reply = "" }
                    }
                }
        }
        .padding(.vertical, 6)
        .confirmationDialog("Block \(name(post.author))? Neither of you will see the other.", isPresented: $blocking, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                Task {
                    await store.attempt {
                        _ = try await API.shared.call("POST", "/blocks/\(post.author.handle ?? "")")
                        try await store.reload()
                    }
                }
            }
        }
    }

    private var safety: some View {
        Menu {
            Menu("Report post") { reasons { reason in await report("post", post.id, reason) } }
            Button("Block", role: .destructive) { blocking = true }
        } label: { Label("Report or block", systemImage: "ellipsis").labelStyle(.iconOnly) }
        .buttonStyle(.borderless)
    }

    private func reasons(_ send: @escaping (String) async -> Void) -> some View {
        ForEach([("cruelty", "Cruel or threatening"), ("minors", "Sexual, involving a child"), ("private", "Someone's private things"), ("spam", "Selling or spam"), ("pretending", "Pretending to be someone"), ("other", "Something else")], id: \.0) { code, label in
            Button(label) { Task { await send(code) } }
        }
    }

    private func report(_ kind: String, _ id: Int, _ reason: String) async {
        await store.attempt { _ = try await API.shared.call("POST", "/reports", ["kind": kind, "id": id, "reason": reason]) }
    }
}

/// Photos need the sign-in token, so a plain image link can't fetch them.
struct Photo: View {
    let id: String
    let words: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFit() }
            else { Rectangle().fill(.quaternary).aspectRatio(4 / 3, contentMode: .fit) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityLabel(words ?? "Photo")
        .task(id: id) { image = (try? await API.shared.call("GET", "/photos/\(id)")).flatMap(UIImage.init) }
    }
}
