import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: SimStore
    let createWindowController: CreateSimWindowController
    var autoRefresh: Bool = true

    @State private var search = ""
    @State private var isSelecting = false
    @State private var confirmBulkDelete = false
    @State private var appeared = false
    @State private var searchFocused = false
    @State private var pulseActive = false
    @FocusState private var isSearchFieldFocused: Bool

    var body: some View {
        ZStack {
            Theme.bgBase.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                telemetryStrip
                searchBar
                Rectangle().fill(Theme.divider).frame(height: 1)
                deviceList
                toastOverlay
                Rectangle().fill(Theme.divider).frame(height: 1)
                footer
            }
            .scaleEffect(appeared ? 1 : 0.99, anchor: .top)
            .offset(y: appeared ? 0 : -4)
            .opacity(appeared ? 1 : 0.88)
        }
        .frame(width: 416)
        .frame(minHeight: 520, idealHeight: 590, maxHeight: 740)
        .onAppear {
            withAnimation(Theme.springSnappy) {
                appeared = true
            }
            pulseActive = true
            if autoRefresh {
                store.refreshLaunchAtLoginState()
                store.refresh()
            }
        }
        .onDisappear {
            appeared = false
            pulseActive = false
        }
        .onChange(of: store.selection) { _, _ in
            confirmBulkDelete = false
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                Text("SimBar")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)

                if store.bootedCount > 0 {
                    ZStack {
                        Circle()
                            .fill(Theme.mint.opacity(0.30))
                            .frame(width: 12, height: 12)
                            .scaleEffect(pulseActive ? 1.35 : 0.85)
                            .opacity(pulseActive ? 0.0 : 0.8)
                            .animation(.easeOut(duration: 1.8).repeatForever(autoreverses: false), value: pulseActive)
                        Circle()
                            .fill(Theme.mint)
                            .frame(width: 6, height: 6)
                    }
                    .help("\(store.bootedCount) simulator\(store.bootedCount == 1 ? "" : "s") running")
                }
            }

            Spacer()

            HStack(spacing: 3) {
                IconActionButton(
                    symbol: isSelecting ? "checklist.checked" : "checklist",
                    help: isSelecting ? "Exit Select Mode" : "Select Multiple",
                    isActive: isSelecting
                ) {
                    withAnimation(Theme.springSnappy) {
                        isSelecting.toggle()
                        if !isSelecting {
                            store.selection.removeAll()
                            confirmBulkDelete = false
                        }
                    }
                }

                IconActionButton(
                    symbol: "arrow.clockwise",
                    help: "Refresh Simulators"
                ) {
                    store.refresh()
                }
                .rotationEffect(.degrees(store.isRefreshing ? 360 : 0))
                .animation(
                    store.isRefreshing
                        ? .linear(duration: 0.75).repeatForever(autoreverses: false)
                        : .default,
                    value: store.isRefreshing
                )

                IconActionButton(
                    symbol: "plus",
                    help: "New Simulator",
                    tint: Theme.textPrimary
                ) {
                    createWindowController.show(store: store)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    // MARK: - Telemetry Strip (Inspo 2 & 3)

    private var telemetryStrip: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                statTile(
                    label: "Running",
                    value: "\(store.bootedCount)",
                    valueColor: store.bootedCount > 0 ? Theme.mint : Theme.textSecondary
                )
                statTile(
                    label: "Simulators",
                    value: "\(store.devices.count)",
                    valueColor: Theme.textPrimary
                )
                statTile(
                    label: "Disk Used",
                    value: Format.bytes(store.totalSize),
                    valueColor: Theme.textPrimary
                )
            }

            let ratio = store.devices.isEmpty
                ? 0.0
                : Double(store.bootedCount) / Double(store.devices.count)
            SegmentedMeterBar(ratio: ratio, segments: 32, activeColor: Theme.mint)
                .help("\(store.bootedCount) of \(store.devices.count) simulators booted")
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private func statTile(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isSearchFieldFocused ? Theme.textPrimary : Theme.textTertiary)
            TextField("Filter by name, runtime, or UDID…", text: $search)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textPrimary)
                .focused($isSearchFieldFocused)
            if !search.isEmpty {
                Button {
                    withAnimation(Theme.springSnappy) { search = "" }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(isSearchFieldFocused ? Theme.borderStrong : Theme.border, lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .animation(Theme.hoverEase, value: isSearchFieldFocused)
    }

    // MARK: - Filtered Data

    private func matchesSearch(_ d: SimDevice) -> Bool {
        guard !search.isEmpty else { return true }
        return d.name.localizedCaseInsensitiveContains(search)
            || d.udid.localizedCaseInsensitiveContains(search)
            || d.runtimeName.localizedCaseInsensitiveContains(search)
    }

    private var filteredBooted: [SimDevice] {
        store.bootedDevices.filter(matchesSearch)
    }

    private var filteredInactiveGroups: [(runtime: String, devices: [SimDevice])] {
        store.groupedInactive.compactMap { group in
            let matches = group.devices.filter(matchesSearch)
            return matches.isEmpty ? nil : (group.runtime, matches)
        }
    }

    // MARK: - Device List

    private var deviceList: some View {
        ScrollView {
            LazyVStack(spacing: 2, pinnedViews: [.sectionHeaders]) {
                if !filteredBooted.isEmpty {
                    Section {
                        ForEach(filteredBooted) { device in
                            DeviceRow(
                                device: device,
                                isSelecting: isSelecting,
                                showRuntimeBadge: true
                            )
                        }
                    } header: {
                        SectionHeaderBar(
                            icon: "bolt.fill",
                            title: "Running",
                            count: filteredBooted.count
                        ) {
                            Button {
                                store.shutdownAll()
                            } label: {
                                Text("Shutdown All")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Theme.danger)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                ForEach(filteredInactiveGroups, id: \.runtime) { group in
                    Section {
                        ForEach(group.devices) { device in
                            DeviceRow(
                                device: device,
                                isSelecting: isSelecting,
                                showRuntimeBadge: false
                            )
                        }
                    } header: {
                        runtimeHeader(group)
                    }
                }

                if filteredBooted.isEmpty && filteredInactiveGroups.isEmpty && !store.isRefreshing {
                    emptyState
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func runtimeHeader(_ group: (runtime: String, devices: [SimDevice])) -> some View {
        let udids = Set(group.devices.map(\.udid))
        let allSelected = !udids.isEmpty && udids.isSubset(of: store.selection)

        return SectionHeaderBar(
            icon: "iphone",
            title: group.runtime,
            count: group.devices.count
        ) {
            if isSelecting {
                Button(allSelected ? "Deselect All" : "Select All") {
                    withAnimation(Theme.springSnappy) {
                        if allSelected {
                            store.selection.subtract(udids)
                        } else {
                            store.selection.formUnion(udids)
                        }
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.mint)
                .transition(.opacity)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: search.isEmpty ? "iphone.slash" : "magnifyingglass")
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text(search.isEmpty ? "No simulators found" : "No matches for \"\(search)\"")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    // MARK: - Toast

    @ViewBuilder
    private var toastOverlay: some View {
        if let toast = store.toast {
            let accent: Color = switch toast.kind {
            case .success: Theme.mint
            case .error: Theme.danger
            case .info: Theme.blue
            }

            HStack(spacing: 7) {
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
                Text(toast.text)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Spacer()
                Button {
                    store.dismissToast()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(accent.opacity(0.14))
            .overlay(alignment: .top) {
                Rectangle().fill(accent.opacity(0.28)).frame(height: 1)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 10) {
            if isSelecting {
                selectionFooter
                    .transition(.opacity)
            } else {
                defaultFooter
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Theme.bgBase)
        .animation(Theme.springSnappy, value: isSelecting)
        .animation(Theme.springSnappy, value: confirmBulkDelete)
    }

    @ViewBuilder
    private var selectionFooter: some View {
        if store.selection.isEmpty {
            Text("Select simulators to delete")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.textTertiary)
            Spacer()
            footerLink("Done", color: Theme.textPrimary) {
                withAnimation(Theme.springSnappy) { isSelecting = false }
            }
        } else if confirmBulkDelete {
            Button {
                confirmBulkDelete = false
                store.deleteSelected()
                isSelecting = false
            } label: {
                Text("Confirm Delete (\(store.selection.count))")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.danger, in: Capsule())
            }
            .buttonStyle(.plain)

            footerLink("Cancel", color: Theme.textSecondary) {
                confirmBulkDelete = false
            }
            Spacer()
        } else {
            Button {
                confirmBulkDelete = true
            } label: {
                Label("Delete \(store.selection.count)", systemImage: "trash")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Theme.danger)
            }
            .buttonStyle(.plain)

            footerLink("Clear", color: Theme.textSecondary) {
                withAnimation(Theme.springSnappy) { store.selection.removeAll() }
            }
            Spacer()
            footerLink("Done", color: Theme.textPrimary) {
                withAnimation(Theme.springSnappy) {
                    isSelecting = false
                    store.selection.removeAll()
                }
            }
        }
    }

    @ViewBuilder
    private var defaultFooter: some View {
        Button {
            store.toggleLaunchAtLogin()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: store.launchAtLogin ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 11))
                    .foregroundStyle(store.launchAtLogin ? Theme.mint : Theme.textTertiary)
                Text("Launch at Login")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .buttonStyle(.plain)

        if store.unavailableCount > 0 {
            Text("·")
                .foregroundStyle(Theme.textTertiary)
            footerLink("Clean Unavailable (\(store.unavailableCount))", color: Theme.amber) {
                store.deleteUnavailable()
            }
        }

        Spacer()

        footerLink("Quit", color: Theme.textSecondary) {
            NSApp.terminate(nil)
        }
    }

    private func footerLink(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(color)
        }
        .buttonStyle(.plain)
    }
}
