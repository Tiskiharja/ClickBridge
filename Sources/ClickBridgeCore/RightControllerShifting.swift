extension OpenBikeControlServer {
    /// Forwards right + and B edges. Returns nil for unassigned buttons.
    @discardableResult
    public func routeRightShift(_ event: ClickEvent) -> Int? {
        guard event.side == .right else { return nil }

        let shift: OpenBikeControlShift
        switch event.button {
        case .rightPlus: shift = .up
        case .b: shift = .down
        default: return nil
        }

        return button(shift, pressed: event.phase == .press)
    }
}
