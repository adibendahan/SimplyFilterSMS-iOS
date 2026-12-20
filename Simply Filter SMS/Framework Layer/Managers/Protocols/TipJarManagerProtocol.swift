//
//  TipJarManagerProtocol.swift
//  Simply Filter SMS
//

import StoreKit

enum TipPurchaseResult {
    case success(TipTier)
    case userCancelled
    case pending
    case failure(Error)
}

@MainActor
protocol TipJarManagerProtocol {
    var products: [Product] { get }
    var isLoadingProducts: Bool { get }
    func purchase(_ product: Product) async -> TipPurchaseResult
}
