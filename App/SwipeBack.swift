// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import ObjectiveC
import SwiftUI
import UIKit

extension View {
    /// Keeps the system's swipe from the leading edge going back on a pushed page that hides
    /// the navigation bar and draws its own back button. The system turns that swipe off when
    /// the bar is hidden.
    func swipeBackEnabled() -> some View {
        background {
            SwipeBack()
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

/// Finds the navigation controller the page is pushed in and lets its swipe back begin
/// whenever a page is pushed over the first one.
private struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let navigationController,
                  let gesture = navigationController.interactivePopGestureRecognizer else { return }
            let delegate = SwipeBackDelegate(navigationController: navigationController)
            // The gesture holds its delegate weakly, so the navigation controller keeps it.
            objc_setAssociatedObject(navigationController, &SwipeBackDelegate.key, delegate,
                                     .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            gesture.delegate = delegate
            gesture.isEnabled = true
        }
    }
}

/// Lets the swipe back begin only when there is a page to go back to: on the first page it
/// would leave the navigation stuck.
private final class SwipeBackDelegate: NSObject, UIGestureRecognizerDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0

    private weak var navigationController: UINavigationController?

    init(navigationController: UINavigationController) {
        self.navigationController = navigationController
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        (navigationController?.viewControllers.count ?? 0) > 1
    }
}
