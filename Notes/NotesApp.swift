import SwiftUI
import Foundation
import Combine

struct Note: Identifiable, Codable {
    var id = UUID()
    var title = ""
    var body = ""
    var modified = Date()
}
@MainActor final class NotesStore: ObservableObject {
    @Published var notes: [Note] = [] { didSet { save() } }
    private let key = "humam.notes.v1"
    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([Note].self, from: data) { notes = decoded }
    }
    private func save() {
        if let data = try? JSONEncoder().encode(notes) { UserDefaults.standard.set(data, forKey: key) }
    }
}
@main struct NotesApp: App {
    @StateObject private var store = NotesStore()
    var body: some Scene { WindowGroup { NotesHome().environmentObject(store) } }
}
struct NotesHome: View {
    @EnvironmentObject private var store: NotesStore
    @State private var path = NavigationPath()
    @State private var search = ""
    private var visibleNotes: [Note] {
        store.notes.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.body.localizedCaseInsensitiveContains(search) }
            .sorted { $0.modified > $1.modified }
    }
    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(visibleNotes) { note in
                    NavigationLink(value: note.id) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(note.title.isEmpty ? "New Note" : note.title).font(.headline)
                            Text(note.body.isEmpty ? "No additional text" : note.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            Text(note.modified, style: .date).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                }.onDelete { offsets in
                    let ids = Set(offsets.map { visibleNotes[$0].id })
                    store.notes.removeAll { ids.contains($0.id) }
                }
            }
            .overlay { if visibleNotes.isEmpty { ContentUnavailableView(search.isEmpty ? "No Notes" : "No Results", systemImage: "note.text", description: Text(search.isEmpty ? "Tap the compose button to add a note." : "Try another search.")) } }
            .navigationTitle("Notes")
            .searchable(text: $search)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let note = Note()
                        store.notes.append(note)
                        path.append(note.id)
                    } label: { Image(systemName: "square.and.pencil") }
                    .accessibilityLabel("New note")
                }
            }
            .navigationDestination(for: UUID.self) { id in NoteEditor(id: id) }
        }.tint(.orange)
    }
}
struct NoteEditor: View {
    @EnvironmentObject private var store: NotesStore
    let id: UUID
    private func binding(_ keyPath: WritableKeyPath<Note, String>) -> Binding<String> {
        Binding(get: { store.notes.first(where: { $0.id == id })?[keyPath: keyPath] ?? "" }, set: { value in
            guard let index = store.notes.firstIndex(where: { $0.id == id }) else { return }
            var note = store.notes[index]
            note[keyPath: keyPath] = value
            note.modified = Date()
            store.notes[index] = note
        })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Title", text: binding(\.title)).font(.largeTitle.bold())
            TextEditor(text: binding(\.body)).font(.body)
        }.padding().navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let note = store.notes.first(where: { $0.id == id }) {
                    ShareLink(item: note.title + "\n\n" + note.body)
                }
            }
        }
    }
}
