import SwiftUI

/// A notebook's name, a short description and a cover color.
struct NotebookEditView: View {
    @Bindable var notebook: Notebook
    /// Other notebooks' names, so two can't share one.
    let otherNames: [String]
    /// A notebook being made: the name starts empty, and Cancel takes it away again.
    var isNew = false
    @FocusState private var nameFocused: Bool
    var onCancelNew: () -> Void = {}
    /// Moves the notebook to the Wastebasket (its poems stay in All poems). Not offered for a new notebook.
    var onDelete: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var blurb = ""
    @State private var cover = ""

    static let blurbLimit = 140

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name", text: $name, prompt: Text("Name").foregroundStyle(Color.lnSecondary))
                        .focused($nameFocused)
                        .accessibilityIdentifier("notebookName")
                }
                Section {
                    TextField("Description", text: $blurb,
                              prompt: Text("A line about what goes here").foregroundStyle(Color.lnSecondary),
                              axis: .vertical)
                        .lineLimit(2...5)
                        .accessibilityIdentifier("notebookBlurb")
                        .onChange(of: blurb) {
                            if blurb.count > Self.blurbLimit { blurb = String(blurb.prefix(Self.blurbLimit)) }
                        }
                } header: {
                    Text("Description")
                } footer: {
                    // The count shows only when it's close to the limit.
                    Text(blurb.count > 100 ? "\(blurb.count) of \(Self.blurbLimit) characters. Shown under the notebook’s name."
                                           : "Shown under the notebook’s name.")
                }
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 12)], spacing: 12) {
                        coverChoice("", title: "None", color: .clear)
                        ForEach(NotebookCover.allCases) { c in coverChoice(c.rawValue, title: c.title, color: c.color) }
                    }
                    .padding(.vertical, 6)
                } header: {
                    Text("Cover")
                }
                if !isNew, let onDelete {
                    Section {
                        Button("Delete this notebook", role: .destructive) {
                            dismiss()
                            onDelete()
                        }
                        .accessibilityIdentifier("deleteNotebook")
                    } footer: {
                        Text("Its poems stay in All poems. The notebook waits in the Wastebasket for 30 days.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lnGround)
            .navigationTitle(isNew ? "New notebook" : "Edit notebook")
            // A new notebook is finished with Done or taken away with Cancel, never left half-made by a swipe.
            .interactiveDismissDisabled(isNew)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if isNew { onCancelNew() }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("notebookDone")
                }
            }
            .onAppear {
                name = isNew ? "" : notebook.name
                blurb = notebook.blurb
                cover = NotebookCover.named(notebook.coverName)?.rawValue ?? ""
            }
            .task {
                // A new notebook opens ready for its name.
                guard isNew else { return }
                try? await Task.sleep(for: .milliseconds(500))
                nameFocused = true
            }
        }
    }

    private func coverChoice(_ value: String, title: String, color: Color) -> some View {
        let selected = cover == value
        return Button { cover = value } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: Radius.control)
                    .fill(color)
                    .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(selected ? Color.lnText : Color.lnBorder,
                                                                             lineWidth: selected ? 3 : 1))
                    .overlay {
                        if selected { Image(systemName: "checkmark").font(.headline).foregroundStyle(Color.lnText) }
                    }
                    .frame(height: 44)
                Text(title).font(.footnote).foregroundStyle(Color.lnText)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title == "None" ? "No cover color" : "\(title) cover")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func save() {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !typed.isEmpty && typed != notebook.name {
            notebook.name = NotebookView.uniqueName(typed, among: otherNames)
        }
        notebook.blurb = blurb.trimmingCharacters(in: .whitespacesAndNewlines)
        notebook.coverName = cover
        dismiss()
    }
}
