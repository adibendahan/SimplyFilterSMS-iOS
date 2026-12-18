//
//  BaseViewModelTests.swift
//  Tests
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class BaseViewModelTests {

    private final class CountingViewModel: BaseViewModel {
        private(set) var startCount = 0

        override func start() {
            self.startCount += 1
        }
    }

    @Test
    func `A ViewModel does nothing until its screen first appears`() {
        let viewModel = CountingViewModel(appManager: mock_AppManager())
        #expect(viewModel.startCount == 0)
    }

    @Test
    func `A ViewModel starts once, however often its screen appears`() {
        let viewModel = CountingViewModel(appManager: mock_AppManager())
        viewModel.startIfNeeded()
        viewModel.startIfNeeded()
        viewModel.startIfNeeded()
        #expect(viewModel.startCount == 1)
    }
}
