import SwiftUI

struct CreateSimView: View {
    @EnvironmentObject var store: SimStore

    @State private var name = ""
    @State private var deviceType = ""
    @State private var runtime = ""
    @State private var bootAfter = true
    var autoLoad: Bool = true
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("New Simulator")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("NAME")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(Theme.textSecondary)
                TextField("e.g. iPhone 17 Pro (Testing)", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Theme.bgElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(Theme.borderStrong, lineWidth: 1)
                    )
            }

            VStack(alignment: .leading, spacing: 10) {
                Picker("Device", selection: $deviceType) {
                    ForEach(iphoneFirst(store.deviceTypes)) { t in
                        Text(t.name).tag(t.identifier)
                    }
                }

                Picker("Runtime", selection: $runtime) {
                    ForEach(store.runtimes) { r in
                        Text(r.name).tag(r.identifier)
                    }
                }
            }
            .font(.system(size: 12.5))

            Toggle("Boot simulator after creating", isOn: $bootAfter)
                .toggleStyle(.checkbox)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)

            Divider().overlay(Theme.divider)

            HStack {
                Spacer()
                Button("Cancel", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    store.create(
                        name: effectiveName,
                        deviceType: deviceType,
                        runtime: runtime,
                        bootAfter: bootAfter
                    )
                    onDismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(Theme.mint)
                .disabled(deviceType.isEmpty || runtime.isEmpty)
            }
        }
        .padding(18)
        .frame(width: 380)
        .background(Theme.bgBase)
        .preferredColorScheme(.dark)
        .onAppear {
            selectDefaultsIfNeeded()
        }
        .task {
            if autoLoad {
                await store.loadCreateOptions()
            }
            selectDefaultsIfNeeded()
        }
    }

    private func selectDefaultsIfNeeded() {
        if deviceType.isEmpty, let first = iphoneFirst(store.deviceTypes).first {
            deviceType = first.identifier
        }
        if runtime.isEmpty, let last = store.runtimes.last {
            runtime = last.identifier // runtimes list ascending; last = newest
        }
    }

    private var effectiveName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        return store.deviceTypes.first { $0.identifier == deviceType }?.name ?? "Simulator"
    }

    /// iPhones sorted newest-ish first, then everything else.
    private func iphoneFirst(_ types: [SimDeviceType]) -> [SimDeviceType] {
        let iphones = types.filter { $0.name.hasPrefix("iPhone") }.reversed()
        let others = types.filter { !$0.name.hasPrefix("iPhone") }
        return Array(iphones) + others
    }
}
