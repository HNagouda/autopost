extension Photo {
    /// A new entry that shows this photo's shooting settings: the photo alone on one slide with no border and no
    /// text boxes, keeping its crop. Taken from a canvas or a stack it is the first photo only.
    public func makingInfoSlide() -> Photo {
        var slide = unstackedSingle.duplicated()
        slide.textBoxes = []
        slide.adjustments.borderPercent = 0
        slide.adjustments.verticalOffset = nil
        slide.adjustments.horizontalOffset = nil
        slide.infoSlide = true
        return slide
    }

    public var isInfoSlide: Bool { infoSlide }
}
