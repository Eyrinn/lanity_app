// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

@testable import Lanity
import DesignSystem
import SwiftUI
import Testing
import UIKit

/// The colour of each pixel that a view covers completely, as `0xRRGGBB`. A view that is drawn
/// faded has no such pixel.
@MainActor private func opaquePixels<Content: View>(of content: Content, in scheme: ColorScheme) throws -> Set<UInt32> {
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
    return Set(stride(from: 0, to: bytes.count, by: 4).compactMap { index in
        guard bytes[index + 3] == 255 else { return nil }
        return UInt32(bytes[index]) << 16 | UInt32(bytes[index + 1]) << 8 | UInt32(bytes[index + 2])
    })
}

/// Whether `pixels` hold `color`, as `scheme` draws it, within 2 in each channel.
private func hold(_ pixels: Set<UInt32>, _ color: Color, in scheme: ColorScheme) -> Bool {
    let traits = UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light)
    var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
    UIColor(color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: nil)
    let channels = [red, green, blue].map { Int(($0 * 255).rounded()) }
    return pixels.contains { pixel in
        zip([16, 8, 0], channels).allSatisfy { abs(Int((pixel >> $0) & 0xFF) - $1) <= 2 }
    }
}

/// The part of a stepper from 1 to 7 at `value` that holds the button at `edge` and nothing else
/// that is drawn.
@MainActor private func button(at edge: HorizontalAlignment, value: Int) -> some View {
    TextStepper("Weekly quota", value: .constant(value), in: 1...7) { "\($0) of 7" }
        .frame(width: 38, alignment: Alignment(horizontal: edge, vertical: .center))
        .clipped()
}

/// The minus of a text stepper at its lower bound, and the plus at its upper bound, have the
/// disabled text colour in full: the button does not make it lighter.
@MainActor @Test(arguments: [ColorScheme.light, .dark])
func aDisabledTextStepperButtonIsDrawnInTheFullDisabledColour(scheme: ColorScheme) throws {
    let minus = try opaquePixels(of: button(at: .leading, value: 1), in: scheme)
    #expect(hold(minus, Tokens.Theme.disabledText, in: scheme))
    let plus = try opaquePixels(of: button(at: .trailing, value: 7), in: scheme)
    #expect(hold(plus, Tokens.Theme.disabledText, in: scheme))
}

/// Between the bounds both buttons are enabled, and their glyphs have the primary icon colour.
@MainActor @Test(arguments: [ColorScheme.light, .dark])
func anEnabledTextStepperButtonIsDrawnInTheIconColour(scheme: ColorScheme) throws {
    for edge in [HorizontalAlignment.leading, .trailing] {
        let pixels = try opaquePixels(of: button(at: edge, value: 4), in: scheme)
        #expect(hold(pixels, Tokens.Theme.iconPrimary, in: scheme))
    }
}
