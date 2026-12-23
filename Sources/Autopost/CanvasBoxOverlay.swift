import AppKit
import AutopostCore
import SwiftUI

/// Selecting, moving and resizing the photos of a canvas in the editor. The photos themselves are drawn by
/// FramedPhotoView from the same boxes, so what is dragged here is what gets exported.
struct CanvasBoxOverlay: View {
    let postID: Post.ID
    let photo: Photo
    let layout: FrameLayout
    let onInteract: () -> Void

    // How close a dragged edge must come to a line before it snaps, in points on screen.
    private static let snapDistance = 6.0
    private static let space = "canvasBoxes"
    private static let handleSize = 9.0
    // The area that takes the drag is larger than the square drawn, so a handle is easy to grab.
    private static let handleHitSize = 18.0

    @Environment(LibraryStore.self) private var store
    @Environment(EditorSession.self) private var editor
    // The box as it was when the current drag began; every drag step is worked out from it.
    @State private var dragStart: CanvasBox?
    @State private var guides = CanvasSnapping.Result(box: CanvasBox(x: 0, y: 0, width: 1, height: 1))
    // In a grid, the photo the dragged one is over and would swap with.
    @State private var swapTarget: Int?

    private var slideWidth: Double { layout.canvasSize.width / Double(layout.slideCount) }
    private var slideHeight: Double { layout.canvasSize.height }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(photo.boxes.enumerated()), id: \.offset) { index, box in
                boxView(box, index: index)
            }
            if dragStart != nil { guideLines }
            // A grid sets every photo's size, so there is nothing to resize.
            if photo.gridSpacing == nil, let index = editor.selectedImageIndex, photo.boxes.indices.contains(index) {
                ForEach(CanvasSnapping.Handle.all, id: \.self) { handle in
                    handleView(handle, box: photo.boxes[index], index: index)
                }
                rotationHandle(photo.boxes[index], index: index)
            }
        }
        .frame(width: layout.canvasSize.width, height: layout.canvasSize.height, alignment: .topLeading)
        .coordinateSpace(.named(Self.space))
    }

    private func rect(_ box: CanvasBox) -> CGRect {
        CGRect(x: box.x * slideWidth, y: box.y * slideHeight, width: box.width * slideWidth, height: box.height * slideHeight)
    }

    private func boxView(_ box: CanvasBox, index: Int) -> some View {
        let rect = rect(box)
        let isSelected = editor.selectedImageIndex == index

        return Rectangle()
            .fill(Color.white.opacity(0.001))
            .overlay { Rectangle().strokeBorder(Color.accentColor, lineWidth: swapTarget == index ? 4 : isSelected ? 2 : 0) }
            .frame(width: rect.width, height: rect.height)
            .rotationEffect(.degrees(box.rotation))
            .offset(x: rect.minX, y: rect.minY)
            .onTapGesture(count: 2) { editor.crop(photo.id, in: store, postID: postID, imageIndex: index) }
            .onTapGesture {
                editor.selectImage(index)
                onInteract()
            }
            .gesture(photo.gridSpacing == nil ? AnyGesture(moveDrag(box, index: index).map { _ in }) : AnyGesture(swapDrag(box, index: index).map { _ in }))
            .contextMenu { menu(index: index) }
            .help(photo.gridSpacing == nil
                ? "Drag to move, double-click to choose which part of the photo shows. Hold Shift to place freely."
                : "Drag onto another photo to swap them, double-click to choose which part of the photo shows.")
    }

    private func handleView(_ handle: CanvasSnapping.Handle, box: CanvasBox, index: Int) -> some View {
        let rect = rect(box)
        let angle: Double = box.rotation * .pi / 180
        let dx = Double(handle.horizontal) * rect.width / 2
        let dy = Double(handle.vertical) * rect.height / 2
        let x = rect.midX + dx * cos(angle) - dy * sin(angle)
        let y = rect.midY + dx * sin(angle) + dy * cos(angle)

        return Rectangle()
            .fill(Color.white)
            .overlay { Rectangle().strokeBorder(Color.accentColor, lineWidth: 1.5) }
            .frame(width: Self.handleSize, height: Self.handleSize)
            .frame(width: Self.handleHitSize, height: Self.handleHitSize)
            .contentShape(Rectangle())
            .offset(x: x - Self.handleHitSize / 2, y: y - Self.handleHitSize / 2)
            .gesture(resizeDrag(handle, box: box, index: index))
    }

    private func rotationHandle(_ box: CanvasBox, index: Int) -> some View {
        let rect = rect(box)
        let angle: Double = box.rotation * .pi / 180
        let distance = rect.height / 2 + 24
        let x = rect.midX + distance * sin(angle)
        let y = rect.midY - distance * cos(angle)
        return Image(systemName: "arrow.clockwise.circle.fill")
            .font(.system(size: 18))
            .foregroundStyle(Color.accentColor)
            .background(Circle().fill(.white))
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
            .offset(x: x - 12, y: y - 12)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
                .onChanged { value in
                    let start = begin(box, index: index)
                    let center = self.rect(start)
                    let initial = atan2(Double(value.startLocation.y - center.midY), Double(value.startLocation.x - center.midX))
                    let current = atan2(Double(value.location.y - center.midY), Double(value.location.x - center.midX))
                    var rotated = start
                    rotated.rotation = start.rotation + (current - initial) * 180 / .pi
                    if NSEvent.modifierFlags.contains(.shift) { rotated.rotation = (rotated.rotation / 15).rounded() * 15 }
                    store.setCanvasBox(rotated, at: index, of: photo.id, in: postID)
                }
                .onEnded { _ in end() })
            .help("Drag to rotate. Hold Shift to snap to 15° increments.")
    }

    private func moveDrag(_ box: CanvasBox, index: Int) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
            .onChanged { value in
                let start = begin(box, index: index)
                var moved = start
                moved.x += value.translation.width / slideWidth
                moved.y += value.translation.height / slideHeight

                // Shift means free placement, as for text boxes.
                guides = !NSEvent.modifierFlags.intersection([.shift, .control]).isEmpty || box.rotation != 0
                    ? CanvasSnapping.Result(box: moved)
                    : CanvasSnapping.moved(moved, lines: lines(without: index), thresholdX: Self.snapDistance / slideWidth, thresholdY: Self.snapDistance / slideHeight)
                store.setCanvasBox(guides.box, at: index, of: photo.id, in: postID)
            }
            .onEnded { _ in end() }
    }

    /// In a grid a drag carries the photo along and, dropped on another photo, swaps the two.
    private func swapDrag(_ box: CanvasBox, index: Int) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
            .onChanged { value in
                let start = begin(box, index: index)
                var moved = start
                moved.x += value.translation.width / slideWidth
                moved.y += value.translation.height / slideHeight

                swapTarget = photo.boxes.indices.first { other in
                    let cell = photo.boxes[other]
                    return other != index && cell.x <= moved.midX && moved.midX <= cell.maxX && cell.y <= moved.midY && moved.midY <= cell.maxY
                }
                store.setCanvasBox(moved, at: index, of: photo.id, in: postID)
            }
            .onEnded { _ in
                store.dropCanvasImage(index, onto: swapTarget, of: photo.id, in: postID)
                if let swapTarget { editor.selectImage(swapTarget) }
                swapTarget = nil
                end()
            }
    }

    private func resizeDrag(_ handle: CanvasSnapping.Handle, box: CanvasBox, index: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { value in
                let start = begin(box, index: index)
                let angle: Double = start.rotation * .pi / 180
                let dx = Double(value.translation.width), dy = Double(value.translation.height)
                let localX = dx * cos(angle) + dy * sin(angle)
                let localY = -dx * sin(angle) + dy * cos(angle)
                guides = CanvasSnapping.resized(
                    start, handle: handle, byX: localX / slideWidth, y: localY / slideHeight,
                    lines: !NSEvent.modifierFlags.intersection([.shift, .control]).isEmpty || start.rotation != 0 ? nil : lines(without: index),
                    thresholdX: Self.snapDistance / slideWidth, thresholdY: Self.snapDistance / slideHeight
                )
                if start.locksAspectRatio {
                    let sx = guides.box.width / start.width
                    let sy = guides.box.height / start.height
                    let useX = handle.vertical == 0 || (handle.horizontal != 0 && abs(sx - 1) >= abs(sy - 1))
                    let minimum = CanvasBox.minimumSide / min(start.width, start.height)
                    let maximum = min(CanvasBox.maximumWidth / start.width, CanvasBox.maximumHeight / start.height)
                    let scale = min(max(useX ? sx : sy, minimum), maximum)
                    guides.box.width = start.width * scale
                    guides.box.height = start.height * scale
                    guides.box.x = start.x + (start.width - guides.box.width) * Double(1 - handle.horizontal) / 2
                    guides.box.y = start.y + (start.height - guides.box.height) * Double(1 - handle.vertical) / 2
                    if useX { guides.yGuide = nil } else { guides.xGuide = nil }
                }
                // Move the new centre in the rotated coordinate system, keeping the opposite handle anchored.
                let centerX = (guides.box.midX - start.midX) * slideWidth
                let centerY = (guides.box.midY - start.midY) * slideHeight
                guides.box.x += (centerX * cos(angle) - centerY * sin(angle) - centerX) / slideWidth
                guides.box.y += (centerX * sin(angle) + centerY * cos(angle) - centerY) / slideHeight
                store.setCanvasBox(guides.box, at: index, of: photo.id, in: postID)
            }
            .onEnded { _ in end() }
    }

    /// The box the drag started from, remembered on the first step.
    private func begin(_ box: CanvasBox, index: Int) -> CanvasBox {
        if let dragStart { return dragStart }
        dragStart = box
        editor.selectImage(index)
        onInteract()
        return box
    }

    private func end() {
        dragStart = nil
        guides = CanvasSnapping.Result(box: guides.box)
    }

    /// The post's border is the margin photos snap to inside each slide, so a canvas lines up with the framed
    /// photos before and after it.
    private func lines(without index: Int) -> CanvasSnapping.Lines {
        let border = (store.post(postID)?.frame.borderPercent ?? 0) / 100
        let others = photo.boxes.enumerated().filter { $0.offset != index }.map(\.element)
        var lines = CanvasSnapping.lines(
            slideCount: photo.slideCount, marginX: border, marginY: border * slideWidth / max(slideHeight, 1), others: others
        )
        if editor.isShowingGrid {
            lines.x += (0...photo.slideCount * 10).map { Double($0) / 10 }
            lines.y += (0...10).map { Double($0) / 10 }
        }
        return lines
    }

    private var guideLines: some View {
        Path { path in
            if let x = guides.xGuide {
                path.move(to: CGPoint(x: x * slideWidth, y: 0))
                path.addLine(to: CGPoint(x: x * slideWidth, y: slideHeight))
            }
            if let y = guides.yGuide {
                path.move(to: CGPoint(x: 0, y: y * slideHeight))
                path.addLine(to: CGPoint(x: layout.canvasSize.width, y: y * slideHeight))
            }
        }
        .stroke(Color.accentColor, lineWidth: 1)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func menu(index: Int) -> some View {
        Button("Crop Photo") { editor.crop(photo.id, in: store, postID: postID, imageIndex: index) }
        Divider()
        if photo.gridSpacing == nil {
            Button("Bring to Front") { moveImage(index, toFront: true) }
                .disabled(index == photo.images.count - 1)
            Button("Send to Back") { moveImage(index, toFront: false) }
                .disabled(index == 0)
            Divider()
        }
        Button("Take Off the Canvas", role: .destructive) {
            store.removeCanvasImage(index, of: photo.id, in: postID)
            editor.selectedImageIndex = nil
        }
    }

    private func moveImage(_ index: Int, toFront: Bool) {
        store.moveCanvasImage(index, toFront: toFront, of: photo.id, in: postID)
        editor.selectImage(toFront ? photo.images.count - 1 : 0)
    }
}
