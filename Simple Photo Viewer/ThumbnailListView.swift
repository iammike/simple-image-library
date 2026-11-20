//
//  ThumbnailListView.swift
//  Simple Photo Viewer
//
//  Created by Michael Collins on 1/23/24.
//

import SwiftUI
import Photos

struct ThumbnailListView: View {
    @ObservedObject var viewModel: ViewModel
    @Binding var selectedAsset: PHAsset?
    @Binding var isDetailViewPresented: Bool

    private let gridPadding: CGFloat = 16

    var body: some View {
        // Measured from the space the grid is given, so it re-flows when that space
        // changes: rotation, iPad multitasking, or a foldable iPhone opening or closing.
        GeometryReader { geometry in
            grid(layout: ThumbnailGridLayout(width: geometry.size.width - gridPadding * 2))
        }
    }

    private func grid(layout: ThumbnailGridLayout) -> some View {
        ScrollView {
            // On iPad the photo pane is what an adult is looking at after hiding
            // everything, so the explanation belongs here too.
            if viewModel.albumsLoaded && !viewModel.hasVisibleAlbums {
                NoVisibleAlbumsView()
            }

            if viewModel.currentAlbumIsEmpty {
                EmptyAlbumView()
            }

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: ThumbnailGridLayout.spacing),
                    count: layout.columns
                ),
                spacing: ThumbnailGridLayout.spacing
            ) {
                ForEach(viewModel.images, id: \.localIdentifier) { asset in
                    ZStack {
                        ThumbnailView(asset: asset, side: layout.side)
                            .onTapGesture {
                                self.selectedAsset = asset
                                self.isDetailViewPresented = true
                            }
                    }
                    .onAppear {
                        if let lastAsset = viewModel.images.last, lastAsset == asset {
                            viewModel.loadMorePhotos()
                        }
                    }
                }
            }
            .padding(gridPadding)
        }
        .refreshable {
            viewModel.refreshThumbnails()
        }
    }
}
