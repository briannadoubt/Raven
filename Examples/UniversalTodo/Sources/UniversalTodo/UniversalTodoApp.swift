import SwiftUI

@main struct UniversalTodoApp: App {
    var body: some Scene { WindowGroup { TodoBoard() } }
}

private struct Todo: Identifiable, Sendable {
    let id: Int
    var title: String
}

struct TodoBoard: View {
    @State private var tasks = [
        Todo(id: 1, title: "Sketch the layout"), Todo(id: 2, title: "Test the interaction"),
        Todo(id: 3, title: "Ship the demo")
    ]
    @AppStorage("universal-todo.board-name") private var boardName = "Universal Todo"
    @State private var editingName = false
    @State private var nextID = 4
    @State private var draft = ""
    @State private var path: [Int] = []
    @FocusState private var editorFocused: Bool

    init() { _editorFocused = FocusState<Bool>() }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(boardName).font(.largeTitle.weight(.bold))
                    Button("Rename board") { editingName = true }
                        .sheet(isPresented: $editingName) {
                            BoardNameEditor(name: boardName) { boardName = $0 }
                        }
                    Text("ONE VIEW · TWO RUNTIMES").font(.caption.weight(.bold))
                    HStack {
                        TextField("New task", text: $draft)
                            .textFieldStyle(.roundedBorder)
                            .focused($editorFocused)
                            .onSubmit(add)
                            .accessibilityIdentifier("todo-editor")
                        Button("Add", action: add).accessibilityIdentifier("todo-add")
                    }
                    HStack {
                        Button("Focus editor") { editorFocused = true }.accessibilityIdentifier("todo-focus")
                        Spacer()
                        Button("Reverse order") { tasks.reverse() }.accessibilityIdentifier("todo-reverse")
                    }
                    HStack {
                        Button("Remove original") { tasks.removeAll { $0.id == 1 } }
                        Button("Restore original") {
                            if !tasks.contains(where: { $0.id == 1 }) {
                                tasks.append(Todo(id: 1, title: "Sketch the layout"))
                            }
                        }
                    }
                    ForEach(tasks) { task in
                        TodoRow(task: task) { path.append(task.id) }
                    }
                }
                .padding(24)
            }
            .navigationDestination(for: Int.self) { id in
                if let index = tasks.firstIndex(where: { $0.id == id }) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Task details").font(.title.weight(.bold))
                        Text(tasks[index].title).accessibilityIdentifier("todo-detail-title")
                        Button("Update title") {
                            guard let current = tasks.firstIndex(where: { $0.id == id }) else { return }
                            tasks[current].title += " ✓"
                        }.accessibilityIdentifier("todo-rename")
                        Button("Back to tasks") { if !path.isEmpty { path.removeLast() } }
                            .accessibilityIdentifier("todo-back")
                    }
                    .padding(24)
                }
            }
        }
    }

    private func add() {
        guard !draft.isEmpty else { return }
        tasks.insert(Todo(id: nextID, title: draft), at: 0)
        nextID += 1
        draft = ""
    }
}

private struct TodoRow: View {
    let task: Todo
    let open: @MainActor @Sendable () -> Void
    @State private var marked = false

    var body: some View {
        HStack {
            Button(marked ? "Done" : "Mark done") { marked.toggle() }
                .accessibilityIdentifier("todo-mark-\(task.id)")
            Spacer()
            Button(task.title, action: open).accessibilityIdentifier("todo-open-\(task.id)")
        }
        .padding(12)
    }
}

private struct BoardNameEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    let save: @MainActor (String) -> Void

    init(name: String, save: @escaping @MainActor (String) -> Void) {
        _name = State(initialValue: name)
        self.save = save
    }

    var body: some View {
        VStack {
            TextField("Board name", text: $name)
            Button("Save name") {
                Task { @MainActor in
                    await Task.yield()
                    save(name)
                    dismiss()
                }
            }
            .disabled(name.isEmpty)
        }
        .padding()
    }
}
