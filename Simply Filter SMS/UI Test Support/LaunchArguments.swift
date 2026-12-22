//
//  LaunchArguments.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 14/06/2022.
//

import Foundation
#if canImport(UIKit)
import UIKit
#endif

extension ProcessInfo {
    var isInTestingMode: Bool {
        return arguments.contains("-Testing")
    }

    var isUsingUITestData: Bool {
        return arguments.contains("-UITestData")
    }

    var isUsingScreenshotData: Bool {
        return arguments.contains("-ScreenshotData")
    }

    var isUsingDebugData: Bool {
        return arguments.contains("-DebugData")
    }

    var isUsingRegressionProbe: Bool {
        return arguments.contains("-RegressionProbe")
    }

    var isSimulatingOffline: Bool {
        return arguments.contains("-Offline")
    }

    var isUsingFakeStore: Bool {
        return arguments.contains("-FakeStore")
    }

    #if DEBUG
    var screenshotFilterListsFolder: URL? {
        guard self.isUsingScreenshotData,
              let path = self.environment["SCREENSHOT_FILTER_LISTS"] else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }
    #endif // DEBUG

    var shouldSkipFilterListsUpdate: Bool {
        return self.isInTestingMode && !self.isUsingUITestData && !self.isUsingScreenshotData
    }
}

#if DEBUG && canImport(UIKit)
extension UIApplication {
    var isInTestingMode: Bool {
        return ProcessInfo.processInfo.isInTestingMode
    }
}
#endif // DEBUG
