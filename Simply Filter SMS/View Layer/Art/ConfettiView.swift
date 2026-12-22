//
//  ConfettiView.swift
//  Simply Filter SMS
//

import SwiftUI


//MARK: - View -
struct ConfettiView: View {
    let tier: TipTier

    @State private var show: ConfettiShow?
    @State private var firedVolleys = 0

    var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(paused: self.show == nil)) { timeline in
                Canvas { context, _ in
                    guard let show = self.show else { return }
                    let elapsed = timeline.date.timeIntervalSince(show.start)
                    show.draw(at: elapsed, in: context)
                } symbols: {
                    Image(systemName: "bolt.shield.fill")
                        .font(.system(size: ConfettiMotion.shieldSize, weight: .bold))
                        .foregroundStyle(.white)
                        .tag(ConfettiShape.shield)
                }
            }
            .task {
                await self.play(in: geometry.size)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .sensoryFeedback(.impact(weight: .heavy), trigger: self.firedVolleys)
    }


    //MARK: - Private -
    private func play(in size: CGSize) async {
        let volleys = self.tier.confettiVolleys
        self.show = ConfettiShow(volleys: volleys, size: size, start: .now + ConfettiMotion.sheetClosingTime)
        try? await Task.sleep(for: .seconds(ConfettiMotion.sheetClosingTime))
        guard !Task.isCancelled else { return }
        var elapsed: TimeInterval = 0
        for volley in volleys {
            try? await Task.sleep(for: .seconds(volley.delay - elapsed))
            guard !Task.isCancelled else { return }
            self.firedVolleys += 1
            elapsed = volley.delay
        }
        try? await Task.sleep(for: .seconds(ConfettiMotion.longestFlight))
        guard !Task.isCancelled else { return }
        self.show = nil
    }
}


//MARK: - Volley -
struct ConfettiVolley {
    enum Cannon: CaseIterable {
        case left, right
    }

    let delay: TimeInterval
    let cannons: [Cannon]
    let piecesPerCannon: Int
    let height: ClosedRange<Double>
}

private extension TipTier {
    var confettiVolleys: [ConfettiVolley] {
        switch self {
        case .small:
            return [ConfettiVolley(delay: 0, cannons: [.left, .right], piecesPerCannon: 40, height: 0.45...1.05)]
        case .medium:
            return [ConfettiVolley(delay: 0, cannons: [.left, .right], piecesPerCannon: 60, height: 0.5...1.08),
                    ConfettiVolley(delay: 0.45, cannons: [.left, .right], piecesPerCannon: 35, height: 0.4...1.0)]
        case .large:
            return [ConfettiVolley(delay: 0, cannons: [.left], piecesPerCannon: 80, height: 0.55...1.08),
                    ConfettiVolley(delay: 0.22, cannons: [.right], piecesPerCannon: 80, height: 0.55...1.08),
                    ConfettiVolley(delay: 0.75, cannons: [.left, .right], piecesPerCannon: 70, height: 0.6...1.12)]
        }
    }
}


//MARK: - Motion -
private enum ConfettiMotion {
    static let sheetClosingTime: TimeInterval = 0.35
    static let drag: Double = 2.6
    static let fallSpeed: ClosedRange<Double> = 0.17...0.3
    static let swayDistance: ClosedRange<Double> = 8...26
    static let swaySpeed: ClosedRange<Double> = 1.6...3.4
    static let tumbleSpeed: ClosedRange<Double> = 5...13
    static let turnSpeed: ClosedRange<Double> = -3...3
    static let spread: ClosedRange<Double> = -0.26...0.26
    static let launchStagger: ClosedRange<Double> = 0...0.28
    static let depth: ClosedRange<Double> = 0.55...1.35
    static let flight: ClosedRange<Double> = 3.8...4.6
    static let longestFlight: TimeInterval = 4.9
    static let fadeOut: Double = 0.5
    static let edgeOffset: CGFloat = 16
    static let cannonInset: ClosedRange<Double> = 0.02...0.14
    static let backShade: Double = 0.38
    static let glint: Double = 0.55
    static let shieldSize: CGFloat = 15
}


//MARK: - Piece -
private enum ConfettiShape {
    case strip, circle, ribbon, shield

    static let mix: [ConfettiShape] = [.strip, .strip, .strip, .strip, .circle, .circle, .ribbon, .ribbon, .shield]
}

private struct ConfettiPiece {
    let shape: ConfettiShape
    let color: Color
    let launchTime: TimeInterval
    let origin: CGPoint
    let velocity: CGVector
    let depth: Double
    let fallSpeed: Double
    let swayDistance: Double
    let swaySpeed: Double
    let phase: Double
    let tumbleSpeed: Double
    let turnSpeed: Double
    let flight: TimeInterval

    func position(at age: TimeInterval) -> CGPoint {
        let slowdown = (1 - exp(-ConfettiMotion.drag * age)) / ConfettiMotion.drag
        let sway = sin(age * self.swaySpeed + self.phase) - sin(self.phase)
        let swayGrowth = min(age, 1)
        let x = self.origin.x + self.velocity.dx * slowdown + self.swayDistance * sway * swayGrowth
        let y = self.origin.y + self.fallSpeed * age + (self.velocity.dy - self.fallSpeed) * slowdown
        return CGPoint(x: x, y: y)
    }

    func opacity(at age: TimeInterval) -> Double {
        let remaining = self.flight - age
        return min(max(remaining / ConfettiMotion.fadeOut, 0), 1)
    }
}


//MARK: - Show -
private struct ConfettiShow {
    let start: Date
    private let pieces: [ConfettiPiece]
    private let size: CGSize

    private static let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]

    init(volleys: [ConfettiVolley], size: CGSize, start: Date) {
        self.start = start
        self.size = size
        var pieces: [ConfettiPiece] = []
        for volley in volleys {
            for cannon in volley.cannons {
                for _ in 0..<volley.piecesPerCannon {
                    pieces.append(Self.makePiece(volley: volley, cannon: cannon, size: size))
                }
            }
        }
        self.pieces = pieces.sorted(by: { $0.depth < $1.depth })
    }

    func draw(at elapsed: TimeInterval, in context: GraphicsContext) {
        let shield = context.resolveSymbol(id: ConfettiShape.shield)
        for piece in self.pieces {
            let age = elapsed - piece.launchTime
            guard age > 0, age < piece.flight else { continue }
            self.draw(piece, at: age, shield: shield, in: context)
        }
    }


    //MARK: - Private -
    private func draw(_ piece: ConfettiPiece, at age: TimeInterval, shield: GraphicsContext.ResolvedSymbol?, in context: GraphicsContext) {
        let position = piece.position(at: age)
        guard position.y < self.size.height + ConfettiMotion.edgeOffset * 2 else { return }

        let facing = cos(age * piece.tumbleSpeed + piece.phase)
        var pieceContext = context
        pieceContext.opacity = piece.opacity(at: age)
        pieceContext.translateBy(x: position.x, y: position.y)
        pieceContext.rotate(by: .radians(piece.phase + age * piece.turnSpeed))
        pieceContext.scaleBy(x: piece.depth, y: piece.depth)

        switch piece.shape {
        case .strip:
            pieceContext.scaleBy(x: 1, y: facing)
            let path = Path(roundedRect: CGRect(x: -6, y: -4, width: 12, height: 8), cornerRadius: 1.5)
            self.fill(path, color: piece.color, facing: facing, in: pieceContext)
        case .circle:
            pieceContext.scaleBy(x: 1, y: facing)
            let path = Path(ellipseIn: CGRect(x: -4.5, y: -4.5, width: 9, height: 9))
            self.fill(path, color: piece.color, facing: facing, in: pieceContext)
        case .ribbon:
            let path = self.ribbonPath(phase: age * piece.tumbleSpeed + piece.phase)
            let style = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            pieceContext.stroke(path, with: .color(piece.color), style: style)
        case .shield:
            guard let shield else { return }
            pieceContext.scaleBy(x: facing, y: 1)
            pieceContext.addFilter(.colorMultiply(piece.color))
            pieceContext.draw(shield, at: .zero)
        }
    }

    private func fill(_ path: Path, color: Color, facing: Double, in context: GraphicsContext) {
        context.fill(path, with: .color(color))
        let isBack = facing < 0
        if isBack {
            context.fill(path, with: .color(.black.opacity(ConfettiMotion.backShade * -facing)))
        } else {
            let glint = pow(facing, 12) * ConfettiMotion.glint
            context.fill(path, with: .color(.white.opacity(glint)))
        }
    }

    private func ribbonPath(phase: Double) -> Path {
        let length: Double = 24
        let steps = 32
        var path = Path()
        for step in 0...steps {
            let progress = Double(step) / Double(steps)
            let x = (progress - 0.5) * length
            let y = sin(progress * .pi * 2.5 + phase) * 4
            let point = CGPoint(x: x, y: y)
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }

    private static func launchReach(toRise rise: Double, fallSpeed: Double) -> Double {
        let fallPerDrag = fallSpeed / ConfettiMotion.drag
        var reach = rise
        for _ in 0..<4 {
            reach = rise + fallPerDrag * log(1 + reach / fallPerDrag)
        }
        return reach
    }

    private static func makePiece(volley: ConfettiVolley, cannon: ConfettiVolley.Cannon, size: CGSize) -> ConfettiPiece {
        let isLeft = cannon == .left
        let inset = size.width * Double.random(in: ConfettiMotion.cannonInset)
        let originX = isLeft ? inset : size.width - inset
        let origin = CGPoint(x: originX, y: size.height + ConfettiMotion.edgeOffset)

        let depth = Double.random(in: ConfettiMotion.depth)
        let fallSpeed = size.height * Double.random(in: ConfettiMotion.fallSpeed) * (0.7 + depth * 0.3)
        let height = Double.random(in: volley.height)
        let spread = Double.random(in: ConfettiMotion.spread)
        let reachX = size.width * (0.32 + spread * 1.4) * height
        let reachY = Self.launchReach(toRise: size.height * height, fallSpeed: fallSpeed)
        let direction: Double = isLeft ? 1 : -1
        let velocity = CGVector(dx: direction * reachX * ConfettiMotion.drag,
                                dy: -reachY * ConfettiMotion.drag)

        return ConfettiPiece(shape: ConfettiShape.mix.randomElement() ?? .strip,
                             color: self.colors.randomElement() ?? .red,
                             launchTime: volley.delay + Double.random(in: ConfettiMotion.launchStagger),
                             origin: origin,
                             velocity: velocity,
                             depth: depth,
                             fallSpeed: fallSpeed,
                             swayDistance: Double.random(in: ConfettiMotion.swayDistance),
                             swaySpeed: Double.random(in: ConfettiMotion.swaySpeed),
                             phase: Double.random(in: 0...(2 * .pi)),
                             tumbleSpeed: Double.random(in: ConfettiMotion.tumbleSpeed),
                             turnSpeed: Double.random(in: ConfettiMotion.turnSpeed),
                             flight: Double.random(in: ConfettiMotion.flight))
    }
}
