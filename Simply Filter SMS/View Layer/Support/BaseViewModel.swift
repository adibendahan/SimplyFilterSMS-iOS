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
        RegressionProbe.shared.record(.viewModelAlive, subject: self.probeSubject, change: 1)
        #endif // DEBUG
    }

    isolated deinit {
        #if DEBUG
        RegressionProbe.recordFromAnyThread(.viewModelAlive, subject: self.probeSubject, change: -1)
        #endif // DEBUG
    }


    //MARK: - Public API -
    func startIfNeeded() {
        guard !self.hasStarted else { return }
        self.hasStarted = true
        #if DEBUG
        RegressionProbe.shared.record(.viewModelStarted, subject: self.probeSubject, change: 1)
        #endif // DEBUG
        self.start()
    }

    func start() {
    }


    //MARK: - Private -
    private var hasStarted = false

    #if DEBUG
    private var probeSubject: String {
        return RegressionProbe.subject(for: type(of: self))
    }
    #endif // DEBUG
}
