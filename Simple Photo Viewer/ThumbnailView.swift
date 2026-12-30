//
//  ThumbnailView.swift
//  Simple Photo Viewer
//
//  Created by Michael Collins on 1/22/24.
//

import SwiftUI
import Photos

struct ThumbnailView: View {
    @State private var thumbnailImage: UIImage? = nil
    let asset: PHAsset
    /// The cell's side in points, from the grid's layout. The cell fills its column
    /// either way; this sizes the image request so it is sharp at that size.
    let side: CGFloat

    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else {
                    Rectangle()
                        .overlay(
                            Image(systemName: "icloud.slash")
                                .foregroundStyle(Color.gray)
                        )
                        .transition(.opacity)
                }
            }
            // On the sized cell, not the image: a non-square image overflows the cell
            // before it is clipped, and a badge placed on it would be clipped too.
            .overlay { if thumbnailImage != nil { mediaOverlay } }
            // A photo popping straight from placeholder to image reads as a jolt for
            // an audience that is more sensitive to it than most; a short crossfade
            // reads as calmer. Off entirely under Reduce Motion.
            .animation(reduceMotion ? nil : .easeIn(duration: 0.2), value: thumbnailImage != nil)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityDescription)
            .onAppear {
                loadThumbnailImage()
            }
            // The grid re-flows when the window changes size. A cell that grew past
            // what its image was requested at asks again rather than going soft.
            .onChange(of: side) { oldSide, newSide in
                if newSide > oldSide {
                    loadThumbnailImage()
                }
            }
    }

    private var accessibilityDescription: String {
        if asset.mediaType == .video {
            return "Video, \(videoDurationText)"
        } else if asset.mediaSubtypes.contains(.photoLive) {
            return "Live Photo"
        } else {
            return "Photo"
        }
    }

    @ViewBuilder
    private var mediaOverlay: some View {
        VStack(alignment: .trailing) {
            Spacer()
            HStack {
                Spacer()
                if asset.mediaType == .video {
                    Text("⏵ \(videoDurationText)")
                        .font(.footnote)
                        .foregroundColor(.white)
                        .padding(4)
                } else if asset.mediaSubtypes.contains(.photoLive) {
                    Image(systemName: "livephoto")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 20, height: 20)
                        .foregroundColor(.white)
                        .padding(4)
                }
            }
        }
        .padding(8)
    }

    private func loadThumbnailImage() {
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.deliveryMode = .opportunistic
        options.resizeMode = .exact

        // Pixels, not points: a 200-point request was soft on every Retina screen.
        let pixels = max(side, ThumbnailGridLayout.minimumSide) * displayScale
        let target = CGSize(width: pixels, height: pixels)

        manager.requestImage(for: asset, targetSize: target, contentMode: .aspectFill, options: options) { image, _ in
            DispatchQueue.main.async {
                self.thumbnailImage = image
            }
        }
    }

    private var videoDurationText: String {
        let durationInSeconds = Int(round(asset.duration))
        let hours = durationInSeconds / 3600
        let minutes = (durationInSeconds % 3600) / 60
        let seconds = durationInSeconds % 60

        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
}
