//
//  DetailView.swift
//  Simple Photo Viewer
//
//  Created by Michael Collins on 1/22/24.
//

import SwiftUI
import Photos
import AVKit

struct DetailView: View {
    @ObservedObject var viewModel: ViewModel
    @Environment(\.colorScheme) var colorScheme
    @Binding var isPresented: Bool

    @State private var currentIndex: Int = 0
    @State private var image: UIImage? = nil
    @State private var player: AVPlayer? = nil
    @State private var playerItemStatusObserver: NSKeyValueObservation?
    @State private var playerEndObserver: NSObjectProtocol?
    @State private var isAssetLoading: Bool = false
    @State private var isTransitioning: Bool = false

    @State private var isZoomed: Bool = false
    @State private var offset = CGSize.zero
    @State private var scale: CGFloat = 1
    @GestureState private var scaleState: CGFloat = 1.0
    @GestureState private var offsetState = CGSize.zero

    /// The viewer's own size, not the screen's. On a foldable iPhone the window
    /// changes size when it folds or unfolds, and UIScreen.main can name the
    /// other display, so zoom and pan limits come from here.
    @State private var viewSize: CGSize = .zero

    @State private var swipeDirection: SwipeDirection = .right // need to set an initial direction for the first asset loaded to work

    /// A swipe past either end nudges the picture this far and springs it back, so
    /// the end of the album reads as a bounce rather than as a swipe that failed.
    @State private var edgeNudge: CGFloat = 0
    private let edgeNudgeDistance: CGFloat = 60

    // Delay between cleanup and loading next asset to prevent race conditions
    // Ensures video player observers are fully removed before new asset loads
    private let transitionDelay: TimeInterval = 0.1

    enum SwipeDirection {
        case left, right, none
    }

    var currentAsset: PHAsset {
        viewModel.images[currentIndex]
    }

    init(viewModel: ViewModel, isPresented: Binding<Bool>, asset: PHAsset) {
        self.viewModel = viewModel
        self._isPresented = isPresented
        self._currentIndex = State(initialValue: viewModel.images.firstIndex(where: { $0 == asset }) ?? 0)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            content
            closeButton
        }
        .onAppear {
            loadAsset()
            SpeechManager.shared.speak(ReadAloud.spokenDateString(for: currentAsset.creationDate) ?? "")
        }
        .onDisappear {
            cleanup()
        }
        .background(.black)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .edgesIgnoringSafeArea(.all)
        .background(
            GeometryReader { geometry in
                Color.clear
                    .onAppear { viewSize = geometry.size }
                    .onChange(of: geometry.size) { _, newSize in
                        // A zoomed picture's offset was clamped to the old size, so a
                        // fold or unfold could leave it off screen: start over at fit.
                        if viewSize != .zero && newSize != viewSize {
                            resetZoom()
                        }
                        viewSize = newSize
                    }
            }
        )
        .highPriorityGesture(
            isZoomed ? nil : swipeGesture
        )
    }

    private var content: some View {
        Group {
            if currentAsset.mediaType == .video {
                videoPlayerView
            } else if currentAsset.mediaSubtypes.contains(.photoLive) {
                livePhotoView
            } else {
                imageView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .edgesIgnoringSafeArea(.all)
        .offset(x: edgeNudge)
        .id(currentIndex)
        .transition(contentTransition)
    }

    private var videoPlayerView: some View {
        Group {
            if let player = player {
                VideoPlayer(player: player)
            } else {
                loadingView
            }
        }
    }

    private var imageView: some View {
        Group {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(self.scale * scaleState)
                    .offset(x: offset.width + offsetState.width, y: offset.height + offsetState.height)
                    .gesture(SimultaneousGesture(
                        SimultaneousGesture(magnificationGestureToZoomImage, dragGestureToPanImage),
                        doubleTapGestureToResetImage
                    ))
            } else {
                loadingView
            }
        }
    }

    private var livePhotoView: some View {
        Group {
            if let livePhoto = viewModel.livePhoto {
                LivePhotoView(livePhoto: livePhoto)
                    .scaleEffect(self.scale * scaleState)
                    .offset(x: offset.width + offsetState.width, y: offset.height + offsetState.height)
                    .gesture(SimultaneousGesture(
                        SimultaneousGesture(magnificationGestureToZoomImage, dragGestureToPanImage),
                        doubleTapGestureToResetImage
                    ))
            } else {
                loadingView
            }
        }
    }

    private var closeButton: some View {
        let isVisionImpaired = UserDefaults.standard.bool(forKey: "visionImpairedCloseButton")
        let buttonSize: CGFloat = isVisionImpaired ? 1.5 : 1.0
        let buttonOpacity: Double = isVisionImpaired ? 1.0 : 0.7

        return Button(action: {
            stopAndReleasePlayer()
            self.isPresented = false
        }) {
            Image(systemName: "xmark")
                .resizable()
                .scaledToFit()
                .frame(width: 24 * buttonSize, height: 24 * buttonSize)
                .foregroundColor(.black)
                .padding()
                .background(Color.gray.opacity(buttonOpacity))
                .clipShape(Circle())
        }
        .accessibilityLabel("Close")
        .padding(.top, 70)
        .padding(.trailing, 20)
    }

    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
                .progressViewStyle(CircularProgressViewStyle(tint: .white))
            Spacer()
        }
    }

    private func loadAsset() {
        isAssetLoading = true
        viewModel.cancelVideoLoading()

        if currentAsset.mediaType == .video {
            loadVideo()
        } else if currentAsset.mediaSubtypes.contains(.photoLive) {
            loadLivePhoto()
        } else {
            loadImage()
            player = nil
        }
    }

    private func loadImage() {
        viewModel.getImage(for: currentAsset) { downloadedImage in
            DispatchQueue.main.async {
                self.image = downloadedImage
                self.isAssetLoading = false
                // Trigger prefetching right after the current image is loaded
                self.viewModel.prefetchImageForNextIndex(currentIndex: self.currentIndex)
            }
        }
    }

    private func loadLivePhoto() {
        viewModel.getLivePhoto(for: currentAsset) { livePhoto in
            DispatchQueue.main.async {
                self.viewModel.livePhoto = livePhoto
                self.isAssetLoading = false
                // Trigger prefetching right after the current image is loaded
                self.viewModel.prefetchImageForNextIndex(currentIndex: self.currentIndex)
            }
        }
    }

    private func loadVideo() {
        viewModel.getVideo(for: currentAsset) { playerItem in
            guard let playerItem = playerItem else {
                DispatchQueue.main.async {
                    self.isAssetLoading = false
                }
                return
            }
            self.setupPlayer(with: playerItem)
        }
    }

    private func setupPlayer(with playerItem: AVPlayerItem) {
        // Clean up any existing observers first
        cleanupPlayerObservers()

        playerItemStatusObserver = playerItem.observe(\.status, options: [.new, .old]) { item, _ in
            if item.status == .readyToPlay {
                DispatchQueue.main.async {
                    self.player?.play()
                    self.isAssetLoading = false
                }
            }
        }

        playerEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { _ in
            self.player?.seek(to: CMTime.zero)
        }

        self.player = AVPlayer(playerItem: playerItem)
    }

    private func cleanupPlayerObservers() {
        if let observer = playerItemStatusObserver {
            observer.invalidate()
            playerItemStatusObserver = nil
        }

        if let observer = playerEndObserver {
            NotificationCenter.default.removeObserver(observer)
            playerEndObserver = nil
        }
    }

    private func stopAndReleasePlayer() {
        DispatchQueue.main.async {
            self.player?.pause()
            self.player = nil
            self.cleanupPlayerObservers()
        }
    }

    private func cleanup() {
        stopAndReleasePlayer()
        self.image = nil
        self.viewModel.livePhoto = nil
        self.isAssetLoading = false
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

    var magnificationGestureToZoomImage: some Gesture {
        MagnificationGesture()
            .updating($scaleState) { currentState, gestureState, _ in
                gestureState = currentState
            }
            .onEnded { value in
                let newScale = scale * value
                let clampedScale = min(max(newScale, 1.0), 8.0)

                if clampedScale < scale {
                    let screenWidth = viewSize.width
                    let screenHeight = viewSize.height
                    let imageWidth = screenWidth * clampedScale
                    let imageHeight = screenHeight * clampedScale

                    let xOffset = min(max(offset.width + offsetState.width, -(imageWidth - screenWidth) / 2), (imageWidth - screenWidth) / 2)
                    let yOffset = min(max(offset.height + offsetState.height, -(imageHeight - screenHeight) / 2), (imageHeight - screenHeight) / 2)

                    offset = CGSize(width: xOffset, height: yOffset)
                }

                scale = clampedScale

                if scale == 1.0 {
                    isZoomed = false
                } else {
                    isZoomed = true
                }
            }
    }

    private var dragGestureToPanImage: some Gesture {
        DragGesture()
            .updating($offsetState) { currentState, gestureState, _ in
                if isZoomed {
                    gestureState = currentState.translation
                } else {
                    gestureState = CGSize.zero
                }
            }
            .onEnded { value in
                if isZoomed {
                    offset.height += value.translation.height
                    offset.width += value.translation.width
                }
            }
    }

    private var doubleTapGestureToResetImage: some Gesture {
        TapGesture(count: 2)
            .onEnded {
                withAnimation {
                    resetZoom()
                }
            }
    }

    private func resetZoom() {
        scale = 1.0
        offset = CGSize.zero
        isZoomed = false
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
        DragGesture()
            .onEnded { gesture in
                guard !self.isAssetLoading && !self.isTransitioning && self.scale == 1.0 else { return }
                if gesture.translation.width > 100 {
                    // logic for swiping right
                    if self.currentIndex == 0 {
                        self.bounce(towards: 1)
                    } else {
                        self.isTransitioning = true
                        self.stopAndReleasePlayer()
                        self.viewModel.cancelVideoLoading()
                        self.swipeDirection = .right
                        withAnimation {
                            self.currentIndex -= 1
                        }
                        // Delay loadAsset to ensure cleanup completes
                        DispatchQueue.main.asyncAfter(deadline: .now() + transitionDelay) {
                            self.loadAsset()
                            self.isTransitioning = false
                        }
                    }
                } else if gesture.translation.width < -100 {
                    // logic for swiping left
                    if self.currentIndex >= self.viewModel.images.count - 1 {
                        self.bounce(towards: -1)
                    } else {
                        self.isTransitioning = true
                        self.stopAndReleasePlayer()
                        self.viewModel.cancelVideoLoading()
                        self.swipeDirection = .left
                        withAnimation {
                            self.currentIndex += 1
                        }
                        // Delay loadAsset to ensure cleanup completes
                        DispatchQueue.main.asyncAfter(deadline: .now() + transitionDelay) {
                            self.loadAsset()
                            self.isTransitioning = false
                        }
                    }
                }
            }
    }
}
