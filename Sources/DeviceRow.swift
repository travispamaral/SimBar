import SwiftUI

struct DeviceRow: View {
    @EnvironmentObject var store: SimStore
    let device: SimDevice
    let isSelecting: Bool
    var showRuntimeBadge: Bool = false

    @State private var hovering = false
    @State private var confirmingDelete = false

    private var isSelected: Bool { store.selection.contains(device.udid) }
    private var isBusy: Bool { store.busyDeviceIDs.contains(device.udid) }
    private var hasStatusBarOverride: Bool { store.statusBarOverridden.contains(device.udid) }

    private var accentBarColor: Color {
        if device.isBooted { return Theme.mint }
        if !device.isAvailable { return Theme.amber }
        return hovering ? Color.white.opacity(0.45) : Theme.slateBar
    }

    var body: some View {
        HStack(spacing: 10) {
            if isSelecting {
                selectionCheckbox
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            // Left vertical status accent bar (Blink-inspired)
            Capsule(style: .continuous)
                .fill(accentBarColor)
                .frame(width: 3, height: 30)
                .shadow(color: device.isBooted ? Theme.mint.opacity(0.45) : .clear, radius: 4, x: 0, y: 0)
                .animation(Theme.hoverEase, value: hovering)
                .animation(Theme.springSmooth, value: device.isBooted)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(device.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(device.isAvailable ? Theme.textPrimary : Theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if showRuntimeBadge {
                        Text(device.runtimeName)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }

                    if !device.isAvailable {
                        Text("Unavailable")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.amber)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Theme.amber.opacity(0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }

                HStack(spacing: 5) {
                    Text(device.shortUDID)
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundStyle(Theme.textTertiary)
                    Text("·")
                        .foregroundStyle(Theme.textTertiary)
                    Text(Format.bytes(device.dataPathSize))
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                    Text("·")
                        .foregroundStyle(Theme.textTertiary)
                    Text(Format.relative(device.lastBootedAt))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            trailingAccessory
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(rowBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(rowBorder, lineWidth: 1)
        )
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelecting {
                toggleSelection()
            } else if device.isBooted {
                store.focus(device)
            }
        }
        .onHover { isOver in
            withAnimation(Theme.hoverEase) {
                hovering = isOver
                if !isOver { confirmingDelete = false }
            }
        }
        .animation(Theme.springSnappy, value: isSelecting)
        .animation(Theme.springSnappy, value: confirmingDelete)
        .contextMenu { menuItems }
    }

    // MARK: - Subviews

    private var rowBackground: Color {
        if isSelected { return Theme.bgSelected }
        if hovering { return Theme.bgHover }
        return .clear
    }

    private var rowBorder: Color {
        if isSelected { return Theme.mint.opacity(0.32) }
        if hovering { return Theme.border }
        return .clear
    }

    private var selectionCheckbox: some View {
        Button(action: toggleSelection) {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isSelected ? Theme.mint : Color.white.opacity(0.06))
                    .frame(width: 15, height: 15)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(isSelected ? Theme.mint : Theme.borderStrong, lineWidth: 1)
                    .frame(width: 15, height: 15)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.black)
                }
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if isBusy {
            ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
                .frame(width: 24, height: 24)
        } else if hovering && !isSelecting {
            hoverActions
                .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .trailing)))
        } else if device.isBooted {
            HStack(spacing: 4) {
                if hasStatusBarOverride {
                    Text("9:41")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1.5)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                Text("LIVE")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(Theme.mint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.mintDim, in: Capsule())
            }
        }
    }

    private var hoverActions: some View {
        HStack(spacing: 2) {
            if confirmingDelete {
                Button {
                    confirmingDelete = false
                    store.delete(device)
                } label: {
                    Text("Delete?")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.danger, in: Capsule())
                }
                .buttonStyle(.plain)
                .help("Confirm delete")

                IconActionButton(symbol: "xmark", help: "Cancel") {
                    confirmingDelete = false
                }
            } else if device.isBooted {
                IconActionButton(symbol: "camera", help: "Screenshot (Desktop + Clipboard)") {
                    store.screenshot(device)
                }
                IconActionButton(symbol: "circle.lefthalf.filled", help: "Toggle Light / Dark Mode") {
                    store.toggleAppearance(device)
                }
                IconActionButton(symbol: "link", help: "Open URL from Clipboard") {
                    store.openClipboardURL(device)
                }
                IconActionButton(symbol: "doc.on.doc", help: "Copy UDID") {
                    store.copyUDID(device)
                }
                IconActionButton(
                    symbol: "stop.fill",
                    help: "Shutdown",
                    tint: Theme.danger.opacity(0.85),
                    hoverTint: Theme.danger
                ) {
                    store.shutdown(device)
                }
            } else {
                IconActionButton(symbol: "doc.on.doc", help: "Copy UDID") {
                    store.copyUDID(device)
                }
                if device.isAvailable {
                    IconActionButton(
                        symbol: "play.fill",
                        help: "Boot Simulator",
                        tint: Theme.mint.opacity(0.85),
                        hoverTint: Theme.mint
                    ) {
                        store.boot(device)
                    }
                }
                IconActionButton(
                    symbol: "trash",
                    help: "Delete",
                    tint: Theme.danger.opacity(0.75),
                    hoverTint: Theme.danger
                ) {
                    confirmingDelete = true
                }
            }
        }
    }

    // MARK: - Context Menu

    @ViewBuilder
    private var menuItems: some View {
        if device.isBooted {
            Button("Focus in Simulator") { store.focus(device) }
            Button("Shutdown") { store.shutdown(device) }
            Divider()
            Button("Screenshot (Desktop + Clipboard)") { store.screenshot(device) }
            Button("Toggle Light / Dark Mode") { store.toggleAppearance(device) }
            Button("Open URL from Clipboard") { store.openClipboardURL(device) }
            Button(hasStatusBarOverride ? "Clear Status Bar Override" : "Clean Status Bar (9:41)") {
                store.toggleStatusBar(device)
            }
        } else if device.isAvailable {
            Button("Boot") { store.boot(device) }
        }
        Divider()
        Button("Copy UDID") { store.copyUDID(device) }
        Button("Copy Name") { store.copyName(device) }
        Button("Show Data in Finder") { store.revealInFinder(device) }
        Divider()
        if device.isAvailable {
            Button("Clone Simulator") { store.clone(device) }
            Button("Erase Content & Settings") { store.erase(device) }
        }
        Button("Delete", role: .destructive) { store.delete(device) }
    }

    private func toggleSelection() {
        withAnimation(Theme.springSnappy) {
            if isSelected {
                store.selection.remove(device.udid)
            } else {
                store.selection.insert(device.udid)
            }
        }
    }
}
