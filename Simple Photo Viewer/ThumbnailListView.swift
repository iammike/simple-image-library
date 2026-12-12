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
        .modifier(ExtendUnderEmptyTopBar())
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

/// Where the system lays toolbars out vertically (iPhone Duo held sideways, or its
/// outer screen), the bar across the top of this pane still reserves its height but
/// has nothing in it: its items have gone to the column beside the status bar. Let
/// the photos start at the top of the screen instead of under an empty black strip.
/// Elsewhere (iPhone, iPad) nothing changes.
private struct ExtendUnderEmptyTopBar: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            Reader(content: content)
        } else {
            content
        }
    }

    @available(iOS 27.1, *)
    private struct Reader: View {
        let content: Content
        @Environment(\.toolbarVerticalEdge) private var verticalEdge

        var body: some View {
            content.ignoresSafeArea(.container, edges: verticalEdge == nil ? [] : .top)
        }
    }
}
