//
//  DetailView.swift
//  Simple Photo Viewer
//
//  The full-screen photo/video/Live Photo viewer. Owns only what is shared across
//  every media type -- which asset is current, the swipe gesture, the edge bounce,
//  and the close button -- and delegates actually loading and showing one asset to
//  PhotoDetailContentView, LivePhotoDetailContentView or VideoDetailContentView,
//  one instance per asset. That split is what keeps a swipe from ever mixing up two
//  assets' state: each one's image, player or zoom lives only as long as its own
//  view does, so there is nothing left over for the next asset to inherit stale.
//

import SwiftUI
import Photos

struct DetailView: View {
    @ObservedObject var viewModel: ViewModel
    @Binding var isPresented: Bool

    @State private var currentIndex: Int
    /// Set by whichever media view is showing (only photos and Live Photos ever
    /// zoom); gates the swipe gesture below so swiping away does not lose your
    /// place mid-zoom.
    @State private var isZoomed = false
    @State private var swipeDirection: SwipeDirection = .right // initial direction for the first asset loaded
    /// True for `transitionDelay` after a swipe starts moving to a new index (or
    /// bouncing off an end), so a fast double-swipe can't land twice before the
    /// first transition's animation has even started.
    @State private var isTransitioning = false
    private let transitionDelay: TimeInterval = 0.1

    /// A swipe past either end nudges the picture this far and springs it back, so
    /// the end of the album reads as a bounce rather than as a swipe that failed.
    @State private var edgeNudge: CGFloat = 0
    private let edgeNudgeDistance: CGFloat = 60

    enum SwipeDirection {
        case left, right, none
    }

    /// True while `currentIndex` points at a photo. The list can shrink under an open
    /// view, since hiding albums clears it, and the view must close rather than
    /// subscript past the end.
    private var hasCurrentAsset: Bool {
        viewModel.images.indices.contains(currentIndex)
    }

    private var currentAsset: PHAsset {
        viewModel.images[currentIndex]
    }

    init(viewModel: ViewModel, isPresented: Binding<Bool>, asset: PHAsset) {
        self.viewModel = viewModel
        self._isPresented = isPresented
        self._currentIndex = State(initialValue: viewModel.images.firstIndex(where: { $0 == asset }) ?? 0)
    }

    var body: some View {
        // A navigation container only so Close can be the system's own toolbar button,
        // the same on every device. Where the system lays toolbars out vertically
        // (iPhone Duo held sideways, or its outer screen) it goes in the column beside
        // the status bar, where every app's controls go.
        NavigationStack {
            viewer
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        closeButton
                    }
                }
                .toolbarBackground(.hidden, for: .navigationBar)
        }
        // Around the toolbar too, so Close is inside the modal. Siblings below stay
        // exposed to VoiceOver otherwise, and the gear under an open photo must not be
        // reachable.
        .accessibilityAddTraits(.isModal)
        // The viewer is always black, so its controls are always drawn for a dark
        // background: white on grey glass, as in Photos, whatever the system setting.
        .environment(\.colorScheme, .dark)
    }

    private var viewer: some View {
        ZStack(alignment: .topTrailing) {
            if hasCurrentAsset {
                content
            }
        }
        .onAppear {
            guard hasCurrentAsset else {
                isPresented = false
                return
            }
            // Only for the asset this view opened on: read again on every swipe would
            // talk over itself and over whatever the caregiver is doing.
            let speech = SpeechManager.shared
            speech.speak(ReadAloud.spokenDateString(for: currentAsset.creationDate, locale: speech.spokenLocale) ?? "")
            prefetchNextNeighbor()
        }
        .onChange(of: viewModel.images.count) { _, _ in
            if !hasCurrentAsset {
                isPresented = false
            }
        }
        .onChange(of: currentIndex) { _, _ in
            prefetchNextNeighbor()
        }
        .background(.black)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .edgesIgnoringSafeArea(.all)
        .highPriorityGesture(
            isZoomed ? nil : swipeGesture
        )
    }

    @ViewBuilder
    private var content: some View {
        Group {
            if currentAsset.mediaType == .video {
                VideoDetailContentView(viewModel: viewModel, asset: currentAsset)
            } else if currentAsset.mediaSubtypes.contains(.photoLive) {
                LivePhotoDetailContentView(viewModel: viewModel, asset: currentAsset, isZoomed: $isZoomed)
            } else {
                PhotoDetailContentView(viewModel: viewModel, asset: currentAsset, isZoomed: $isZoomed)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .edgesIgnoringSafeArea(.all)
        .offset(x: edgeNudge)
        .id(currentAsset.localIdentifier)
        .transition(contentTransition)
    }

    // Closing removes `content`, which removes whichever media view was showing, which
    // tears down its own player or cancels its own load in turn -- nothing further to
    // release from here.
    @ViewBuilder
    private var closeButton: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close) { isPresented = false }
                .accessibilityLabel("Close")
                // The app's orange accent would otherwise tint the glyph; the system's
                // own Close (as in Photos) is neutral, white on grey glass.
                .tint(.primary)
        } else {
            Button { isPresented = false } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel("Close")
        }
    }

    private var contentTransition: AnyTransition {
        switch swipeDirection {
        case .left:
            return AnyTransition.asymmetric(
                insertion: .move(edge: .trailing),
                removal: .move(edge: .leading)
            )
        case .right:
            return AnyTransition.asymmetric(
                insertion: .move(edge: .leading),
                removal: .move(edge: .trailing)
            )
        default:
            return .identity
        }
    }

    /// - Parameter direction: 1 nudges the picture to the right, -1 to the left.
    private func bounce(towards direction: CGFloat) {
        withAnimation(.easeOut(duration: 0.15)) {
            edgeNudge = direction * edgeNudgeDistance
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.5).delay(0.15)) {
            edgeNudge = 0
        }
    }

    private var swipeGesture: some Gesture {
        // Zoom already gates this gesture entirely (see `.highPriorityGesture`
        // above), and each asset's load is owned by its own view now, so nothing
        // here needs to wait on the previous asset's cleanup before moving on.
        // `isTransitioning` still gates a fast double-swipe, which would otherwise
        // land twice before the first transition even starts.
        DragGesture()
            .onEnded { gesture in
                guard !isTransitioning else { return }
                if gesture.translation.width > 100 {
                    if currentIndex == 0 {
                        bounce(towards: 1)
                    } else {
                        swipeDirection = .right
                        beginTransition {
                            currentIndex -= 1
                            isZoomed = false
                        }
                    }
                } else if gesture.translation.width < -100 {
                    if currentIndex >= viewModel.images.count - 1 {
                        bounce(towards: -1)
                    } else {
                        swipeDirection = .left
                        beginTransition {
                            currentIndex += 1
                            isZoomed = false
                        }
                    }
                }
            }
    }

    /// Primes the next photo in the list so swiping to it doesn't cold-start its
    /// load. Always the next index rather than whichever way the caregiver last
    /// swiped, same as what this replaces -- simplest to reason about, and still
    /// warm for the common case of paging straight through an album.
    private func prefetchNextNeighbor() {
        let nextIndex = currentIndex + 1
        guard viewModel.images.indices.contains(nextIndex) else { return }
        viewModel.prefetchImage(for: viewModel.images[nextIndex])
    }

    private func beginTransition(_ changes: () -> Void) {
        isTransitioning = true
        withAnimation {
            changes()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + transitionDelay) {
            isTransitioning = false
        }
    }
}
