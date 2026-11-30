//
//  RippleIcon.swift
//  Simply Filter SMS
//

import SwiftUI


struct RippleIcon: View {
    let systemName: String
    let color: Color
    let size: CGFloat
    let isRippling: Bool

    private let glyphScale: CGFloat = 0.55

    var body: some View {
        Image(systemName: self.systemName)
            .font(.system(size: self.size * self.glyphScale))
            .foregroundStyle(Color.glyph)
            .frame(width: self.size, height: self.size)
            .background(self.color, in: Circle())
            .rippleRings(isActive: self.isRippling, color: self.color)
            .font(.system(size: self.size))
    }
}
