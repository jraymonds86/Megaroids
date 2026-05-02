// Rendering/GameRenderer.swift
// 1-bit back buffer (512×342) + CGImage compositor.
//
// Bit convention (matches SpriteData.swift):
//   0 = black pixel
//   1 = white / transparent (background)
//
// Back buffer layout:
//   WORDS_PER_ROW (32) UInt16 values per row, MSB = leftmost pixel.
//   Total: 32 × 342 = 10,944 UInt16 words.
//
// Usage per frame:
//   1. renderer.clear()
//   2. SpriteRenderer draws objects into renderer.backBuffer
//   3. renderer.commit() → publishes renderer.currentFrame (a CGImage)
//   4. SwiftUI Canvas draws currentFrame scaled by renderer.scaleFactor

import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Constants

let LOGICAL_WIDTH  = 512
let LOGICAL_HEIGHT = 342
let WORDS_PER_ROW  = LOGICAL_WIDTH / 16   // 32

// MARK: - GameRenderer

@Observable
final class GameRenderer {

    // MARK: Back buffer

    /// Raw 1-bit pixel storage. Index with backBuffer[row * WORDS_PER_ROW + wordCol].
    var backBuffer = [UInt16](repeating: 0xFFFF, count: WORDS_PER_ROW * LOGICAL_HEIGHT)

    // MARK: Displayed frame

    /// Updated by commit(). Observed by the Canvas view.
    private(set) var currentFrame: CGImage?

    // MARK: Scale factor

    /// Integer scale chosen automatically from the available window size.
    private(set) var scaleFactor: Int = 1

    /// Call from the view's .onChange(of: geometry.size) handler.
    func updateScale(for size: CGSize) {
        let sx = Int(size.width)  / LOGICAL_WIDTH
        let sy = Int(size.height) / LOGICAL_HEIGHT
        scaleFactor = max(1, min(sx, sy))
    }

    // MARK: Per-frame API

    /// Fill the back buffer with all-white (0xFFFF). Call at the start of each tick.
    func clear() {
        backBuffer.withUnsafeMutableBufferPointer { buf in
            buf.baseAddress?.update(repeating: 0xFFFF, count: buf.count)
        }
    }

    /// Convert the back buffer to a CGImage and publish it to currentFrame.
    /// Call once per frame after all drawing is complete.
    func commit() {
        currentFrame = makeImage()
    }

    // MARK: - Private

    /// Expand the UInt16 bit buffer to 8-bit grayscale and wrap in a CGImage.
    private func makeImage() -> CGImage? {
        let pixelCount = LOGICAL_WIDTH * LOGICAL_HEIGHT
        var gray = [UInt8](repeating: 255, count: pixelCount)

        let buf = backBuffer
        for row in 0..<LOGICAL_HEIGHT {
            let rowBase = row * WORDS_PER_ROW
            let pixBase = row * LOGICAL_WIDTH
            for w in 0..<WORDS_PER_ROW {
                let word = buf[rowBase + w]
                let colBase = pixBase + w * 16
                for b in 0..<16 {
                    // bit 15 = leftmost (col 0).
                    // Buffer convention: 1 = background, 0 = inked pixel.
                    // Screen convention (inverted): background → black, ink → white.
                    gray[colBase + b] = (word >> (15 - b)) & 1 == 1 ? 0 : 255
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let provider = CGDataProvider(data: NSData(bytes: gray, length: gray.count)) else {
            return nil
        }
        return CGImage(
            width:            LOGICAL_WIDTH,
            height:           LOGICAL_HEIGHT,
            bitsPerComponent: 8,
            bitsPerPixel:     8,
            bytesPerRow:      LOGICAL_WIDTH,
            space:            colorSpace,
            bitmapInfo:       CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider:         provider,
            decode:           nil,
            shouldInterpolate: false,
            intent:           .defaultIntent
        )
    }
}
