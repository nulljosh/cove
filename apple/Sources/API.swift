import Foundation
import Security

struct Person: Codable, Hashable {
    let handle: String?; let name: String?
    var display: String { name ?? handle ?? "Someone" }
}
struct Reply: Codable, Identifiable { let id: Int; let body: String; let author: Person; let mine: Bool }
struct Post: Codable, Identifiable {
    let id: Int; let body: String; let at: Double; let author: Person; let mine: Bool
    let liked: Bool; let likedBy: [Person]; let replies: [Reply]; let photos: [String]
    let photoWords: [String: String]?
    let group: CoveGroup?
}
struct Feed: Codable { let posts: [Post]; let more: Bool }
struct Me: Codable { let new: Bool?; let handle: String?; let name: String? }
struct Problem: LocalizedError { let errorDescription: String?; var status = 0 }

/// The sign-in tokens, kept in the Keychain and nowhere else.
enum Vault {
    private static let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "cove", kSecAttrAccount: "session"]
    static func save(_ data: Data?) {
        SecItemDelete(query as CFDictionary)
        guard let data else { return }
        var add = query
        add[kSecValueData] = data
        add[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
    static func load() -> Data? {
        var get = query
        get[kSecReturnData] = true
        var out: CFTypeRef?
        return SecItemCopyMatching(get as CFDictionary, &out) == errSecSuccess ? out as? Data : nil
    }
}

actor API {
    static let shared = API()
    private struct Session: Codable { let access_token: String; let refresh_token: String }
    private var session = Vault.load().flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    private var refreshing: Task<Void, Error>?
    private let auth = "https://api.jaybulb.com"
    private var cove = "https://cove.jaybulb.com/api"

#if DEBUG
    // For screenshots only (shots.sh): talk to dev.mjs as a made-up person. Not in the store build.
    private init() {
        let env = ProcessInfo.processInfo.environment
        guard let local = env["COVE_LOCAL"] else { return }
        cove = local + "/api"
        session = env["COVE_TOKEN"].map { Session(access_token: $0, refresh_token: "none") }
    }
#endif

    var signedIn: Bool { session != nil }
    func signOut() { session = nil; Vault.save(nil) }

    func signIn(email: String, password: String) async throws {
        try await token("password", ["email": email, "password": password])
    }

    private func token(_ grant: String, _ body: [String: String]) async throws {
        let data = try await send("POST", "\(auth)/auth/token?grant_type=\(grant)", json: body, bearer: nil)
        session = try JSONDecoder().decode(Session.self, from: data)
        Vault.save(data)
    }

    // One refresh at a time: a refresh token works once.
    private func refresh() async throws {
        if let refreshing { return try await refreshing.value }
        guard let old = session?.refresh_token else { throw Problem(errorDescription: "Sign in again.", status: 401) }
        let task = Task { try await token("refresh_token", ["refresh_token": old]) }
        refreshing = task
        defer { refreshing = nil }
        try await task.value
    }

    func call(_ method: String, _ path: String, _ body: [String: Any]? = nil) async throws -> Data {
        do {
            return try await send(method, cove + path, json: body, bearer: session?.access_token)
        } catch let problem as Problem where problem.status == 401 {
            try await refresh()
            return try await send(method, cove + path, json: body, bearer: session?.access_token)
        }
    }

    /// A photo goes up as plain JPEG bytes and comes back as an id to put on a post.
    func upload(_ jpeg: Data) async throws -> String {
        struct Saved: Decodable { let id: String }
        func once() async throws -> Data { try await send("POST", cove + "/photos", raw: jpeg, bearer: session?.access_token) }
        do { return try JSONDecoder().decode(Saved.self, from: await once()).id }
        catch let problem as Problem where problem.status == 401 {
            try await refresh()
            return try JSONDecoder().decode(Saved.self, from: await once()).id
        }
    }

    func get<T: Decodable>(_ path: String) async throws -> T {
        try JSONDecoder().decode(T.self, from: await call("GET", path))
    }

    private func send(_ method: String, _ url: String, json: [String: Any]? = nil, raw: Data? = nil, bearer: String?) async throws -> Data {
        var request = URLRequest(url: URL(string: url)!)
        request.httpMethod = method
        if let bearer { request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        if let json {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        if let raw {
            request.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
            request.httpBody = raw
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let said = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw Problem(errorDescription: said ?? "Cove isn't answering. Try again.", status: status)
        }
        return data
    }
}
