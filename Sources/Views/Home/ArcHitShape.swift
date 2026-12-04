import SwiftUI

/// Touch area of a dial: only its ring, so that the page still scrolls elsewhere.
/// Use with `eoFill: true`.
struct ArcHitShape: Shape {
    let thickness: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(ellipseIn: rect.insetBy(dx: -8, dy: -8))
        path.addEllipse(in: rect.insetBy(dx: thickness, dy: thickness))
        return path
    }
}
