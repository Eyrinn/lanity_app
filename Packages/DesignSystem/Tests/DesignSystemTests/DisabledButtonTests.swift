// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

@testable import DesignSystem
import CoreGraphics
import SwiftUI
import Testing

/// The colour of each pixel that a view covers completely, as `0xRRGGBB`. A view that is drawn
/// faded has no such pixel.
@MainActor private func opaquePixels<Content: View>(of content: Content, in scheme: ColorScheme) throws -> [UInt32] {
    let renderer = ImageRenderer(content: content.environment(\.colorScheme, scheme))
    renderer.scale = 3
    let image = try #require(renderer.cgImage)
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
        guard let context = CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: image.width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return true
    }
    #expect(drawn)
    return stride(from: 0, to: bytes.count, by: 4).compactMap { index in
        guard bytes[index + 3] == 255 else { return nil }
        return UInt32(bytes[index]) << 16 | UInt32(bytes[index + 1]) << 8 | UInt32(bytes[index + 2])
    }
}

/// A disabled action of a header has the disabled text colour in full: the button does not make
/// it lighter.
@MainActor @Test(arguments: [ColorScheme.light, .dark])
func aDisabledHeaderActionIsDrawnInTheFullDisabledColour(scheme: ColorScheme) throws {
    let save = HeaderActionButton(action: HeaderAction("Save", isEnabled: false) {},
                                  typography: Tokens.Typography.iOSHeadline)
    let disabled = Tokens.Theme.Values.disabledText.value(for: scheme) >> 8
    #expect(try opaquePixels(of: save, in: scheme).contains { isNear($0, disabled, tolerance: 2) })
}

/// The plus of a stepper at its upper bound has the disabled text colour in full.
@MainActor @Test(arguments: [ColorScheme.light, .dark])
func aDisabledStepperButtonIsDrawnInTheFullDisabledColour(scheme: ColorScheme) throws {
    // The end of the stepper, which holds the plus and nothing else that is drawn.
    let plus = ValueStepper("Daily goal", value: .constant(7), in: 0...7)
        .frame(width: 38, alignment: .trailing)
        .clipped()
    let disabled = Tokens.Theme.Values.disabledText.value(for: scheme) >> 8
    #expect(try opaquePixels(of: plus, in: scheme).contains { isNear($0, disabled, tolerance: 2) })
}
