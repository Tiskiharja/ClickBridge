import Foundation

/// A Click V2 controller's physical side, as reported by its advertisement.
public enum ClickSide: String, CaseIterable, Sendable {
    case left
    case right

    public init?(manufacturerData: Data) {
        // TrainerHUD, ZwiftDeviceType.from(manufacturerData:) and ZwiftUUID.companyID.
        let bytes = manufacturerData.prefix(3)
        guard bytes.count == 3, bytes.starts(with: [0x4A, 0x09]),
              let product = bytes.last else { return nil }

        switch product {
        case 0x0A: self = .right
        case 0x0B: self = .left
        default: return nil
        }
    }
}
