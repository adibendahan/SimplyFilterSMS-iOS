//
//  ScreenCoverObserver.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 23/12/2026.
//

import SwiftUI
import UIKit


//MARK: - Screen Cover Observer -
struct ScreenCoverObserver: UIViewControllerRepresentable {
    let onCovered: () -> Void

    func makeUIViewController(context: Context) -> ScreenCoverViewController {
        return ScreenCoverViewController(onCovered: self.onCovered)
    }

    func updateUIViewController(_ viewController: ScreenCoverViewController, context: Context) {}
}

class ScreenCoverViewController: UIViewController {
    private let onCovered: () -> Void

    init(onCovered: @escaping () -> Void) {
        self.onCovered = onCovered
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = .clear
        self.view.isUserInteractionEnabled = false
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        self.onCovered()
    }
}
