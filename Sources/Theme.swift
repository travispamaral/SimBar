import SwiftUI

enum Theme {
    // MARK: - Surfaces
    static let bgBase = Color(red: 0.082, green: 0.086, blue: 0.102)       // #15161A
    static let bgElevated = Color(red: 0.114, green: 0.122, blue: 0.145)   // #1D1F25
    static let bgHover = Color(red: 0.145, green: 0.157, blue: 0.188)      // #252830
    static let bgSelected = Color(red: 0.110, green: 0.165, blue: 0.145)   // subtle mint tint
    static let border = Color.white.opacity(0.08)
    static let borderStrong = Color.white.opacity(0.15)
    static let divider = Color.white.opacity(0.06)

    // MARK: - Accents & Semantics
    static let mint = Color(red: 0.290, green: 0.871, blue: 0.502)         // #4ADE80
    static let mintDim = Color(red: 0.290, green: 0.871, blue: 0.502).opacity(0.14)
    static let blue = Color(red: 0.376, green: 0.647, blue: 0.980)         // #60A5FA
    static let amber = Color(red: 0.961, green: 0.620, blue: 0.043)        // #F59E0B
    static let danger = Color(red: 0.973, green: 0.443, blue: 0.443)       // #F87171
    static let dangerDim = Color(red: 0.973, green: 0.443, blue: 0.443).opacity(0.14)
    static let slateBar = Color.white.opacity(0.20)

    // MARK: - Text
    static let textPrimary = Color.white.opacity(0.94)
    static let textSecondary = Color.white.opacity(0.56)
    static let textTertiary = Color.white.opacity(0.36)

    // MARK: - Animations
    static let springSnappy = Animation.spring(response: 0.24, dampingFraction: 0.86)
    static let springSmooth = Animation.spring(response: 0.34, dampingFraction: 0.88)
    static let hoverEase = Animation.easeOut(duration: 0.14)
}

// MARK: - Reusable Micro-Components

/// Segmented dot/pill progress meter inspired by dark telemetry popovers.
struct SegmentedMeterBar: View {
    let ratio: Double
    let segments: Int
    var activeColor: Color = Theme.mint

    init(ratio: Double, segments: Int = 28, activeColor: Color = Theme.mint) {
        self.ratio = min(max(ratio, 0), 1)
        self.segments = max(segments, 1)
        self.activeColor = activeColor
    }

    var body: some View {
        let filled = Int((ratio * Double(segments)).rounded(.up))
        HStack(spacing: 3) {
            ForEach(0..<segments, id: \.self) { index in
                let isActive = ratio > 0 && index < filled
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(isActive ? activeColor : Color.white.opacity(0.09))
                    .frame(height: 4)
                    .shadow(color: isActive ? activeColor.opacity(0.35) : .clear, radius: 3, y: 0)
                    .animation(Theme.springSmooth.delay(Double(index) * 0.008), value: filled)
            }
        }
    }
}

/// Compact dark icon button with smooth hover highlight and subtle press scale.
struct IconActionButton: View {
    let symbol: String
    let help: String
    var tint: Color = Theme.textSecondary
    var hoverTint: Color = Theme.textPrimary
    var isActive: Bool = false
    var size: CGFloat = 24
    let action: () -> Void

    @State private var hovering = false
    @State private var pressed = false

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isActive ? Theme.mint : (hovering ? hoverTint : tint))
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isActive ? Theme.mintDim : (hovering ? Color.white.opacity(0.10) : .clear))
                )
                .scaleEffect(pressed ? 0.90 : 1.0)
                .animation(Theme.hoverEase, value: hovering)
                .animation(Theme.springSnappy, value: pressed)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
        .help(help)
    }
}

/// Uppercase tracked section header matching Blink-style menu bar utility hierarchy.
struct SectionHeaderBar<Trailing: View>: View {
    let icon: String
    let title: String
    let count: Int?
    @ViewBuilder let trailing: () -> Trailing

    init(
        icon: String,
        title: String,
        count: Int? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.icon = icon
        self.title = title
        self.count = count
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Theme.textSecondary)
            if let count {
                Text("\(count)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer()
            trailing()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Theme.bgBase.opacity(0.96))
    }
}
