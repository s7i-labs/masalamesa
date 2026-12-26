import SwiftUI

/// A card that follows the finger, and leaves to the right as done or to the left for later.
struct SwipeCard<Content: View>: View {
    let canPutOff: Bool
    let onSwipe: (Swipe) -> Void
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var moved: CGFloat = 0
    @State private var width: CGFloat = 1
    @State private var isLeaving = false
    /// Nil until it's clear whether they swipe or scroll.
    @State private var isSwiping: Bool?

    var body: some View {
        content
            // Or a swipe that starts on a button would also press it.
            .disabled(isSwiping == true || isLeaving)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.paperRaised)
            .overlay(alignment: .top) { stamp }
            .clipShape(.rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.hairline) }
            .background { nextCard }
            .rotationEffect(reducesMotion ? .zero : .degrees(moved / width * 10), anchor: .bottom)
            .offset(x: moved)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = max(1, $0) }
            .simultaneousGesture(drag)
            .allowsHitTesting(!isLeaving)
    }

    /// An edge below, so that it looks like a stack.
    private var nextCard: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(.hairline)
            .padding(.horizontal, 14)
            .offset(y: 8)
            .opacity(moved == 0 ? 1 : 0)
            .accessibilityHidden(true)
    }

    /// What letting go here would do.
    @ViewBuilder private var stamp: some View {
        if let swipe = CardDrag.swipe(moved: moved, heading: moved, width: width, canPutOff: canPutOff) {
            let isDone = swipe == .done
            Label(isDone ? .Cooking.done : .Cooking.later, systemImage: isDone ? "checkmark" : "arrow.left")
                .font(.title2.bold())
                .foregroundStyle(isDone ? Color.masa : .paper)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(isDone ? Color.chile : .ink, in: .capsule)
                .padding(.top, 14)
                .accessibilityHidden(true)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                if isSwiping == nil { isSwiping = abs(value.translation.width) > abs(value.translation.height) }
                if isSwiping == true { moved = value.translation.width }
            }
            .onEnded { value in
                defer { isSwiping = nil }
                guard isSwiping == true else { return }
                let swipe = CardDrag.swipe(
                    moved: value.translation.width, heading: value.predictedEndTranslation.width, width: width,
                    canPutOff: canPutOff
                )
                if let swipe { leave(swipe) } else { withAnimation(.spring(duration: 0.3)) { moved = 0 } }
            }
    }

    private func leave(_ swipe: Swipe) {
        isLeaving = true
        withAnimation(.easeOut(duration: reducesMotion ? 0.01 : 0.2)) {
            moved = (swipe == .done ? 1.4 : -1.4) * width
        } completion: {
            onSwipe(swipe)
            // If it couldn't be saved, the same card is still on top.
            moved = 0
            isLeaving = false
        }
    }
}
