//
//  ScreenshotStudio.swift
//  Screenshots Automation
//
//  Created by Adi Ben-Dahan on 16/11/2026.
//

import Foundation
import Testing
import UIKit
import XCTest

@MainActor
final class ScreenshotStudio {
    let device: ShotDevice
    let aiFiltering: AIFilteringScreen
    let blockedTexts: FilterListScreen
    let allowedTexts: FilterListScreen
    let blockedLanguages: BlockedLanguagesScreen
    let filterTester: FilterTesterScreen
    let countries: CountriesScreen
    let communityLists: CommunityListsScreen

    init() throws {
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeRight
        }
        Self.foldDuo()
        let filterListsKey = "SCREENSHOT_FILTER_LISTS"
        let filterListsFolder = ProcessInfo.processInfo.environment[filterListsKey]
        let environment = filterListsFolder.map { [filterListsKey: $0] } ?? [:]
        let app = try XCUIApplication.launchSimplyFilter(arguments: ["-ScreenshotData"], environment: environment)
        self.device = ShotDevice(app: app)
        self.aiFiltering = AIFilteringScreen(app: app)
        self.blockedTexts = FilterListScreen(app: app, link: .denyFiltersLink)
        self.allowedTexts = FilterListScreen(app: app, link: .allowFiltersLink)
        self.blockedLanguages = BlockedLanguagesScreen(app: app)
        self.filterTester = FilterTesterScreen(app: app)
        self.countries = CountriesScreen(app: app)
        self.communityLists = CommunityListsScreen(app: app)
    }

    func fillDetailPane() throws {
        guard self.device.usesSplitLayout else { return }
        try self.aiFiltering.show(activeLanguage: .current)
    }

    func capture(_ shot: Shot) throws {
        Self.settle()
        let upright = Self.upright(XCUIScreen.main.screenshot())
        let image = Self.stretched(upright, to: self.device.stretchedPixelSize)
        let data = try #require(image.pngData(), "\(shot) could not be encoded")
        Attachment.record(data, named: shot.attachmentName(on: self.device))
        try self.deliver(data, fileName: shot.fileName(on: self.device))
    }

    //MARK: - Private -
    private static let settleDuration: TimeInterval = 1.5
    private static let deliveryFolderKey = "SCREENSHOT_DELIVERY_FOLDER"
    private static let deviceKey = "SCREENSHOT_DEVICE"

    private func deliver(_ data: Data, fileName: String) throws {
        guard let folder = ProcessInfo.processInfo.environment[Self.deliveryFolderKey] else { return }
        let destination = URL(fileURLWithPath: folder).appendingPathComponent(fileName)
        try data.write(to: destination, options: .atomic)
    }

    private static func foldDuo() {
        let requestedName = ProcessInfo.processInfo.environment[self.deviceKey] ?? ""
        guard let hinge = XCUIDevice.shared.hinge,
              let requestedDevice = ShotDevice(rawValue: requestedName) else { return }
        hinge.angle = requestedDevice == .duoInner ? .pi : 0
        self.settle()
    }

    private static func settle() {
        let animationsFinished = XCTestExpectation(description: "animations finished")
        animationsFinished.isInverted = true
        _ = XCTWaiter.wait(for: [animationsFinished], timeout: self.settleDuration)
    }

    private static func stretched(_ image: UIImage, to pixelSize: CGSize?) -> UIImage {
        guard let pixelSize, image.size != pixelSize else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: pixelSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: pixelSize))
        }
    }

    private static func upright(_ screenshot: XCUIScreenshot) -> UIImage {
        let image = screenshot.image
        guard let pixels = UIImage(data: screenshot.pngRepresentation)?.cgImage else { return image }
        let exact = UIImage(cgImage: pixels, scale: 1, orientation: image.imageOrientation)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: exact.size, format: format)
        return renderer.image { _ in
            exact.draw(in: CGRect(origin: .zero, size: exact.size))
        }
    }
}
