import CribbageCore
import SwiftUI

/// The geometry of the pegboard for a given size.
///
/// It is the usual continuous board: each side has a painted track of 120 holes in groups of five. The tracks run
/// side by side up the left of the board, round a wide turn at the top, down the right, round a tight turn at the
/// bottom and up the middle to the finish hole, 121. The player has the outer track.
///
/// Everything is worked out for a board standing on end. A board wider than it is tall is the same board lying on
/// its side, with the start at the left.
struct PegboardLayout {
    let size: CGSize
    let upright: Bool
    /// Distance between holes along a straight.
    let pitch: CGFloat
    /// Distance between the two tracks.
    let lane: CGFloat
    private let groupGap: CGFloat
    /// Distance between the middles of neighbouring straights.
    private let street: CGFloat
    private let long: CGFloat, short: CGFloat
    private let leftX: CGFloat, topY: CGFloat, bottomY: CGFloat

    private static let margin: CGFloat = 7
    /// Lane spacing, as a share of the pitch.
    private static let laneShare: CGFloat = 1.1
    /// The length of the board in pitches, and its thickness in lanes, not counting the margins.
    private static let pitches: CGFloat = 0.6 + 3.6 * laneShare + 34 + 6 * 0.45 + 2.9
    private static let lanes: CGFloat = 7.3

    /// How thick a board of a given length needs to be.
    static func thickness(forLength length: CGFloat) -> CGFloat {
        (length - 2 * margin) / pitches * laneShare * lanes + 2 * margin
    }

    /// How long a board of a given thickness is.
    static func length(forThickness thickness: CGFloat) -> CGFloat {
        (thickness - 2 * margin) / (laneShare * lanes) * pitches + 2 * margin
    }

    init(size: CGSize) {
        self.size = size
        upright = size.height >= size.width
        long = max(size.width, size.height)
        short = min(size.width, size.height)
        pitch = max(min((long - 2 * Self.margin) / Self.pitches, (short - 2 * Self.margin) / (Self.lanes * Self.laneShare)), 1)
        lane = pitch * Self.laneShare
        groupGap = pitch * 0.45
        street = lane * 2.6
        leftX = (short - 2 * street) / 2
        let used = Self.pitches * pitch
        topY = (long - used) / 2 + 0.6 * pitch + 3.6 * lane
        bottomY = topY + 34 * pitch + 6 * groupGap
    }

    var holeRadius: CGFloat { pitch * 0.2 }
    var pegSize: CGFloat { lane * 0.98 }
    /// The width of a painted track.
    var band: CGFloat { lane * 0.96 }

    /// Turns a point on the upright board into one on the board as drawn.
    private func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        upright ? CGPoint(x: x, y: y) : CGPoint(x: long - y, y: x)
    }

    /// How far along a straight its hole `index` (from 0) is.
    private func along(_ index: Int) -> CGFloat { CGFloat(index) * pitch + CGFloat(index / 5) * groupGap }
    /// +1 for the outer track and -1 for the inner one.
    private func outer(_ side: Side) -> CGFloat { side == GameModel.player ? 1 : -1 }

    private var middleX: CGFloat { leftX + street }
    private var rightX: CGFloat { leftX + 2 * street }
    private var topCenter: CGPoint { CGPoint(x: middleX, y: topY - 0.6 * pitch) }
    private var bottomCenter: CGPoint { CGPoint(x: (middleX + rightX) / 2, y: bottomY + 0.6 * pitch) }
    private func topRadius(_ side: Side) -> CGFloat { street + outer(side) * lane / 2 }
    private func bottomRadius(_ side: Side) -> CGFloat { street / 2 + outer(side) * lane / 2 }

    /// The centre of a hole: 1...120 along the track, 121 the finish, 0 and -1 the two starting holes.
    func hole(_ side: Side, _ number: Int) -> CGPoint {
        let half = outer(side) * lane / 2
        switch number {
        case ...0:
            return place(leftX - half, bottomY + pitch * (number == 0 ? 1.15 : 2.15))
        case 1...35:
            return place(leftX - half, bottomY - along(number - 1))
        case 36...45:
            let angle = CGFloat.pi * (CGFloat(number - 36) + 0.5) / 10
            return place(topCenter.x - topRadius(side) * cos(angle), topCenter.y - topRadius(side) * sin(angle))
        case 46...80:
            return place(rightX + half, topY + along(number - 46))
        case 81...85:
            let angle = CGFloat.pi * (CGFloat(number - 81) + 0.5) / 5
            return place(bottomCenter.x + bottomRadius(side) * cos(angle), bottomCenter.y + bottomRadius(side) * sin(angle))
        case 86...120:
            return place(middleX - half, bottomY - along(number - 86))
        default:
            return place(middleX, topY - pitch * 1.25)
        }
    }

    /// The middle of a side's painted track from the first hole to the last, as a line to stroke.
    func track(_ side: Side) -> [CGPoint] {
        let half = outer(side) * lane / 2
        var points = [place(leftX - half, bottomY + pitch * 0.5), place(leftX - half, topCenter.y)]
        for step in 1..<24 {
            let angle = CGFloat.pi * CGFloat(step) / 24
            points.append(place(topCenter.x - topRadius(side) * cos(angle), topCenter.y - topRadius(side) * sin(angle)))
        }
        points += [place(rightX + half, topCenter.y), place(rightX + half, bottomCenter.y)]
        for step in 1..<16 {
            let angle = CGFloat.pi * CGFloat(step) / 16
            points.append(place(bottomCenter.x + bottomRadius(side) * cos(angle), bottomCenter.y + bottomRadius(side) * sin(angle)))
        }
        points += [place(middleX - half, bottomCenter.y), place(middleX - half, topY - pitch * 0.5)]
        return points
    }

    /// The line painted across both tracks just before a hole on a straight, to mark off a group of five.
    func divider(before number: Int) -> (from: CGPoint, to: CGPoint) {
        let a = hole(GameModel.player, number), b = hole(GameModel.player, number - 1)
        let c = hole(GameModel.computer, number), d = hole(GameModel.computer, number - 1)
        let outside = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), inside = CGPoint(x: (c.x + d.x) / 2, y: (c.y + d.y) / 2)
        // Out to the edges of the paint on both sides.
        let reach = band / 2 / max(hypot(outside.x - inside.x, outside.y - inside.y), 0.001)
        let dx = (outside.x - inside.x) * reach, dy = (outside.y - inside.y) * reach
        return (CGPoint(x: outside.x + dx, y: outside.y + dy), CGPoint(x: inside.x - dx, y: inside.y - dy))
    }

    /// The holes that begin a new group of five on a straight.
    static let groupStarts: [Int] = [6, 11, 16, 21, 26, 31, 51, 56, 61, 66, 71, 76, 91, 96, 101, 106, 111, 116]
}
