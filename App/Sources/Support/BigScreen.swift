import SwiftUI

extension View {
    /// Draws a screen laid out for a phone larger on an iPad, over the table's backdrop.
    ///
    /// The layouts are made for screens up to about 680 points across the short side: the biggest phones, and a
    /// folding one open. On anything bigger the screen is laid out at that size and magnified to fit, so cards, text
    /// and buttons all grow together instead of sitting phone-sized in a wide margin.
    func scaledForBigScreens() -> some View { modifier(BigScreenScale()) }
}

private struct BigScreenScale: ViewModifier {
    @Environment(AppSettings.self) private var settings
    /// The short side the layouts are made for.
    private let designed: CGFloat = 680
    private let most: CGFloat = 1.6

    func body(content: Content) -> some View {
        ZStack {
            // Out here, so it reaches the edges of the screen whatever the magnification.
            LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            GeometryReader { proxy in
                let scale = min(max(min(proxy.size.width, proxy.size.height) / designed, 1), most)
                content
                    .frame(width: proxy.size.width / scale, height: proxy.size.height / scale)
                    .scaleEffect(scale)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
    }
}
