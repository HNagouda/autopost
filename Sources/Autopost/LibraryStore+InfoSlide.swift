import AutopostCore
import Foundation

extension LibraryStore {
    /// Adds a slide after the photo that shows its shooting settings over a blurred part of the picture. One undo
    /// step. The photo is left as it is.
    /// Returns the new slide's id, so the editor can open it with its choices of what to show.
    @discardableResult
    func addInfoSlide(after photoID: Photo.ID, in postID: Post.ID) -> Photo.ID? {
        guard let photo = photo(photoID, in: postID) else { return nil }
        let slide = photo.makingInfoSlide()
        asOneUndoStep {
            update(postID) { post in
                guard let index = post.photos.firstIndex(where: { $0.id == photoID }) else { return }
                post.photos.insert(slide, at: index + 1)
            }
        }
        selectedPhotoIDs = [slide.id]
        toast = Toast(message: "Added an info slide for \(photo.url.lastPathComponent)", systemImage: "info.square", undoDepth: undoDepth)
        return slide.id
    }
}
