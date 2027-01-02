// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import DesignSystem
import SwiftUI
import UIKit

extension View {
    /// Presents a `SheetCard` for `item` over the whole screen.
    ///
    /// Set `item` inside `withoutAnimation`: the card brings its own motion, and the system's
    /// would move the scrim up with it.
    func sheetCard<Item: Identifiable, Card: View>(item: Binding<Item?>,
                                                   @ViewBuilder card: @escaping (Item) -> Card) -> some View {
        fullScreenCover(item: item) { item in
            card(item)
                .presentationBackground(.clear)
        }
    }
}

/// Runs `body` with no animation, so a full-screen cover appears or goes at once.
@MainActor func withoutAnimation(_ body: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, body)
}

/// A sheet drawn as a card: it keeps the page's insets from the sides and the bottom of the
/// screen, has the same corner on all four sides, and stands over a scrim that covers the whole
/// screen. A system sheet runs to the edges and sets its own corners, so the card is drawn
/// inside a clear full-screen cover, which `sheetCard(item:card:)` presents.
///
/// The card is as high as its content, up to the page's top inset. Content that is higher
/// scrolls under the header.
///
/// It closes as a system sheet does: with a swipe down, with a tap on the scrim and with the
/// VoiceOver escape gesture, and through the `close` its header is given. A swipe down that
/// starts on content scrolled down scrolls it back up instead; one that starts on the header
/// always moves the card. Touches and VoiceOver do not reach the page behind it. The card slides
/// in and out; with Reduce Motion it fades.
struct SheetCard<Header: View, Content: View>: View {
    private let insets: PageInsets
    private let header: (_ close: @escaping () -> Void) -> Header
    private let content: Content

    @State private var isShown = false
    /// Whether the content is higher than the room it has.
    @State private var isScrollable = false
    /// Whether the content is scrolled down from its top.
    @State private var isScrolledDown = false
    /// How far the swipe down that is under way has moved the card.
    @State private var drag: CGFloat = 0

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - insets: The space between the edges of the screen and the card. The top one is the
    ///     least space above it.
    ///   - header: What stays at the top of the card, with the action that closes the card.
    ///   - content: What scrolls under the header.
    init(insets: PageInsets, @ViewBuilder header: @escaping (_ close: @escaping () -> Void) -> Header,
         @ViewBuilder content: () -> Content) {
        self.insets = insets
        self.header = header
        self.content = content()
    }

    var body: some View {
        let isAway = !isShown && !reduceMotion
        let moved = drag
        let bottom = insets.bottom
        ZStack(alignment: .bottom) {
            Tokens.Theme.bgScrim
                .opacity(isShown ? 1 : 0)
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
            card
                .opacity(isShown || isAway ? 1 : 0)
                .visualEffect { card, proxy in
                    card.offset(y: isAway ? proxy.size.height + bottom : moved)
                }
                .padding(.top, insets.top)
                .padding(.horizontal, insets.sides)
                .padding(.bottom, insets.bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(isShown)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, close)
        .background { PresenterHidden().accessibilityHidden(true) }
        .onAppear {
            withAnimation(motion) { isShown = true }
        }
    }

    private var card: some View {
        CardLayout {
            header(close)
                .contentShape(.rect)
                .gesture(swipeDown(isEnabled: true))
            ScrollView(.vertical) { content }
                .scrollIndicators(.hidden)
                .scrollDisabled(!isScrollable)
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentSize.height > $0.containerSize.height + 1
                } action: {
                    isScrollable = $1
                }
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 1 } action: { isScrolledDown = $1 }
                .gesture(swipeDown(isEnabled: !isScrolledDown))
        }
        .background(Tokens.Theme.bgSheet)
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Dimension.radius24, style: .continuous))
    }

    /// The swipe down that moves the card with the finger, and closes it or puts it back.
    private func swipeDown(isEnabled: Bool) -> SwipeDown {
        SwipeDown(isEnabled: isEnabled) {
            drag = $0
        } onEnd: { closes in
            if closes {
                close()
            } else {
                withAnimation(.snappy) { drag = 0 }
            }
        }
    }

    private var motion: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .snappy
    }

    private func close() {
        guard isShown else { return }
        withAnimation(motion) {
            isShown = false
        } completion: {
            withoutAnimation { dismiss() }
        }
    }
}

/// The swipe down that closes a card. It begins only when the finger goes down, and the scroll
/// view under it waits until it is clear that it does not begin, so one swipe either moves the
/// card or scrolls its content. A button under the finger is not tapped.
private struct SwipeDown: UIGestureRecognizerRepresentable {
    /// Whether a swipe can begin.
    let isEnabled: Bool
    /// Takes how far the finger is under the place it started, never less than 0.
    let onMove: (CGFloat) -> Void
    /// Takes whether the swipe went far enough, or fast enough, to close the card.
    let onEnd: (Bool) -> Void

    /// The distance that closes the card.
    private static let distance: CGFloat = 120
    /// The speed, in points a second, that closes it after a shorter distance.
    private static let speed: CGFloat = 800

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        // The card moves with the finger, so the distance is measured in the window.
        let distance = max(0, recognizer.translation(in: nil).y)
        switch recognizer.state {
        case .began, .changed:
            onMove(distance)
        case .ended:
            onEnd(distance > Self.distance || recognizer.velocity(in: nil).y > Self.speed)
        case .cancelled, .failed:
            onEnd(false)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isEnabled = true

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard isEnabled, let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: nil)
            return velocity.y > abs(velocity.x)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView && other is UIPanGestureRecognizer
        }
    }
}

/// Hides from VoiceOver what a clear full-screen cover opens over, while the cover is open. That
/// stays on the screen under the cover, so it would stay in reach too.
private struct PresenterHidden: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private weak var presenter: UIView?

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            presenter = presentingViewController?.view
            presenter?.accessibilityElementsHidden = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            presenter?.accessibilityElementsHidden = false
        }
    }
}

/// The header, and under it the scroll view: as high as the two are together, up to the height
/// there is, which the scroll view then gives up its part of.
private struct CardLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let height = subviews.reduce(0) {
            $0 + $1.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        return CGSize(width: width, height: min(height, proposal.height ?? height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let header = subviews.first, let scroll = subviews.last else { return }
        let headerHeight = header.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
        header.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: headerHeight))
        scroll.place(at: CGPoint(x: bounds.minX, y: bounds.minY + headerHeight),
                     proposal: ProposedViewSize(width: bounds.width, height: max(0, bounds.height - headerHeight)))
    }
}
