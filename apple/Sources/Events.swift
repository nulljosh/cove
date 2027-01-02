import SwiftUI

struct Event: Codable, Identifiable {
    let id: Int; let title: String; let place: String; let note: String; let at: Double
    let host: Person; let mine: Bool; let answer: String?; let going: [Person]; let maybe: [Person]
}
struct Events: Codable { let events: [Event] }

struct EventsList: View {
    @Environment(Store.self) private var store
    @State private var events: [Event] = []
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(events) { e in row(e) }
                if loaded && events.isEmpty { Text("Nothing coming up.").foregroundStyle(.secondary) }
                Link("Plan something on the web", destination: URL(string: "https://cove.jaybulb.com/#/e/new")!)
            }
            .navigationTitle("Events")
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func row(_ e: Event) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(e.title).font(.headline)
            Text(Date(timeIntervalSince1970: e.at / 1000), format: .dateTime.weekday().month().day().hour().minute())
            if !e.place.isEmpty { Text(e.place) }
            if !e.note.isEmpty { Text(e.note).foregroundStyle(.secondary) }
            Text(e.mine ? "You're hosting" : "From \(e.host.display)").font(.caption).foregroundStyle(.secondary)
            if !e.going.isEmpty { Text("Going: \(e.going.map(\.display).formatted(.list(type: .and)))").font(.caption).foregroundStyle(.secondary) }
            if !e.maybe.isEmpty { Text("Maybe: \(e.maybe.map(\.display).formatted(.list(type: .and)))").font(.caption).foregroundStyle(.secondary) }
            if !e.mine {
                HStack {
                    choice(e, "yes", "Going")
                    choice(e, "maybe", "Maybe")
                    choice(e, "no", "Can't")
                }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private func choice(_ e: Event, _ answer: String, _ label: String) -> some View {
        let button = Button(label) {
            Task {
                await store.attempt { _ = try await API.shared.call("POST", "/events/\(e.id)/answer", ["answer": answer]) }
                await load()
            }
        }
        if e.answer == answer { button.buttonStyle(.borderedProminent).accessibilityAddTraits(.isSelected) }
        else { button.buttonStyle(.bordered) }
    }

    private func load() async {
        await store.attempt {
            let found: Events = try await API.shared.get("/events")
            events = found.events
            loaded = true
        }
    }
}
