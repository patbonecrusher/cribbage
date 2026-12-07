import CribbageCore
import SwiftUI

/// The geometry of the card table for a given size.
///
/// As at a real table, the pegboard lies between the two sides. From top to bottom: the computer's hand, the
/// pegboard, a row with the pack on the left and the played cards beside it, and the player's hand, which has the
/// largest cards. The crib sits at the right-hand end of the dealer's row.
///
/// On a folding iPhone held half open, the table can run over the crease: everything but the player's hand goes
/// above it, on the half that stands up, and the hand lies just below it on the half that is flat. With the hand
/// out of the way the pegboard has room to be as long as the table is wide.
struct TableLayout {
    let size: CGSize
    /// Whose crib it is.
    let cribSide: Side
    /// A card in the player's hand.
    let card: CGSize
    /// A card in the computer's hand.
    let small: CGSize
    /// A card on the table or the pack.
    let medium: CGSize

    /// Where the pegboard lies.
    let board: CGRect
    let deck: CGPoint
    /// Where the running count is written, above the played cards.
    let countCenter: CGPoint
    /// The height on the table of the row of played cards.
    let rowY: CGFloat
    /// The height on the table of each hand.
    private let topY: CGFloat, bottomY: CGFloat
    private let edge: CGFloat = 10

    /// - Parameter crease: The band across the table, top to bottom, that a bent hinge takes up, if there is one.
    init(size: CGSize, cribSide: Side, crease: ClosedRange<CGFloat>? = nil) {
        self.size = size
        self.cribSide = cribSide
        // The height the rows have to share: all of it, or what is above the crease.
        let upper = crease?.lowerBound ?? size.height
        // How many card heights the rows take up: the computer's hand, the played cards and, unless it is below
        // the crease, the player's hand.
        let rows: CGFloat = crease == nil ? 2.76 : 1.76
        // The board is as long as the table is wide, unless that would make it too thick for a short table.
        let length = min(size.width - 12, PegboardLayout.length(forThickness: max(upper * (crease == nil ? 0.2 : 0.34), 56)))
        let thickness = PegboardLayout.thickness(forLength: length)
        // Room for the margins, the crib's label under the computer's row and the count over the played cards.
        let fixed = 8 + 18 + thickness + 8 + 26 + 8 + 8
        // The tallest cards that leave room for every row, and not so wide that six of them and the crib cannot
        // share the bottom row without covering each other's corners.
        var tallest = min((upper - fixed) / rows, (size.width - 2 * edge - 12) / 4.9 * 1.4, 150)
        if let crease { tallest = min(tallest, size.height - crease.upperBound - 20) }
        let height = max(tallest, 40)
        card = CGSize(width: height / 1.4, height: height)
        small = CGSize(width: card.width * 0.66, height: height * 0.66)
        medium = CGSize(width: card.width * 0.8, height: height * 0.8)

        // Whatever height is left over is shared out between the rows.
        let spare = max(upper - fixed - rows * height, 0) / (crease == nil ? 4 : 3)
        topY = 8 + spare / 2 + small.height / 2
        let boardTop = topY + small.height / 2 + 18 + spare
        board = CGRect(x: (size.width - length) / 2, y: boardTop, width: length, height: thickness)
        let countY = board.maxY + 8 + spare + 13
        countCenter = CGPoint(x: size.width / 2, y: countY)
        rowY = countY + 13 + medium.height * 0.6
        bottomY = crease.map { $0.upperBound + 10 + height / 2 } ?? size.height - 8 - spare / 2 - height / 2
        deck = CGPoint(x: edge + medium.width / 2, y: rowY)
    }

    func cardSize(_ place: Place) -> CGSize {
        switch place {
        case .hand(let side): side == GameModel.player ? card : small
        // The crib is a size down from the hand it sits beside.
        case .crib: cribSide == GameModel.player ? medium : CGSize(width: small.width * 0.9, height: small.height * 0.9)
        default: medium
        }
    }

    private func handY(_ side: Side) -> CGFloat { side == GameModel.player ? bottomY : topY }

    var crib: CGPoint { CGPoint(x: size.width - edge - cardSize(.crib).width / 2, y: handY(cribSide)) }
    /// The label goes on the side of the crib away from the edge of the table.
    var cribLabelCenter: CGPoint {
        let reach = cardSize(.crib).height / 2 + 9
        return CGPoint(x: crib.x, y: crib.y + (cribSide == GameModel.player ? -reach : reach))
    }

    /// Played cards sit a little towards whoever played them.
    private func nudge(_ side: Side?) -> CGFloat {
        guard let side else { return 0 }
        return medium.height * (side == GameModel.player ? 0.1 : -0.1)
    }

    func center(_ shown: ShownCard) -> CGPoint {
        let i = CGFloat(shown.index)
        switch shown.place {
        case .deck, .starter:
            return deck
        case .crib:
            return CGPoint(x: crib.x - i * 1.5, y: crib.y - i * 1.5)
        case .hand(let side):
            // The dealer's hand makes room for the crib at the end of its row.
            let size = cardSize(shown.place)
            let right = self.size.width - edge - (side == cribSide ? cardSize(.crib).width + 12 : 0)
            let pitch = min(size.width * 1.08, (right - edge - size.width) / CGFloat(max(shown.count - 1, 1)))
            let x = (edge + right) / 2 + (i - CGFloat(shown.count - 1) / 2) * pitch
            return CGPoint(x: x, y: handY(side))
        case .table:
            // Overlapping from beside the pack, with a gap wherever the count started again. Eight cards always fit.
            let left = edge + medium.width + 10, right = size.width - edge
            let gap = medium.width * 0.18
            let pitch = min(medium.width * 0.55, (right - left - medium.width - 3 * gap) / 7)
            return CGPoint(x: left + medium.width / 2 + i * pitch + CGFloat(shown.group) * gap, y: rowY + nudge(shown.owner))
        }
    }
}
