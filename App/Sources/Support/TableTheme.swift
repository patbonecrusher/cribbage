import SwiftUI

/// The colours of the table, the pegboard, the pegs and the backs of the cards.
struct TableTheme: Identifiable, Equatable {
    let id: String
    let name: String
    /// The screen behind everything, top to bottom.
    let backdrop: [Color]
    /// The pegboard, light to dark.
    let wood: [Color]
    let felt: [Color]
    let cardBack: [Color]
    /// Peg colours, centre to rim. The player has the first unless they swap.
    let pegA: [Color], pegB: [Color]
    let accent: Color

    static let all: [TableTheme] = [
        TableTheme(id: "classic", name: "Classic",
                   backdrop: [Color(hex: 0x1D2A24), Color(hex: 0x0E1512)],
                   wood: [Color(hex: 0xEACB94), Color(hex: 0xC99B5E)],
                   felt: [Color(hex: 0x226B50), Color(hex: 0x164A37)],
                   cardBack: [Color(hex: 0xA5332D), Color(hex: 0x6E1C19)],
                   pegA: [Color(hex: 0xFF7A6B), Color(hex: 0xA81F17)], pegB: [Color(hex: 0x7DBBFF), Color(hex: 0x1A52A8)],
                   accent: Color(hex: 0xE2B45C)),
        TableTheme(id: "midnight", name: "Midnight",
                   backdrop: [Color(hex: 0x141A2B), Color(hex: 0x080A12)],
                   wood: [Color(hex: 0x3A4670), Color(hex: 0x161C33)],
                   felt: [Color(hex: 0x2B3A5E), Color(hex: 0x1C2743)],
                   cardBack: [Color(hex: 0x3C5288), Color(hex: 0x1B2540)],
                   pegA: [Color(hex: 0xFFE08A), Color(hex: 0xB8860B)], pegB: [Color(hex: 0xFFFFFF), Color(hex: 0x9AA6C4)],
                   accent: Color(hex: 0xE8C16E)),
        TableTheme(id: "burgundy", name: "Burgundy",
                   backdrop: [Color(hex: 0x3A2A20), Color(hex: 0x1A120D)],
                   wood: [Color(hex: 0x7B4634), Color(hex: 0x331A12)],
                   felt: [Color(hex: 0x7A2E2A), Color(hex: 0x4E1A18)],
                   cardBack: [Color(hex: 0x3F625B), Color(hex: 0x223B36)],
                   pegA: [Color(hex: 0xFFF8E6), Color(hex: 0xBFAE80)], pegB: [Color(hex: 0x7FE09C), Color(hex: 0x1B7438)],
                   accent: Color(hex: 0xF0B36A)),
        TableTheme(id: "slate", name: "Slate",
                   backdrop: [Color(hex: 0x26282C), Color(hex: 0x101113)],
                   wood: [Color(hex: 0x5A5E66), Color(hex: 0x26282D)],
                   felt: [Color(hex: 0x35383E), Color(hex: 0x282A2F)],
                   cardBack: [Color(hex: 0x2F7686), Color(hex: 0x1A4450)],
                   pegA: [Color(hex: 0xFFA36B), Color(hex: 0xBD4A14)], pegB: [Color(hex: 0x7BDCEC), Color(hex: 0x1C6676)],
                   accent: Color(hex: 0xF08A4B)),
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
