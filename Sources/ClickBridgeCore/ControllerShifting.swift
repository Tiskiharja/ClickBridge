extension OpenBikeControlServer {
    /// Forwards right + and B edges. Returns nil for unassigned buttons.
    @discardableResult
    public func routeRightShift(_ event: ClickEvent) -> Int? {
        guard event.side == .right else { return nil }
        return routeShift(event)
    }

    /// Routes right +, right B, and left −. Returns nil for unassigned buttons.
    @discardableResult
    public func routeShift(_ event: ClickEvent) -> Int? {
        let shift: OpenBikeControlShift
        switch (event.side, event.button) {
        case (.right, .rightPlus): shift = .up
        case (.right, .b), (.left, .leftMinus): shift = .down
        default: return nil
        }

        return button(shift, pressed: event.phase == .press, source: event.side == .left ? .left : .right)
    }
}
