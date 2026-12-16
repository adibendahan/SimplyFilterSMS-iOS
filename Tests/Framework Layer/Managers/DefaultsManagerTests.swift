//
//  DefaultsManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import SwiftUI
import Testing
@testable import Simply_Filter_SMS

final class DefaultsManagerTests {

    private var previousRGB: [String: Double] = kNoColorDict
    private var previousInstallDate: Any?
    private var previousIsAddFilterExpanded: Any?
    private var testSubject: DefaultsManager!

    init() {
        self.previousInstallDate = UserDefaults.standard.object(forKey: "installDate")
        self.previousIsAddFilterExpanded = UserDefaults.standard.object(forKey: "isAddFilterExpanded")
        self.testSubject = DefaultsManager()
        self.previousRGB = self.testSubject.accentColorRGB
        self.testSubject.accentColorRGB = kNoColorDict
    }

    deinit {
        self.testSubject.accentColorRGB = self.previousRGB
        UserDefaults.standard.set(self.previousInstallDate, forKey: "installDate")
        UserDefaults.standard.set(self.previousIsAddFilterExpanded, forKey: "isAddFilterExpanded")
        UserDefaults.standard.removeObject(forKey: "appAge")
        UserDefaults.standard.removeObject(forKey: "isExpandedAddFilter")
        self.testSubject = nil
    }

    @Test
    func `No accent color is set by default`() {
        #expect(self.testSubject.accentColorRGB == kNoColorDict)
        #expect(Color(accentRGB: self.testSubject.accentColorRGB) == nil)
    }

    @Test
    func `A saved accent color is read back`() {
        let rgb = ["red": 1.0, "green": 0.0, "blue": 0.0]
        self.testSubject.accentColorRGB = rgb

        #expect(abs((self.testSubject.accentColorRGB["red"] ?? 0) - 1) <= 0.02)
        #expect(abs((self.testSubject.accentColorRGB["green"] ?? 1) - 0) <= 0.02)
        #expect(abs((self.testSubject.accentColorRGB["blue"] ?? 1) - 0) <= 0.02)
        #expect(Color(accentRGB: self.testSubject.accentColorRGB) != nil)
    }

    @Test
    func `Reading an accent color stored as numbers keeps it saved`() {
        UserDefaults.standard.set(
            ["red": NSNumber(value: 0.2), "green": NSNumber(value: 0.4), "blue": NSNumber(value: 0.6)],
            forKey: "accentColorRGB"
        )

        #expect(abs((self.testSubject.accentColorRGB["red"] ?? 0) - 0.2) <= 0.02)
        #expect(abs((self.testSubject.accentColorRGB["green"] ?? 0) - 0.4) <= 0.02)
        #expect(abs((self.testSubject.accentColorRGB["blue"] ?? 0) - 0.6) <= 0.02)
        #expect(Color(accentRGB: self.testSubject.accentColorRGB) != nil)
        #expect(abs((self.testSubject.accentColorRGB["red"] ?? 0) - 0.2) <= 0.02)
    }

    @Test
    func `Values saved under old keys move to the new ones`() {
        let installDate = Date(timeIntervalSince1970: 1_600_000_000)
        UserDefaults.standard.set(installDate, forKey: "appAge")
        UserDefaults.standard.removeObject(forKey: "installDate")
        UserDefaults.standard.set(true, forKey: "isExpandedAddFilter")
        UserDefaults.standard.removeObject(forKey: "isAddFilterExpanded")

        let migrated = DefaultsManager()

        #expect(migrated.installDate == installDate)
        #expect(migrated.isAddFilterExpanded)
        #expect(UserDefaults.standard.object(forKey: "appAge") == nil)
        #expect(UserDefaults.standard.object(forKey: "isExpandedAddFilter") == nil)
    }

    @Test
    func `A value under the new key beats the one under the old key`() {
        let installDate = Date(timeIntervalSince1970: 1_700_000_000)
        UserDefaults.standard.set(installDate, forKey: "installDate")
        UserDefaults.standard.set(Date(timeIntervalSince1970: 1_600_000_000), forKey: "appAge")

        let migrated = DefaultsManager()

        #expect(migrated.installDate == installDate)
        #expect(UserDefaults.standard.object(forKey: "appAge") == nil)
    }

    @Test
    func `Resetting the accent color clears it`() {
        self.testSubject.accentColorRGB = ["red": 0, "green": 1, "blue": 0]
        self.testSubject.accentColorRGB = kNoColorDict

        #expect(self.testSubject.accentColorRGB == kNoColorDict)
        #expect(Color(accentRGB: self.testSubject.accentColorRGB) == nil)
    }
}
