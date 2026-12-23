import AppKit
import AutopostCore
import SwiftUI

struct AutopostCommands: Commands {
    let store: LibraryStore
    let exporter: ExportController
    let editor: EditorSession

    @Environment(\.openWindow) private var openWindow
    @AppStorage(AppTheme.storageKey) private var theme = AppTheme.system
    @AppStorage(PhonePreviewView.shownKey) private var isPhoneShown = false

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Post") { store.createPost(startsRenaming: true) }
                .keyboardShortcut("n")
            Button("Add Photos…") { editor.importPhotos(in: store) }
                .keyboardShortcut("o")
            Button("Create Posts from Folders…") { store.createPosts(from: FileImport.choosePhotos(allowsFolders: true)) }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            Divider()
            Button("Restore from Backup…") { openWindow(id: WindowID.backups) }
        }

        // While typing in a text field, ⌘Z undoes the typing; everywhere else it undoes the last change to the library.
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") {
                if isEditingText { forward(Selector(("undo:"))) } else { store.undo() }
            }
            .keyboardShortcut("z")
            Button("Redo") {
                if isEditingText { forward(Selector(("redo:"))) } else { store.redo() }
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])
        }

        // Text fields keep normal copy and paste; elsewhere in the editor these act on the selected text box.
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") {
                if isEditingText || !editor.copySelectedBox(in: store, postID: selectedPostID) {
                    forward(#selector(NSText.cut(_:)))
                } else {
                    editor.deleteSelectedBox(in: store, postID: selectedPostID)
                }
            }
            .keyboardShortcut("x")
            Button("Copy") {
                if isEditingText {
                    forward(#selector(NSText.copy(_:)))
                } else if !editor.copySelectedBox(in: store, postID: selectedPostID) {
                    let ids = editor.photoID.map { Set([$0]) } ?? store.selectedPhotoIDs
                    if !store.copyProjectPhotos(ids, in: selectedPostID) { forward(#selector(NSText.copy(_:))) }
                }
            }
            .keyboardShortcut("c")
            Button("Paste") {
                if isEditingText {
                    forward(#selector(NSText.paste(_:)))
                } else if store.pasteProjectPhotos(in: selectedPostID, after: editor.photoID) {
                    editor.close()
                } else if editor.isOpen {
                    editor.paste(in: store, postID: selectedPostID)
                } else {
                    forward(#selector(NSText.paste(_:)))
                }
            }
            .keyboardShortcut("v")
            Button("Select All") { forward(#selector(NSText.selectAll(_:))) }
                .keyboardShortcut("a")
            Button("Delete") { deleteSelection() }
                .keyboardShortcut(.delete, modifiers: .command)
        }

        CommandMenu("Post") {
            Button("Export Post") { exportSelected(sendsViaAirDrop: false) }
                .keyboardShortcut("e")
            Button("Export and AirDrop…") { exportSelected(sendsViaAirDrop: true) }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Button("Show Exports in Finder") {
                if let post = store.selectedPost { exporter.revealExports(of: post, settings: store.library.export) }
            }
            Divider()
            Button("Duplicate Photos") {
                guard let postID = store.selectedPostID else { return }
                let ids = editor.photoID.map { Set([$0]) } ?? store.selectedPhotoIDs
                let copies = store.duplicatePhotos(ids, in: postID)
                if editor.isOpen, let first = copies.first { editor.open(first) }
            }
            .keyboardShortcut("d")
            .disabled(store.selectedPostID == nil || (editor.photoID == nil && store.selectedPhotoIDs.isEmpty) || editor.isCropping)
            // ⌘G and ⇧⌘G, as Lightroom's Group into Stack and Unstack.
            Button("Stack Photos") {
                if let id = store.selectedPostID { store.startStacking(in: id) }
            }
            .keyboardShortcut("g")
            .disabled(!canStartStacking)
            Button("Unstack") {
                if let id = store.selectedPostID, let photoID = stackToUnstack { store.unstackPhoto(photoID, in: id) }
            }
            .keyboardShortcut("g", modifiers: [.command, .shift])
            .disabled(stackToUnstack == nil)
            Divider()
            Button("Add Text Box") {
                if let id = store.selectedPostID { editor.addTextBox(in: store, postID: id) }
            }
            .keyboardShortcut("t")
            .disabled(!editor.isOpen)
            Divider()
            Button(isPhoneShown ? "Hide Phone Preview" : "Show Phone Preview") {
                withAnimation(PhonePreviewView.panelAnimation) { isPhoneShown.toggle() }
            }
            .keyboardShortcut("p", modifiers: [.command, .option])
        }

        CommandGroup(replacing: .help) {
            Button("Autopost Tour") { openWindow(id: WindowID.tour) }
        }

        CommandGroup(after: .toolbar) {
            Picker("Appearance", selection: $theme) {
                ForEach(AppTheme.allCases) { Text($0.label).tag($0) }
            }
        }
    }

    private var canStartStacking: Bool {
        // Stacks the selection, or starts picking photos for a stack when the selection can't be stacked yet.
        guard store.selectedPostID != nil, !editor.isOpen else { return false }
        return (store.selectedPost?.photos.count ?? 0) >= 2
    }

    /// The open photo in the editor, or the one selected photo in the grid, when it is a stack.
    private var stackToUnstack: Photo.ID? {
        guard let postID = store.selectedPostID else { return nil }
        let candidate = editor.photoID ?? (store.selectedPhotoIDs.count == 1 ? store.selectedPhotoIDs.first : nil)
        guard let candidate, store.photo(candidate, in: postID)?.isStack == true else { return nil }
        return candidate
    }

    // SwiftUI text fields and editors are backed by an NSText field editor while the cursor is in them.
    private var isEditingText: Bool {
        NSApp.keyWindow?.firstResponder is NSText
    }

    // Commands only run with a post selected in practice; the nil UUID matches nothing, so the box actions do nothing.
    private var selectedPostID: Post.ID {
        store.selectedPostID ?? UUID()
    }

    /// ⌘⌫ removes what is selected in the main window, the way Delete does. In a text field it keeps its usual
    /// meaning, deleting to the start of the line.
    private func deleteSelection() {
        if isEditingText {
            forward(#selector(NSResponder.deleteToBeginningOfLine(_:)))
        } else if !WindowID.isMain(NSApp.keyWindow) || editor.isCropping {
            return
        } else if editor.isOpen {
            editor.deleteSelection(in: store, postID: selectedPostID)
        } else {
            store.deleteSelection(isSidebarFocused: NSApp.keyWindow?.firstResponder is NSTableView)
        }
    }

    private func forward(_ action: Selector) {
        NSApp.sendAction(action, to: nil, from: nil)
    }

    private func exportSelected(sendsViaAirDrop: Bool) {
        guard let id = store.selectedPostID else { return }
        exporter.export(id, in: store, sendsViaAirDrop: sendsViaAirDrop)
    }
}
