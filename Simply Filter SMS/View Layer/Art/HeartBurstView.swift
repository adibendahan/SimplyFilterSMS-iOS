//
//  HeartBurstView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 23/12/2026.
//

import SwiftUI


struct HeartTap: Equatable {
    let id = UUID()
    let location: CGPoint
    let isTribute: Bool
    let isTributeUnlocked: Bool
    private let date: Date

    init(location: CGPoint, after previous: HeartTap?, isTributeUnlocked: Bool) {
        let now = Date.now
        let sincePrevious = previous.map { now.timeIntervalSince($0.date) } ?? .infinity
        let isDoubleTap = sincePrevious < HeartMotion.doubleTapInterval
        self.location = location
        self.date = now
        self.isTributeUnlocked = isTributeUnlocked
        self.isTribute = isTributeUnlocked && isDoubleTap
    }
}


//MARK: - View -
struct HeartBurstView: View {
    let tap: HeartTap?

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var bursts: [HeartBurst] = []
    @State private var tribute: HeartTribute?
    @State private var tributeTicks = 0

    private var isResting: Bool {
        return self.bursts.isEmpty && self.tribute == nil
    }

    var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(paused: self.isResting)) { timeline in
                Canvas { context, _ in
                    for burst in self.bursts {
                        burst.draw(at: timeline.date, in: context)
                    }
                    self.tribute?.draw(at: timeline.date, in: context)
                }
            }
            .onChange(of: self.tap) { _, tap in
                guard let tap else { return }
                self.play(tap, in: geometry.frame(in: .global))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .sensoryFeedback(.impact(weight: .light), trigger: self.tap)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: self.tributeTicks)
    }


    //MARK: - Private -
    private func play(_ tap: HeartTap, in frame: CGRect) {
        let origin = CGPoint(x: tap.location.x - frame.minX, y: tap.location.y - frame.minY)
        if tap.isTribute {
            self.playTribute(from: origin, in: frame.size)
        } else if !self.reduceMotion {
            self.addBurst(HeartBurst(tap: tap, origin: origin, size: frame.size))
        }
    }

    private func addBurst(_ burst: HeartBurst) {
        self.bursts.append(burst)
        Task {
            try? await Task.sleep(for: .seconds(HeartMotion.longestBurst))
            self.bursts.removeAll { $0.id == burst.id }
        }
    }

    private func playTribute(from origin: CGPoint, in size: CGSize) {
        guard self.tribute == nil else { return }
        self.tribute = HeartTribute(origin: origin, size: size, isStill: self.reduceMotion)
        Task {
            var elapsed: TimeInterval = 0
            for tick in TributeMotion.ticks {
                try? await Task.sleep(for: .seconds(tick - elapsed))
                self.tributeTicks += 1
                elapsed = tick
            }
            try? await Task.sleep(for: .seconds(TributeMotion.duration - elapsed))
            self.tribute = nil
        }
    }
}


//MARK: - Beat -
extension View {
    func heartBeat(tap: HeartTap?) -> some View {
        return self.modifier(HeartBeatModifier(tap: tap))
    }
}

private struct HeartBeatModifier: ViewModifier {
    let tap: HeartTap?

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: CGFloat(1), trigger: self.tap) { [reduceMotion] view, scale in
                view.scaleEffect(reduceMotion ? 1 : scale)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(HeartMotion.squeezedScale, duration: HeartMotion.squeezeTime)
                    CubicKeyframe(HeartMotion.poppedScale, duration: HeartMotion.popTime)
                    SpringKeyframe(1, duration: HeartMotion.settleTime, spring: .bouncy)
                }
            }
    }
}


//MARK: - Motion -
private enum HeartMotion {
    static let doubleTapInterval: TimeInterval = 0.4

    static let squeezedScale: CGFloat = 0.82
    static let poppedScale: CGFloat = 1.22
    static let squeezeTime: TimeInterval = 0.08
    static let popTime: TimeInterval = 0.12
    static let settleTime: TimeInterval = 0.5

    static let heartsPerBurst = 16
    static let drag: Double = 3
    static let reach: ClosedRange<Double> = -0.5...0.5
    static let rise: ClosedRange<Double> = 40...150
    static let fallSpeed: ClosedRange<Double> = 0.18...0.32
    static let swayDistance: ClosedRange<Double> = 6...20
    static let swaySpeed: ClosedRange<Double> = 1.4...2.8
    static let tilt: ClosedRange<Double> = 0.15...0.45
    static let launchStagger: ClosedRange<Double> = 0...0.12
    static let heartSize: ClosedRange<Double> = 9...24
    static let growTime: TimeInterval = 0.25
    static let flight: ClosedRange<TimeInterval> = 3.2...4.6
    static let fadeOut: TimeInterval = 0.9
    static let longestBurst: TimeInterval = 5
}

private enum TributeMotion {
    static let widthRatio: CGFloat = 0.84
    static let maxWidth: CGFloat = 420

    static let letterStagger: TimeInterval = 0.7
    static let launchStagger: ClosedRange<Double> = 0...0.3
    static let burstReach: ClosedRange<Double> = -0.42...0.42
    static let burstRise: ClosedRange<Double> = -30...120
    static let hangTime: TimeInterval = 0.25
    static let glideTime: TimeInterval = 1.5
    static let curve: ClosedRange<Double> = -60...60
    static let spin: ClosedRange<Double> = -2...2

    static let stirAngle: ClosedRange<Double> = 0.04...0.11
    static let stirSpeed: ClosedRange<Double> = 1.1...2.0
    static let stirFade: TimeInterval = 0.5

    static let release: TimeInterval = 5.4
    static let windStagger: TimeInterval = 0.9
    static let releaseStagger: ClosedRange<Double> = 0...0.3
    static let windReach: ClosedRange<Double> = 0.05...0.4
    static let windRise: ClosedRange<Double> = 0...90
    static let duration: TimeInterval = 11.3
    static let stillFade: TimeInterval = 0.6

    static let letterCenters: [Double] = [0.13, 0.42, 0.65, 0.89]
    static let ticks: [TimeInterval] = Self.letterCenters.map { center in
        return Self.hangTime + Self.glideTime + center * Self.letterStagger
    }
}


//MARK: - Burst -
private struct HeartBurst: Identifiable {
    let id: UUID
    private let start = Date.now
    private let hearts: [FallingHeart]

    init(tap: HeartTap, origin: CGPoint, size: CGSize) {
        self.id = tap.id
        var hearts: [FallingHeart] = []
        for _ in 0..<HeartMotion.heartsPerBurst {
            let reach = CGVector(dx: size.width * Double.random(in: HeartMotion.reach),
                                 dy: -Double.random(in: HeartMotion.rise))
            hearts.append(FallingHeart(origin: origin,
                                       reach: reach,
                                       size: Double.random(in: HeartMotion.heartSize),
                                       areaHeight: size.height,
                                       launchDelay: Double.random(in: HeartMotion.launchStagger),
                                       phase: Double.random(in: 0...(2 * .pi)),
                                       look: tap.isTributeUnlocked ? .randomPetal : .randomFlat))
        }
        self.hearts = hearts.sorted(by: { $0.size < $1.size })
    }

    func draw(at date: Date, in context: GraphicsContext) {
        let elapsed = date.timeIntervalSince(self.start)
        var artist = HeartArtist(context: context)
        for heart in self.hearts {
            let age = elapsed - heart.launchDelay
            guard age > 0 else { continue }
            let growth = min(age / HeartMotion.growTime, 1)
            heart.draw(with: &artist, at: age, scale: growth, in: context)
        }
    }
}


//MARK: - Tribute -
struct HeartTribute {
    private struct Petal {
        let heart: FallingHeart
        let angle: Double
        let gatherDelay: TimeInterval
        let burst: CGVector
        let curve: Double
        let spin: Double
        let stirAngle: Double
        let stirSpeed: Double
    }

    private let start = Date.now
    private let origin: CGPoint
    private let isStill: Bool
    private let petals: [Petal]

    static func prepare() {
        _ = PetalName.shared
    }

    init(origin: CGPoint, size: CGSize, isStill: Bool) {
        let width = min(size.width * TributeMotion.widthRatio, TributeMotion.maxWidth)
        var petals: [Petal] = []
        for spot in PetalName.shared.spots {
            let target = CGPoint(x: size.width / 2 + spot.center.x * width, y: size.height / 2 + spot.center.y * width)
            let progress = spot.center.x + 0.5
            let wind = CGVector(dx: size.width * Double.random(in: TributeMotion.windReach),
                                dy: -Double.random(in: TributeMotion.windRise))
            let release = TributeMotion.release + progress * TributeMotion.windStagger
            let heart = FallingHeart(origin: target,
                                     reach: wind,
                                     size: spot.size * width,
                                     areaHeight: size.height,
                                     launchDelay: release + Double.random(in: TributeMotion.releaseStagger),
                                     phase: 0,
                                     look: .petal(spot.tone))
            let burst = CGVector(dx: size.width * Double.random(in: TributeMotion.burstReach),
                                 dy: -Double.random(in: TributeMotion.burstRise))
            petals.append(Petal(heart: heart,
                                angle: spot.angle,
                                gatherDelay: progress * TributeMotion.letterStagger + Double.random(in: TributeMotion.launchStagger),
                                burst: burst,
                                curve: Double.random(in: TributeMotion.curve),
                                spin: Double.random(in: TributeMotion.spin),
                                stirAngle: Double.random(in: TributeMotion.stirAngle),
                                stirSpeed: Double.random(in: TributeMotion.stirSpeed)))
        }
        self.origin = origin
        self.isStill = isStill
        self.petals = petals
    }

    func draw(at date: Date, in context: GraphicsContext) {
        let elapsed = date.timeIntervalSince(self.start)
        var artist = HeartArtist(context: context)
        if self.isStill {
            self.drawStill(with: &artist, at: elapsed, in: context)
        } else {
            self.drawMoving(with: &artist, at: elapsed, in: context)
        }
    }


    //MARK: - Private -
    private func drawStill(with artist: inout HeartArtist, at elapsed: TimeInterval, in context: GraphicsContext) {
        let fadeIn = elapsed / TributeMotion.stillFade
        let fadeOut = (TributeMotion.release - elapsed) / TributeMotion.stillFade
        var stillContext = context
        stillContext.opacity = min(max(min(fadeIn, fadeOut), 0), 1)
        for petal in self.petals {
            petal.heart.draw(with: &artist, at: 0, scale: 1, turnedBy: petal.angle, in: stillContext)
        }
    }

    private func drawMoving(with artist: inout HeartArtist, at elapsed: TimeInterval, in context: GraphicsContext) {
        for petal in self.petals {
            let gatherAge = elapsed - petal.gatherDelay
            guard gatherAge > 0 else { continue }

            let fallAge = max(elapsed - petal.heart.launchDelay, 0)
            let glide = self.glideProgress(at: gatherAge)
            let offset = self.gatherOffset(of: petal, at: gatherAge, progress: glide)
            let growth = min(gatherAge / HeartMotion.growTime, 1)
            let angle = petal.angle + petal.spin * (1 - glide) + self.stir(of: petal, at: elapsed)
            var petalContext = context
            petalContext.translateBy(x: offset.width, y: offset.height)
            petal.heart.draw(with: &artist, at: fallAge, scale: growth, turnedBy: angle, in: petalContext)
        }
    }

    private func glideProgress(at age: TimeInterval) -> Double {
        let time = min(max((age - TributeMotion.hangTime) / TributeMotion.glideTime, 0), 1)
        return time * time * time * (time * (time * 6 - 15) + 10)
    }

    private func gatherOffset(of petal: Petal, at age: TimeInterval, progress: Double) -> CGSize {
        let burst = 1 - exp(-HeartMotion.drag * age)
        let hangX = self.origin.x + petal.burst.dx * burst
        let hangY = self.origin.y + petal.burst.dy * burst
        let bend = sin(progress * .pi) * petal.curve
        return CGSize(width: (hangX - petal.heart.origin.x) * (1 - progress) + bend,
                      height: (hangY - petal.heart.origin.y) * (1 - progress))
    }

    private func stir(of petal: Petal, at elapsed: TimeInterval) -> Double {
        let settled = petal.gatherDelay + TributeMotion.hangTime + TributeMotion.glideTime
        let age = max(elapsed - settled, 0)
        let strength = min(age / TributeMotion.stirFade, 1)
        return sin(age * petal.stirSpeed) * petal.stirAngle * strength
    }
}


//MARK: - Petal Name -
private struct PetalName {
    struct Spot {
        let center: CGPoint
        let size: Double
        let angle: Double
        let tone: Int
    }

    static let shared = PetalName()

    let spots: [Spot]

    private static let name = "Dana"
    private static let letterSpacing: CGFloat = 4
    private static let sizes: [Double] = [0.0386, 0.0297, 0.0237, 0.0178, 0.0134]
    private static let attemptsPerSize = 4000
    private static let edgeReach: Double = 0.3
    private static let closeness: Double = 0.44
    private static let angle: ClosedRange<Double> = -0.45...0.45

    private init() {
        let outline = Self.outline()
        let bounds = outline.boundingBoxOfPath
        var random = SteadyRandom(seed: 7)
        var spots: [Spot] = []
        for size in Self.sizes {
            for _ in 0..<Self.attemptsPerSize {
                let point = CGPoint(x: Double.random(in: bounds.minX...bounds.maxX, using: &random),
                                    y: Double.random(in: bounds.minY...bounds.maxY, using: &random))
                let center = CGPoint(x: (point.x - bounds.midX) / bounds.width, y: (bounds.midY - point.y) / bounds.width)
                let reach = size * bounds.width * Self.edgeReach
                guard Self.isInside(outline, point: point, reach: reach) else { continue }
                guard Self.isFree(center, size: size, among: spots) else { continue }
                spots.append(Spot(center: center,
                                  size: size,
                                  angle: Double.random(in: Self.angle, using: &random),
                                  tone: Int.random(in: 0..<PetalTone.all.count, using: &random)))
            }
        }
        self.spots = spots.reversed()
    }


    //MARK: - Private -
    private static func isInside(_ outline: CGPath, point: CGPoint, reach: Double) -> Bool {
        let edges = [point,
                     CGPoint(x: point.x + reach, y: point.y),
                     CGPoint(x: point.x - reach, y: point.y),
                     CGPoint(x: point.x, y: point.y + reach),
                     CGPoint(x: point.x, y: point.y - reach)]
        return edges.allSatisfy { outline.contains($0) }
    }

    private static func isFree(_ center: CGPoint, size: Double, among spots: [Spot]) -> Bool {
        return spots.allSatisfy { spot in
            let distance = hypot(spot.center.x - center.x, spot.center.y - center.y)
            return distance > (spot.size + size) * Self.closeness
        }
    }

    private static func outline() -> CGPath {
        let base = UIFont.systemFont(ofSize: 100, weight: .bold)
        let descriptor = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
        let font = UIFont(descriptor: descriptor, size: 100) as CTFont
        let characters = Array(Self.name.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        var advances = [CGSize](repeating: .zero, count: characters.count)
        CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, characters.count)

        let outline = CGMutablePath()
        var x: CGFloat = 0
        for (glyph, advance) in zip(glyphs, advances) {
            if let letter = CTFontCreatePathForGlyph(font, glyph, nil) {
                outline.addPath(letter, transform: CGAffineTransform(translationX: x, y: 0))
            }
            x += advance.width + Self.letterSpacing
        }
        return outline
    }
}

private struct SteadyRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        self.state = self.state &* 6364136223846793005 &+ 1442695040888963407
        var value = self.state
        value = (value ^ (value >> 30)) &* 0xbf58476d1ce4e5b9
        value = (value ^ (value >> 27)) &* 0x94d049bb133111eb
        return value ^ (value >> 31)
    }
}


//MARK: - Look -
private enum HeartLook {
    case flat(Color)
    case petal(Int)

    private static let flatColors: [Color] = [.red, .red, .pink, .pink.opacity(0.7), .red.opacity(0.75)]

    static var randomFlat: HeartLook {
        return .flat(Self.flatColors.randomElement() ?? .red)
    }

    static var randomPetal: HeartLook {
        return .petal(Int.random(in: 0..<PetalTone.all.count))
    }
}

private struct PetalTone {
    let light: UIColor
    let dark: UIColor

    static let imageScale: CGFloat = 1.5
    static let all: [PetalTone] = [PetalTone(light: UIColor(red: 1.0, green: 0.42, blue: 0.51, alpha: 1), dark: UIColor(red: 0.88, green: 0.06, blue: 0.23, alpha: 1)),
                                   PetalTone(light: UIColor(red: 1.0, green: 0.56, blue: 0.64, alpha: 1), dark: UIColor(red: 0.94, green: 0.21, blue: 0.35, alpha: 1)),
                                   PetalTone(light: UIColor(red: 0.95, green: 0.23, blue: 0.34, alpha: 1), dark: UIColor(red: 0.70, green: 0.02, blue: 0.17, alpha: 1)),
                                   PetalTone(light: UIColor(red: 1.0, green: 0.70, blue: 0.76, alpha: 1), dark: UIColor(red: 1.0, green: 0.42, blue: 0.54, alpha: 1)),
                                   PetalTone(light: UIColor(red: 0.91, green: 0.15, blue: 0.29, alpha: 1), dark: UIColor(red: 0.60, green: 0.02, blue: 0.16, alpha: 1))]
    static let images: [Image] = Self.all.map { Image(uiImage: $0.render()) }


    //MARK: - Private -
    private static let canvasSize: CGFloat = 48
    private static let shadowOffset = CGSize(width: 0, height: 2.5)
    private static let shadowBlur: CGFloat = 4.5
    private static let shadowColor = UIColor(red: 0.5, green: 0, blue: 0.1, alpha: 0.32)

    private func render() -> UIImage {
        let side = Self.canvasSize
        let heartWidth = side / Self.imageScale
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { renderContext in
            let context = renderContext.cgContext
            let transform = CGAffineTransform(translationX: side / 2, y: side / 2).scaledBy(x: heartWidth, y: heartWidth)
            let heart = Self.heart.applying(transform).cgPath
            let colors = [self.light.cgColor, self.dark.cgColor] as CFArray
            context.setShadow(offset: Self.shadowOffset, blur: Self.shadowBlur, color: Self.shadowColor.cgColor)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.addPath(heart)
            context.clip()
            if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: nil) {
                context.drawLinearGradient(gradient,
                                           start: CGPoint(x: side * 0.33, y: side * 0.17),
                                           end: CGPoint(x: side * 0.63, y: side * 0.83),
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            context.endTransparencyLayer()
        }
    }

    private static let heart = Path { path in
        path.move(to: CGPoint(x: 0, y: 0.46))
        path.addCurve(to: CGPoint(x: -0.5, y: -0.16), control1: CGPoint(x: -0.2, y: 0.3), control2: CGPoint(x: -0.5, y: 0.1))
        path.addCurve(to: CGPoint(x: 0, y: -0.25), control1: CGPoint(x: -0.5, y: -0.5), control2: CGPoint(x: -0.1, y: -0.53))
        path.addCurve(to: CGPoint(x: 0.5, y: -0.16), control1: CGPoint(x: 0.1, y: -0.53), control2: CGPoint(x: 0.5, y: -0.5))
        path.addCurve(to: CGPoint(x: 0, y: 0.46), control1: CGPoint(x: 0.5, y: 0.1), control2: CGPoint(x: 0.2, y: 0.3))
        path.closeSubpath()
    }
}

private struct HeartArtist {
    private var flat: GraphicsContext.ResolvedImage
    private let petals: [GraphicsContext.ResolvedImage]

    init(context: GraphicsContext) {
        self.flat = context.resolve(Image(systemName: "heart.fill"))
        self.petals = PetalTone.images.map { context.resolve($0) }
    }

    mutating func draw(_ look: HeartLook, width: Double, in context: GraphicsContext) {
        switch look {
        case .flat(let color):
            let height = width * self.flat.size.height / self.flat.size.width
            self.flat.shading = .color(color)
            context.draw(self.flat, in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
        case .petal(let tone):
            let side = width * PetalTone.imageScale
            context.draw(self.petals[tone], in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }
}


//MARK: - Falling Heart -
private struct FallingHeart {
    let origin: CGPoint
    let size: Double
    let launchDelay: TimeInterval
    private let look: HeartLook
    private let flight: TimeInterval
    private let velocity: CGVector
    private let fallSpeed: Double
    private let swayDistance: Double
    private let swaySpeed: Double
    private let tilt: Double
    private let phase: Double

    init(origin: CGPoint, reach: CGVector, size: Double, areaHeight: CGFloat, launchDelay: TimeInterval, phase: Double, look: HeartLook) {
        self.origin = origin
        self.size = size
        self.launchDelay = launchDelay
        self.look = look
        self.flight = Double.random(in: HeartMotion.flight)
        self.fallSpeed = areaHeight * Double.random(in: HeartMotion.fallSpeed)
        let swaySide: Double = Bool.random() ? 1 : -1
        self.swayDistance = Double.random(in: HeartMotion.swayDistance) * swaySide
        self.swaySpeed = Double.random(in: HeartMotion.swaySpeed)
        self.tilt = Double.random(in: HeartMotion.tilt)
        self.phase = phase
        self.velocity = CGVector(dx: reach.dx * HeartMotion.drag, dy: reach.dy * HeartMotion.drag - self.fallSpeed)
    }

    func draw(with artist: inout HeartArtist, at age: TimeInterval, scale: Double, turnedBy angle: Double = 0, in context: GraphicsContext) {
        guard age < self.flight else { return }
        let position = self.position(at: age)
        let swing = sin(age * self.swaySpeed + self.phase)

        var heartContext = context
        heartContext.opacity *= min((self.flight - age) / HeartMotion.fadeOut, 1)
        heartContext.translateBy(x: position.x, y: position.y)
        heartContext.rotate(by: .radians(swing * self.tilt + angle))
        artist.draw(self.look, width: self.size * scale, in: heartContext)
    }


    //MARK: - Private -
    private func position(at age: TimeInterval) -> CGPoint {
        let slowdown = (1 - exp(-HeartMotion.drag * age)) / HeartMotion.drag
        let sway = sin(age * self.swaySpeed + self.phase) - sin(self.phase)
        let swayGrowth = min(age, 1)
        let x = self.origin.x + self.velocity.dx * slowdown + self.swayDistance * sway * swayGrowth
        let y = self.origin.y + self.fallSpeed * age + (self.velocity.dy - self.fallSpeed) * slowdown
        return CGPoint(x: x, y: y)
    }
}
