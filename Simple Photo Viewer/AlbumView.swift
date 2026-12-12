//
//  AlbumView.swift
//  Simple Photo Viewer
//
//  Created by Michael Collins on 1/23/24.
//

import SwiftUI
import Photos

struct AlbumView: View {
    @ObservedObject var viewModel: ViewModel
    /// The highlight says which album fills the second column, so it means nothing
    /// where there is no second column. The split view's sidebar reports a compact
    /// size class of its own, so only the layout's owner can tell.
    let showsSelection: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showingGate = false
    @State private var gatePassed = false

    /// A phone's landscape navigation bar is about 32pt, which a 30pt ring plus its
    /// stroke overflows.
    private var ringDiameter: CGFloat {
        verticalSizeClass == .compact ? 22 : 30
    }

    /// True while a finger is on the gear, which fills the ring over the 3 seconds.
    @GestureState private var isHoldingGear = false
    /// Set when a hold opens the gate, so the button's own tap, which still fires
    /// when that finger lifts, does not also show the hint.
    @State private var holdOpenedGate = false
    @State private var showingHoldHint = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    /// iOS 26 draws the system's own bar glyphs, the sidebar toggle included, in the
    /// label colour rather than the tint; earlier releases tint them.
    private var gearTint: Color? {
        if #available(iOS 26, *) {
            return .primary
        } else {
            return nil
        }
    }

    var body: some View {
        List {
            Text("Albums")
                .font(.title)
                .fontWeight(.bold)

            if viewModel.albumsLoaded && !viewModel.hasVisibleAlbums {
                NoVisibleAlbumsView()
                    .listRowBackground(Color.clear)
            }

            ForEach(viewModel.albums, id: \.localIdentifier) { album in
                let isVisible = viewModel.isVisible(album)
                // Setup has its own screen, so this list shows only visible albums.
                if isVisible {
                    AlbumRowView(
                        viewModel: viewModel,
                        album: album,
                        isSelected: showsSelection && viewModel.selectedAlbumIdentifier == album.localIdentifier,
                        isVisible: isVisible,
                        toggleVisibility: {
                            viewModel.toggleAlbumVisibility(album.localIdentifier)
                        },
                        selectAlbum: {
                            viewModel.openAlbum(album)
                        }
                    )
                }
            }
        }
        .refreshable {
            viewModel.refreshAlbums()
        }
        .toolbar {
            if !viewModel.isSetupMode {
                ToolbarItem(placement: .topBarTrailing) {
                    setupButton
                }
            }
        }
        // Entering setup replaces this navigation stack with Setup's. Doing that while
        // the sheet is still dismissing has left the old bar drawn over the new one,
        // so Done could not be hit. Wait for the dismissal.
        .sheet(isPresented: $showingGate, onDismiss: {
            if gatePassed {
                gatePassed = false
                viewModel.enterSetup()
            }
        }) {
            ParentalGateView { gatePassed = true }
        }
    }

    /// The way into Setup: a press-and-hold, so a child tapping around does not land
    /// there. It is a real toolbar button, not a custom view, so the system can place
    /// it like any other: in the bar on iPhone and iPad, and in the vertical column
    /// beside the status bar on iPhone Duo. A tap explains the hold instead of doing
    /// nothing, which left adults thinking the gear was broken.
    private var setupButton: some View {
        Button {
            // VoiceOver cannot perform a long press, so its activation opens the gate
            // directly, as it always has; the gate's sum is still the real check.
            if voiceOverEnabled {
                showingGate = true
            } else if holdOpenedGate {
                holdOpenedGate = false
            } else {
                showingHoldHint = true
            }
        } label: {
            Image(systemName: "gearshape")
                .overlay {
                    Circle()
                        .trim(from: 0, to: isHoldingGear ? 1 : 0)
                        .stroke(Color.accentColor, lineWidth: 2)
                        .frame(width: ringDiameter, height: ringDiameter)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: isHoldingGear ? 3 : 0.2), value: isHoldingGear)
                }
        }
        // Drawn the way the sidebar toggle beside it is drawn: the system tints a
        // toolbar button's glyph, so the tint is what sets it. Either way the one
        // control a child is not meant to use should not stand out from its neighbour.
        .tint(gearTint)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 3, maximumDistance: 50)
                .updating($isHoldingGear) { value, state, _ in state = value }
                .onEnded { _ in
                    holdOpenedGate = true
                    showingHoldHint = false
                    showingGate = true
                }
        )
        .popover(isPresented: $showingHoldHint) {
            Text("Hold for 3 seconds to open Setup")
                .font(.callout)
                .padding()
                .presentationCompactAdaptation(.popover)
                .task {
                    try? await Task.sleep(for: .seconds(3))
                    showingHoldHint = false
                }
        }
        .accessibilityLabel("Open Setup")
        .accessibilityHint("Press and hold to open Setup")
    }
}
