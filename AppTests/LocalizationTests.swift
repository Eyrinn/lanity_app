// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import Foundation
import Testing

/// The buttons of the design system's navigation bar have no visible text. VoiceOver reads
/// their labels, and SwiftUI looks those labels up in the app's strings, so the app holds a
/// Ukrainian translation of each one.
@Test(arguments: ["Back", "Close"])
func theNavigationBarButtonLabelsAreTranslatedIntoUkrainian(_ label: String) throws {
    let path = try #require(Bundle.main.path(forResource: "uk", ofType: "lproj"))
    let ukrainian = try #require(Bundle(path: path))
    let missing = "no translation"
    let translation = ukrainian.localizedString(forKey: label, value: missing, table: nil)
    #expect(translation != missing)
    #expect(translation != label)
}
