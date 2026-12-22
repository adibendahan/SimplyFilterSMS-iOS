//
//  TipJarView.swift
//  Simply Filter SMS
//

import SwiftUI
import StoreKit


//MARK: - View -
struct TipJarView: View {

    @Environment(\.dismiss)
    var dismiss

    @Environment(\.verticalSizeClass)
    var verticalSizeClass

    @AppDesign.Scaled(.headerIcon) private var heartSizeRegular: CGFloat
    @AppDesign.Scaled(.headerIconLandscape) private var heartSizeCompact: CGFloat
    @AppDesign.Scaled(.signature) private var signatureHeight: CGFloat

    @State private var model: ViewModel

    @State private var hasAppeared = false
    @State private var heartTap: HeartTap?
    @State private var isTributeUnlocked = false

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    private var isCompact: Bool {
        return self.verticalSizeClass == .compact
    }

    private var isTipContentRevealed: Bool {
        return self.hasAppeared && !self.model.isLoading
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    VStack(spacing: 0) {
                        self.headerSection
                        Spacer(minLength: self.isCompact ? AppDesign.Spacing.item : AppDesign.Spacing.rowMargin)
                        self.tipSection
                        self.footerSection
                    }
                    .padding(.horizontal, AppDesign.Spacing.rowMargin)
                    .frame(minHeight: geometry.size.height)
                }
            }
            .overlay {
                HeartBurstView(tap: self.heartTap)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        self.dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(Color.text)
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                }
            }
            .onChange(of: self.model.shouldDismiss) { _, shouldDismiss in
                if shouldDismiss { self.dismiss() }
            }
            .onAppear {
                self.hasAppeared = true
                self.model.startIfNeeded()
            }
        }
    }

    @ViewBuilder
    private var headerSection: some View {
        VStack(spacing: 0) {
            Image(systemName: "heart.fill")
                .font(.system(size: self.isCompact ? self.heartSizeCompact : self.heartSizeRegular))
                .foregroundStyle(.red)
                .accessibilityHidden(true)
                .breathe()
                .bounceOnAppear(isShown: self.hasAppeared, delay: TipJarMotion.heartBounceDelay)
                .heartBeat(tap: self.heartTap)
                .contentShape(Rectangle())
                .simultaneousGesture(SpatialTapGesture(coordinateSpace: .global).onEnded { tap in
                    self.tapHeart(at: tap.location)
                })
                .padding(.vertical, self.isCompact ? AppDesign.Spacing.tight : AppDesign.Spacing.rowMargin)
                .entrance(isShown: self.hasAppeared, delay: TipJarMotion.heartDelay, rise: 0, scale: TipJarMotion.heartStartScale, blur: TipJarMotion.heartBlur, animation: TipJarMotion.heartAnimation)

            VStack(spacing: 0) {
                Text("tipJar_header"~)
                    .font(self.isCompact ? .strong : .hero)
                    .multilineTextAlignment(.center)

                Text("tipJar_subheader"~)
                    .font(.plain)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, AppDesign.Spacing.rowMargin)
                    .padding(.top, AppDesign.Spacing.item)
            }
            .settle(isShown: self.hasAppeared, delay: TipJarMotion.textDelay)

            Image("TipJarSignature")
                .resizable()
                .scaledToFit()
                .frame(height: self.signatureHeight)
                .foregroundStyle(.tint)
                .writeOn(isShown: self.hasAppeared, delay: TipJarMotion.signatureDelay, duration: TipJarMotion.signatureDuration)
                .contentShape(Rectangle().inset(by: -AppDesign.Spacing.item))
                .onTapGesture(count: 2) {
                    self.isTributeUnlocked = true
                    HeartTribute.prepare()
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, AppDesign.Spacing.rowMargin)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var tipSection: some View {
        VStack(alignment: .leading, spacing: AppDesign.Spacing.item) {
            Text("tipJar_chooseATip"~)
                .font(.small)
                .foregroundStyle(Color.textSecondary)
                .textCase(.uppercase)
                .padding(.leading, AppDesign.Spacing.tight)
                .settle(isShown: self.hasAppeared, delay: TipJarMotion.pickerDelay)

            if !self.model.isLoading && self.model.options.isEmpty {
                Text("tipJar_unavailable"~)
                    .font(.plain)
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppDesign.Spacing.rowMargin)
                    .transition(.opacity)
            } else {
                TipTierPicker(options: self.model.options, selection: self.$model.selectedTier, isCompact: self.isCompact, isRevealed: self.isTipContentRevealed)
                    .disabled(self.model.isPurchasing || self.model.isLoading)
                    .overlay {
                        if self.model.isLoading {
                            ProgressView()
                                .transition(.opacity)
                        }
                    }
                    .motionAnimation(ReducedMotion.fade, value: self.model.isLoading)
                    .settle(isShown: self.hasAppeared, delay: TipJarMotion.pickerDelay)

                self.tierCaption
                    .padding(.top, AppDesign.Spacing.tight)
                    .settle(isShown: self.isTipContentRevealed, delay: TipJarMotion.captionDelay)

                self.tipButton
                    .padding(.top, AppDesign.Spacing.item)
                    .settle(isShown: self.isTipContentRevealed, delay: TipJarMotion.buttonDelay)
            }
        }
    }

    private var tierCaption: some View {
        let tier = self.model.selectedTier
        return ZStack {
            Text(verbatim: "\(tier.displayName) \(UntranslatedText.separator) \(tier.tierDescription)")
                .font(self.isCompact ? .small : .detail)
                .foregroundStyle(Color.textSecondary)
                .adaptiveLineLimit(1)
                .minimumScaleFactor(0.8)
                .id(tier)
                .transition(.motion(.push(from: .bottom)))
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var tipButton: some View {
        Button {
            Task { await self.model.purchaseSelectedTier() }
        } label: {
            Text(String.localizedStringWithFormat("tipJar_tipButton"~, self.model.selectedDisplayPrice))
                .contentTransition(.numericText())
                .spinnerSwap(isActive: self.model.isPurchasing, tint: Color.glyph)
                .font(.strong)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(FilledButton())
        .buttonBorderShape(.capsule)
    }

    @ViewBuilder
    private var footerSection: some View {
        Text("tipJar_footer"~)
            .font(.tiny)
            .foregroundStyle(Color.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .limitedDynamicTypeSize()
            .frame(maxWidth: .infinity)
            .padding(.top, AppDesign.Spacing.item)
            .padding(.bottom, AppDesign.Spacing.edge)
            .settle(isShown: self.isTipContentRevealed, delay: TipJarMotion.footerDelay)
    }

    private func tapHeart(at location: CGPoint) {
        let tap = HeartTap(location: location, after: self.heartTap, isTributeUnlocked: self.isTributeUnlocked)
        self.heartTap = tap
        if tap.isTribute {
            self.isTributeUnlocked = false
        }
    }
}


//MARK: - Motion -
private enum TipJarMotion {
    static let heartDelay: Double = 0.1
    static let heartStartScale: CGFloat = 0.5
    static let heartBlur: CGFloat = 8
    static let heartAnimation = Animation.spring(response: 0.55, dampingFraction: 0.7)
    static let heartBounceDelay: Double = 0.45
    static let textDelay: Double = 0.2
    static let signatureDelay: Double = 0.55
    static let signatureDuration: Double = 0.7
    static let pickerDelay: Double = 0.3
    static let captionDelay: Double = 0.35
    static let buttonDelay: Double = 0.4
    static let footerDelay: Double = 0.45
    static let rise: CGFloat = 10
    static let blur: CGFloat = 6
    static let settleAnimation = Animation.spring(response: 0.6, dampingFraction: 0.85)
}

private extension View {
    func settle(isShown: Bool, delay: Double) -> some View {
        return self.entrance(isShown: isShown, delay: delay, rise: TipJarMotion.rise, blur: TipJarMotion.blur, animation: TipJarMotion.settleAnimation)
    }
}


//MARK: - ViewModel -
extension TipJarView {

    @Observable
    class ViewModel: BaseViewModel, Identifiable {
        let id = UUID()
        var products: [Product] = []
        var isLoading: Bool = true
        var purchaseState: PurchaseState = .idle
        var shouldDismiss: Bool = false
        var selectedTier: TipTier = .medium {
            didSet {
                guard oldValue != self.selectedTier else { return }
                Log.debug("tip tier selected, tier: \(oldValue) → \(self.selectedTier)")
            }
        }

        enum PurchaseState: Equatable {
            case idle
            case purchasing(TipTier)
            case success(TipTier)
            case error
        }

        var isPurchasing: Bool {
            if case .purchasing = self.purchaseState { return true }
            return false
        }

        var options: [TipTierPicker.Option] {
            let result: [TipTierPicker.Option]
            if self.isLoading {
                result = self.placeholderOptions
            } else {
                result = self.productOptions
            }
            return result
        }

        var selectedDisplayPrice: String {
            let option = self.options.first { $0.tier == self.selectedTier }
            return option?.displayPrice ?? self.selectedTier.fallbackPrice
        }

        override func start() {
            Task { [weak self] in
                guard let self else { return }
                let manager = self.appManager.tipJarManager
                self.products = manager.products
                self.isLoading = manager.isLoadingProducts

                if manager.isLoadingProducts {
                    while self.appManager.tipJarManager.isLoadingProducts {
                        try? await Task.sleep(for: self.productsCheckInterval)
                    }
                    self.products = self.appManager.tipJarManager.products
                    self.isLoading = false
                }
                self.selectAvailableTier()
            }
        }

        func purchaseSelectedTier() async {
            guard !self.isPurchasing else { return }
            let tier = self.selectedTier
            guard let product = self.products.first(where: { $0.id == tier.rawValue }) else {
                Log.fault("selected tier has no product, tier: \(tier) → not purchased")
                self.purchaseState = .error
                return
            }
            await self.purchase(product)
        }


        //MARK: - Private -
        private let productsCheckInterval: Duration = .milliseconds(100)
        private let errorDuration: Duration = .seconds(3)

        private var placeholderOptions: [TipTierPicker.Option] {
            var result: [TipTierPicker.Option] = []
            for tier in TipTier.allCases {
                result.append(TipTierPicker.Option(tier: tier, displayPrice: tier.fallbackPrice))
            }
            return result
        }

        private var productOptions: [TipTierPicker.Option] {
            var result: [TipTierPicker.Option] = []
            for product in self.products {
                guard let tier = TipTier(rawValue: product.id) else { continue }
                result.append(TipTierPicker.Option(tier: tier, displayPrice: product.displayPrice))
            }
            return result
        }

        private func selectAvailableTier() {
            let availableTiers = self.options.map { $0.tier }
            guard let firstTier = availableTiers.first, !availableTiers.contains(self.selectedTier) else { return }
            Log.debug("selected tier unavailable, tier: \(self.selectedTier), available: \(availableTiers) → \(firstTier)")
            self.selectedTier = firstTier
        }

        private func purchase(_ product: Product) async {
            guard let tier = TipTier(rawValue: product.id) else {
                Log.fault("product has no tip tier, product: \(product.id) → error shown")
                self.purchaseState = .error
                return
            }
            self.purchaseState = .purchasing(tier)

            let result = await self.appManager.tipJarManager.purchase(product)

            switch result {
            case .success(let tier):
                self.purchaseState = .success(tier)
                self.appManager.flowManager.requestToast(.tipSuccessful(tier))
                self.shouldDismiss = true

            case .userCancelled, .pending:
                self.purchaseState = .idle

            case .failure:
                self.purchaseState = .error
                let errorDuration = self.errorDuration
                Task { [weak self] in
                    try? await Task.sleep(for: errorDuration)
                    if case .error = self?.purchaseState {
                        self?.purchaseState = .idle
                    }
                }
            }
        }
    }
}


//MARK: - Preview -
#Preview {
    TipJarView(model: TipJarView.ViewModel(appManager: AppManager.previews))
}
