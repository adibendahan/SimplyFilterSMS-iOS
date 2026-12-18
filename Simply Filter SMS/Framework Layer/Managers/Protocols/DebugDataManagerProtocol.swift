//
//  DebugDataManagerProtocol.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 04/04/2026.
//

import Foundation

@MainActor
protocol DebugDataManagerProtocol: AnyObject {
    func load()
    func load(for langCode: String)

    #if DEBUG
    func expireFilterListsCache()
    #endif // DEBUG
}
