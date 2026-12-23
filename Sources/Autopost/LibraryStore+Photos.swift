import AppKit
import AutopostCore
import Foundation

/// Adding, moving, reordering and removing the photos of a post.
extension LibraryStore {
    /// "1 photo", "3 photos".
    static func photoCount(_ count: Int) -> String {
        count == 1 ? "1 photo" : "\(count) photos"
    }

    func addPhotos(_ urls: [URL], to id: Post.ID, before target: Photo.ID? = nil) {
        let photos = FileImport.photoURLs(in: urls).map { Photo(url: $0) }
        guard !photos.isEmpty, let post = post(id) else { return }
        asOneUndoStep {
            update(id) { post in
                let index = target.flatMap { target in post.photos.firstIndex { $0.id == target } } ?? post.photos.endIndex
                post.photos.insert(contentsOf: photos, at: index)
            }
        }
        toast = Toast(message: "Added \(Self.photoCount(photos.count)) to “\(post.name)”", systemImage: "photo.badge.plus")
    }

    func addPhotosToSelectedPost(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        if let id = selectedPostID {
            addPhotos(urls, to: id)
        } else {
            createPost(photos: FileImport.photoURLs(in: urls))
        }
    }

    static let projectPasteboardType = NSPasteboard.PasteboardType("\(AppIdentity.bundleID).projectPhotos")

    @discardableResult
    func copyProjectPhotos(_ ids: Set<Photo.ID>, in postID: Post.ID) -> Bool {
        guard let post = post(postID) else { return false }
        let photos = post.photos.filter { ids.contains($0.id) }
        guard !photos.isEmpty, let data = try? JSONEncoder().encode(photos) else { return false }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(data, forType: Self.projectPasteboardType)
        return true
    }

    var hasCopiedProjectPhotos: Bool {
        NSPasteboard.general.data(forType: Self.projectPasteboardType) != nil
    }

    @discardableResult
    func pasteProjectPhotos(in postID: Post.ID, after target: Photo.ID? = nil) -> Bool {
        guard post(postID) != nil,
              let data = NSPasteboard.general.data(forType: Self.projectPasteboardType),
              let photos = try? JSONDecoder().decode([Photo].self, from: data), !photos.isEmpty else { return false }
        let copies = photos.map { $0.duplicated() }
        asOneUndoStep {
            update(postID) { post in
                let index = target.flatMap { id in post.photos.firstIndex { $0.id == id } }.map { $0 + 1 } ?? post.photos.endIndex
                post.photos.insert(contentsOf: copies, at: index)
            }
        }
        selectedPhotoIDs = Set(copies.map(\.id))
        toast = Toast(message: "Pasted \(Self.photoCount(copies.count))", systemImage: "doc.on.clipboard", undoDepth: undoDepth)
        return true
    }

    /// Makes independent project entries using the same source files, in carousel order beside their originals.
    @discardableResult
    func duplicatePhotos(_ ids: Set<Photo.ID>, in postID: Post.ID) -> [Photo.ID] {
        guard let post = post(postID) else { return [] }
        let originals = post.photos.filter { ids.contains($0.id) }
        guard !originals.isEmpty else { return [] }
        let copies = originals.map { $0.duplicated() }
        let byOriginal = Dictionary(uniqueKeysWithValues: zip(originals.map(\.id), copies))
        asOneUndoStep {
            update(postID) { post in
                post.photos = post.photos.flatMap { photo in
                    byOriginal[photo.id].map { [photo, $0] } ?? [photo]
                }
            }
        }
        selectedPhotoIDs = Set(copies.map(\.id))
        toast = Toast(message: "Duplicated \(Self.photoCount(copies.count))", systemImage: "plus.square.on.square", undoDepth: undoDepth)
        return copies.map(\.id)
    }

    /// Splits a drop into project entries to move and files from Finder to import.
    func splitDrop(_ urls: [URL], on post: Post) -> (moving: Set<Photo.ID>, newFiles: [URL]) {
        let dragged = Set(urls.compactMap(Photo.projectPhotoID(from:))).intersection(post.photos.map(\.id))
        let carriesSelection = !dragged.isEmpty && dragged.isSubset(of: selectedPhotoIDs)
        return (carriesSelection ? selectedPhotoIDs : dragged, urls.filter(\.isFileURL))
    }

    /// Moves photos to another place in the same post, keeping their order, in front of `target` or to the end.
    func reorderPhotos(_ ids: Set<Photo.ID>, in postID: Post.ID, before target: Photo.ID?) {
        if let target, ids.contains(target) { return }
        asOneUndoStep {
            update(postID) { post in
                let moving = post.photos.filter { ids.contains($0.id) }
                post.photos.removeAll { ids.contains($0.id) }
                let index = target.flatMap { target in post.photos.firstIndex { $0.id == target } } ?? post.photos.endIndex
                post.photos.insert(contentsOf: moving, at: index)
            }
        }
    }

    /// Puts a photo at a carousel position counted from 1, the way the number keys do.
    func movePhoto(_ photoID: Photo.ID, in postID: Post.ID, toPosition position: Int) {
        guard let count = post(postID)?.photos.count else { return }
        let clamped = min(max(position, 1), count)
        asOneUndoStep {
            update(postID) { post in
                guard let index = post.photos.firstIndex(where: { $0.id == photoID }) else { return }
                let photo = post.photos.remove(at: index)
                post.photos.insert(photo, at: clamped - 1)
            }
        }
    }

    /// Moves photos to the end of another post, in their order.
    func movePhotos(_ ids: Set<Photo.ID>, from source: Post.ID, to destination: Post.ID) {
        guard source != destination, let from = post(source), let to = post(destination) else { return }
        let moved = from.photos.filter { ids.contains($0.id) }
        guard !moved.isEmpty else { return }

        asOneUndoStep {
            update(source) { $0.photos.removeAll { ids.contains($0.id) } }
            update(destination) { $0.photos.append(contentsOf: moved) }
        }
        selectedPhotoIDs.subtract(ids)
        toast = Toast(message: "Moved \(Self.photoCount(moved.count)) to “\(to.name)”", systemImage: "arrow.right.square", undoDepth: undoDepth)
    }

    /// Takes photos out of the post and out of the selection, with a toast to undo it.
    func removePhotos(_ ids: Set<Photo.ID>, from postID: Post.ID) {
        guard let post = post(postID) else { return }
        let removed = post.photos.filter { ids.contains($0.id) }
        guard !removed.isEmpty else { return }

        asOneUndoStep { update(postID) { $0.photos.removeAll { ids.contains($0.id) } } }
        selectedPhotoIDs.subtract(ids)
        toast = Toast(message: "Removed \(Self.photoCount(removed.count)) from “\(post.name)”", systemImage: "trash", undoDepth: undoDepth)
    }

    /// What Delete and ⌘⌫ remove outside the editor: the selected photos, or the selected post when no photo is
    /// selected or the sidebar has the keyboard. Both can be undone, and a post also waits in Recently Deleted.
    func deleteSelection(isSidebarFocused: Bool) {
        guard let postID = selectedPostID else { return }
        if !selectedPhotoIDs.isEmpty && !isSidebarFocused {
            removePhotos(selectedPhotoIDs, from: postID)
        } else {
            deletePost(postID)
        }
    }

    /// Asks where a missing photo went, then points it, and every other missing photo with its file name in the
    /// same folder, at the new place. One undo step.
    func locate(_ url: URL) {
        guard let found = FileImport.chooseReplacement(for: url) else { return }
        var changed = 0
        asOneUndoStep {
            changed = library.relink(url, to: found) { FileManager.default.fileExists(atPath: $0.path) }
        }
        toast = Toast(message: "Found \(Self.photoCount(changed))", systemImage: "checkmark.circle", undoDepth: undoDepth)
    }
}
