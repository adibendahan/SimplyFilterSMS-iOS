//
//  BaseViewModel.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 03/02/2022.
//

import Foundation

@MainActor
open class BaseViewModel {
    var appManager: AppManagerProtocol

    //MARK: - Initialization -
    init(appManager: AppManagerProtocol = AppManager.shared) {
        self.appManager = appManager
        #if DEBUG
        let subject = RegressionProbe.subject(for: type(of: self))
        RegressionProbe.shared.record(.viewModelAlive, subject: subject, change: 1)
        #endif // DEBUG
    }

    isolated deinit {
        #if DEBUG
        let subject = RegressionProbe.subject(for: type(of: self))
        RegressionProbe.recordFromAnyThread(.viewModelAlive, subject: subject, change: -1)
        #endif // DEBUG
    }


    //MARK: - Public API -
    func startIfNeeded() {
        guard !self.hasStarted else { return }
        self.hasStarted = true
        #if DEBUG
        let subject = RegressionProbe.subject(for: type(of: self))
        RegressionProbe.shared.record(.viewModelStarted, subject: subject, change: 1)
        #endif // DEBUG
        self.start()
    }

    func start() {
    }


    //MARK: - Private -
    private var hasStarted = false
}
