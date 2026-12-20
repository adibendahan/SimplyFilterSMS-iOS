//
//  HorizontalDragRecognizer.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 03/04/2026.
//

import SwiftUI
import UIKit


//MARK: - Modifier -
extension View {
    func horizontalDragSelection<T>(_ selection: Binding<T>, options: [T], reduceMotion: Bool) -> some View where T: Equatable {
        return self.modifier(HorizontalDragSelection(selection: selection, options: options, reduceMotion: reduceMotion))
    }
}

private struct HorizontalDragSelection<T: Equatable>: ViewModifier {
    @Binding var selection: T
    let options: [T]
    let reduceMotion: Bool

    @Environment(\.layoutDirection) private var layoutDirection
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onGeometryChange(for: CGFloat.self) { proxy in
                    return proxy.size.width
                } action: { width in
                    self.width = width
                }
                .gesture(HorizontalDragGesture(selection: self.$selection, options: self.options, reduceMotion: self.reduceMotion, width: self.width, isRightToLeft: self.isRightToLeft))
        } else {
            content
                .background(
                    HorizontalDragRecognizer(selection: self.$selection, options: self.options, reduceMotion: self.reduceMotion, isRightToLeft: self.isRightToLeft)
                )
        }
    }

    private var isRightToLeft: Bool {
        return self.layoutDirection == .rightToLeft
    }
}


//MARK: - Selection -
private enum HorizontalDrag {
    static let animation = Animation.spring(response: 0.28, dampingFraction: 0.72)

    static func select<T: Equatable>(atX x: CGFloat, width: CGFloat, isRightToLeft: Bool, selection: Binding<T>, options: [T], reduceMotion: Bool) {
        let segmentWidth = width / CGFloat(options.count)
        guard segmentWidth > 0 else { return }
        let leadingX: CGFloat
        if isRightToLeft {
            leadingX = width - x
        } else {
            leadingX = x
        }
        let rawIndex = Int((leadingX - segmentWidth / 3.0) / segmentWidth)
        let index = min(max(rawIndex, 0), options.count - 1)
        let option = options[index]
        guard selection.wrappedValue != option else { return }
        withAnimation(reduceMotion ? nil : self.animation) {
            selection.wrappedValue = option
        }
    }

    @MainActor static func isHorizontal(_ pan: UIPanGestureRecognizer) -> Bool {
        let velocity = pan.velocity(in: pan.view)
        return abs(velocity.x) > abs(velocity.y)
    }
}


//MARK: - Gesture (iOS 18+) -
@available(iOS 18.0, *)
private struct HorizontalDragGesture<T: Equatable>: UIGestureRecognizerRepresentable {
    @Binding var selection: T
    let options: [T]
    let reduceMotion: Bool
    let width: CGFloat
    let isRightToLeft: Bool

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        return Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        if recognizer.state == .began {
            recognizer.view?.window?.endEditing(true)
        }
        guard recognizer.state == .changed else { return }
        let location = context.converter.localLocation
        HorizontalDrag.select(atX: location.x, width: self.width, isRightToLeft: self.isRightToLeft, selection: self.$selection, options: self.options, reduceMotion: self.reduceMotion)
    }

    class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            return HorizontalDrag.isHorizontal(pan)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            return other is UIPanGestureRecognizer
        }
    }
}


//MARK: - Recognizer (iOS 17) -
class HorizontalDragHostView: UIView {
    var panGesture: UIPanGestureRecognizer?
    private weak var installedOn: UIView?

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        if let pan = self.panGesture, let old = self.installedOn {
            old.removeGestureRecognizer(pan)
            self.installedOn = nil
        }
        if let pan = self.panGesture, let sup = self.superview {
            sup.addGestureRecognizer(pan)
            self.installedOn = sup
        }
    }
}

private struct HorizontalDragRecognizer<T: Equatable>: UIViewRepresentable {
    @Binding var selection: T
    let options: [T]
    let reduceMotion: Bool
    let isRightToLeft: Bool

    func makeCoordinator() -> Coordinator {
        return Coordinator(selection: self.$selection, options: self.options, reduceMotion: self.reduceMotion, isRightToLeft: self.isRightToLeft)
    }

    func makeUIView(context: Context) -> HorizontalDragHostView {
        let view = HorizontalDragHostView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.delegate = context.coordinator
        view.panGesture = pan
        return view
    }

    func updateUIView(_ uiView: HorizontalDragHostView, context: Context) {
        context.coordinator.selection = self.$selection
        context.coordinator.options = self.options
        context.coordinator.reduceMotion = self.reduceMotion
        context.coordinator.isRightToLeft = self.isRightToLeft
    }

    class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var selection: Binding<T>
        var options: [T]
        var reduceMotion: Bool
        var isRightToLeft: Bool

        init(selection: Binding<T>, options: [T], reduceMotion: Bool, isRightToLeft: Bool) {
            self.selection = selection
            self.options = options
            self.reduceMotion = reduceMotion
            self.isRightToLeft = isRightToLeft
        }

        @objc func handlePan(_ pan: UIPanGestureRecognizer) {
            if pan.state == .began {
                pan.view?.window?.endEditing(true)
            }
            guard pan.state == .changed, let view = pan.view else { return }
            let location = pan.location(in: view)
            HorizontalDrag.select(atX: location.x, width: view.bounds.width, isRightToLeft: self.isRightToLeft, selection: self.selection, options: self.options, reduceMotion: self.reduceMotion)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            return HorizontalDrag.isHorizontal(pan)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            return other is UIPanGestureRecognizer
        }
    }
}
