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
    let defaultsManager: DefaultsManagerProtocol

    //MARK: - Initialization -
    init(appManager: AppManagerProtocol = AppManager.shared) {
        self.appManager = appManager
        self.defaultsManager = appManager.defaultsManager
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
    var sidebarScreen: Screen? {
        return nil
    }

    func startIfNeeded() {
        guard !self.hasStarted else { return }
        self.hasStarted = true
        #if DEBUG
        RegressionProbe.shared.record(.viewModelStarted, subject: self.probeSubject, change: 1)
        #endif // DEBUG
        self.rememberSidebarScreen()
        self.start()
    }

    func start() {
    }


    //MARK: - Private -
    private var hasStarted = false

    private func rememberSidebarScreen() {
        guard let sidebarScreen = self.sidebarScreen else { return }
        self.defaultsManager.lastSidebarScreen = sidebarScreen.tag
    }

    #if DEBUG
    private var probeSubject: String {
        return RegressionProbe.subject(for: type(of: self))
    }
    #endif // DEBUG
}
