import PhotosUI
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
    @State private var news = CoveApp.opens("news")
    @State private var visiting = CoveApp.opens("person")

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.posts) { PostRow(post: $0) }
                if store.more {
                    Button("Older posts") { Task { await store.older() } }
                } else {
                    Text(store.posts.isEmpty ? "It's quiet in here. Add a friend on the Friends tab." : "You're all caught up.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .listStyle(.plain)
            .refreshable { await store.attempt { try await store.reload() } }
            .navigationTitle("Cove")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Link("More on the web", destination: URL(string: "https://cove.jaybulb.com")!)
                        Link("Rules", destination: URL(string: "https://cove.jaybulb.com/rules")!)
                        Link("Privacy", destination: URL(string: "https://cove.jaybulb.com/privacy")!)
                        Button("Sign out", role: .destructive) { Task { await store.leave() } }
                    } label: { Label("Menu", systemImage: "line.3.horizontal") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { news = true } label: { Label("News", systemImage: "bell") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { writing = true } label: { Label("Write a post", systemImage: "square.and.pencil") }
                }
            }
            .sheet(isPresented: $writing) { Write() }
            .sheet(isPresented: $news) { NewsList() }
            // Only opened by shots.sh, with its made-up Ben.
            .sheet(isPresented: $visiting) { Visit(person: Person(handle: "ben", name: "Ben Okafor")) }
        }
    }
}

/// A person page in a sheet, reached by tapping their name.
struct Visit: View {
    @Environment(\.dismiss) private var dismiss
    let person: Person

    var body: some View {
        NavigationStack {
            PersonPage(person: person)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct Write: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var group: Int?
    @State private var text = ""
    @State private var sending = false
    @State private var chosen: [PhotosPickerItem] = []
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading) {
                TextEditor(text: $text)
                    .focused($focused)
                    .accessibilityLabel("Write a post")
                PhotosPicker(selection: $chosen, maxSelectionCount: 4, matching: .images) {
                    Label(chosen.isEmpty ? "Add photos" : "Change photos (\(chosen.count) picked)", systemImage: "photo")
                }
            }
                .padding()
                .navigationTitle("New post")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Post") {
                            sending = true
                            Task {
                                await store.attempt {
                                    var photos: [String] = []
                                    for item in chosen {
                                        guard let data = try await item.loadTransferable(type: Data.self), let jpeg = UIImage(data: data)?.smallJPEG() else { throw Problem(errorDescription: "One of those photos couldn't be read.") }
                                        photos.append(try await API.shared.upload(jpeg))
                                    }
                                    var post: [String: Any] = ["body": text, "photos": photos]
                                    if let group { post["group"] = group }
                                    _ = try await API.shared.call("POST", "/posts", post)
                                    dismiss()
                                    try await store.reload()
                                }
                                sending = false
                            }
                        }
                        .disabled(sending || (chosen.isEmpty && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                    }
                }
                .onAppear { focused = true }
        }
    }
}

struct PostRow: View {
    @Environment(Store.self) private var store
    let post: Post
    var onTheirPage = false
    @State private var visiting = false
    @State private var reply = ""
    @State private var blocking = false
    @State private var deleting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading) {
                    if onTheirPage {
                        Text(post.author.display).font(.headline)
                    } else {
                        Button { visiting = true } label: { Text(post.author.display).font(.headline).foregroundStyle(Color.primary) }
                            .buttonStyle(.borderless)
                    }
                    Text(Date(timeIntervalSince1970: post.at / 1000), format: .relative(presentation: .named))
                        .font(.caption).foregroundStyle(.secondary)
                    if let group = post.group { Text("in \(group.name)").font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                if post.mine { own } else { safety }
            }
            if !post.body.isEmpty { Text(post.body) }
            ForEach(post.photos, id: \.self) { Photo(id: $0, words: post.photoWords?[$0]) }
            Button {
                Task { await store.change(post.id, post.liked ? "DELETE" : "POST", "/posts/\(post.id)/like") }
            } label: { Label(post.liked ? "Liked" : "Like", systemImage: post.liked ? "heart.fill" : "heart") }
            .buttonStyle(.borderless)
            if !post.likedBy.isEmpty {
                Text(post.likedBy.map(\.display).formatted(.list(type: .and))).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(post.replies) { r in
                Text("\(Text(r.author.display).bold()) \(r.body)").font(.subheadline)
                    .contextMenu {
                        if r.mine || post.mine {
                            Button("Delete reply", systemImage: "trash", role: .destructive) {
                                Task { await store.change(post.id, "DELETE", "/posts/\(post.id)/replies/\(r.id)") }
                            }
                        }
                        if !r.mine { Reasons { reason in Task { await report("reply", r.id, reason) } } }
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
        .confirmationDialog("Block \(post.author.display)? Neither of you will see the other.", isPresented: $blocking, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                Task {
                    await store.attempt {
                        _ = try await API.shared.call("POST", "/blocks/\(post.author.handle ?? "")")
                        try await store.reload()
                        store.shelves = store.shelves.mapValues { $0.filter { $0.author.handle != post.author.handle } }
                    }
                }
            }
        }
        .sheet(isPresented: $visiting) { Visit(person: post.author) }
    }

    private var own: some View {
        Menu {
            Button("Delete post", systemImage: "trash", role: .destructive) { deleting = true }
        } label: { Label("Your post", systemImage: "ellipsis").labelStyle(.iconOnly) }
        .buttonStyle(.borderless)
        .confirmationDialog("Delete this post? It's gone for good.", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await store.remove(post.id) } }
        }
    }

    private var safety: some View {
        Menu {
            Menu("Report post") { Reasons { reason in Task { await report("post", post.id, reason) } } }
            Button("Block", role: .destructive) { blocking = true }
        } label: { Label("Report or block", systemImage: "ellipsis").labelStyle(.iconOnly) }
        .buttonStyle(.borderless)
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

extension UIImage {
    /// Redrawn smaller before it leaves the phone, which also drops where and when it was taken.
    func smallJPEG(longest: CGFloat = 1600) -> Data? {
        let scale = min(1, longest / max(size.width, size.height, 1))
        let new = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: new, format: format).jpegData(withCompressionQuality: 0.82) { _ in
            draw(in: CGRect(origin: .zero, size: new))
        }
    }
}
