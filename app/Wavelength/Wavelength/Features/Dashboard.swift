import SwiftUI
import UIKit

// MARK: - Theme

enum Theme {

    /// Pale grey page background.
    static let mist = Color(light: 0xE6E6E6, dark: 0x0B1B29)

    /// Deeper blue: the upper diagonal band.
    static let azure = Color(light: 0x6DB6ED, dark: 0x16496F)

    /// Lighter blue: fills everything below the band.
    static let sky = Color(light: 0x80C8ED, dark: 0x1D5D8A)

    /// Raised surface for the panel and list rows.
    static let panel = Color(light: 0xF8FBFD, dark: 0x10283B)

    /// Primary text and the filled power button.
    static let ink = Color(light: 0x0B2A42, dark: 0xEAF4FB)

    /// Secondary text. Readable on every colour above.
    static let inkSoft = Color(light: 0x1F3D56, dark: 0xB9D2E3)
}

private extension Color {

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

// MARK: - Dashboard

struct DashboardView: View {

    @AppStorage("selectedServerID")
    private var selectedServerID = "fra"

    @State private var status: VPNStatus
    @State private var connectedDate = Date().addingTimeInterval(-2538)
    @State private var showingKey = false
    @State private var showingLocations = false
    @State private var showingDetails = false

    @State private var downloadSpeed = 84.6
    @State private var uploadSpeed = 21.3

    @State private var simulationTask: Task<Void, Never>?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(status: VPNStatus = .connected) {
        _status = State(initialValue: status)
    }

    private var selectedServer: VPNServer? {
        ServerCatalog.server(id: selectedServerID)
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    statusHeader
                    powerButton
                    infoPanel
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .background {
                DiagonalBackground()
                    .ignoresSafeArea()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar { toolbarContent }
            .sheet(isPresented: $showingLocations) {
                LocationPicker(
                    selectedServerID: $selectedServerID,
                    status: status,
                    onDisconnect: toggleConnection
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingKey) {
                DeviceKeySheet()
                    .presentationDetents([.medium])
            }
        }
        .tint(Theme.ink)
        .onDisappear {
            simulationTask?.cancel()
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {

        ToolbarItem(placement: .principal) {
            Text("Wavelength VPN")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.ink)
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showingKey = true
            } label: {
                Image(systemName: "key")
            }
            .accessibilityLabel("Device key")
        }

        #if DEBUG
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Picker("Simulate state", selection: previewStatus) {
                    ForEach(VPNStatus.allCases) { state in
                        Text(state.label).tag(state)
                    }
                }
            } label: {
                Image(systemName: "ladybug")
            }
            .accessibilityLabel("Simulate connection state")
        }
        #endif
    }

    // MARK: Status Header

    private var statusHeader: some View {
        VStack(alignment: .leading, spacing: 6) {

            Text(status.label)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)

            Text(status.description)
                .font(.body)
                .foregroundStyle(Theme.inkSoft)

            // Always laid out, so the page doesn't jump when the state changes.
            Text(connectedDate, style: .timer)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.ink)
                .padding(.top, 2)
                .opacity(status == .connected ? 1 : 0)
                .accessibilityHidden(status != .connected)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Power Button

    private var powerButton: some View {
        Button(action: toggleConnection) {
            ZStack {

                Circle()
                    .fill(status == .disconnected ? Theme.ink : Theme.panel)

                if status.isBusy {
                    ProgressRing(reduceMotion: reduceMotion)
                }

                VStack(spacing: 10) {
                    Image(systemName: "power")
                        .font(.system(size: 52, weight: .medium))

                    if !status.isBusy {
                        Text(status == .connected ? "Disconnect" : "Connect")
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
                .foregroundStyle(status == .disconnected ? Theme.panel : Theme.ink)
                .opacity(status.isBusy ? 0.45 : 1)
            }
            .frame(width: 184, height: 184)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .disabled(status.isBusy || selectedServer == nil)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(status == .connected ? "Disconnect" : "Connect")
        .accessibilityValue(status.label)
    }

    // MARK: Info Panel

    private var infoPanel: some View {
        VStack(spacing: 0) {
            locationRow
            Divider()
            speedRow
            Divider()
            detailsSection
        }
        .background(
            Theme.panel,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var locationRow: some View {
        Button {
            showingLocations = true
        } label: {
            HStack(spacing: 14) {

                if let server = selectedServer {
                    ServerLabel(server: server)
                    Spacer(minLength: 8)
                    LatencyLabel(server: server)
                } else {
                    Text("Choose a location")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Spacer()
                }

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows all locations")
    }

    private var speedRow: some View {
        HStack(spacing: 0) {
            speed("Download", icon: "arrow.down", value: downloadSpeed)
            Divider()
            speed("Upload", icon: "arrow.up", value: uploadSpeed)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func speed(
        _ title: String,
        icon: String,
        value: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {

            Label(title, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(Theme.inkSoft)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(status == .connected ? String(format: "%.1f", value) : "–")
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.ink)

                if status == .connected {
                    Text("Mbps")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .accessibilityElement(children: .combine)
    }

    private var detailsSection: some View {
        VStack(spacing: 0) {

            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    showingDetails.toggle()
                }
            } label: {
                HStack {
                    Text("Connection details")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .rotationEffect(.degrees(showingDetails ? 180 : 0))
                }
                .padding(18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(showingDetails ? "Expanded" : "Collapsed")

            if showingDetails {
                VStack(spacing: 14) {
                    detailRow("Protocol", value: "WireGuard")
                    detailRow("Encryption", value: "ChaCha20")
                    detailRow(
                        "IP address",
                        value: status == .connected
                            ? "185.220.101.42"
                            : "Not connected"
                    )
                    detailRow(
                        "DNS protection",
                        value: status == .connected ? "Enabled" : "Inactive"
                    )
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 20)
                .transition(.opacity)
            }
        }
    }

    private func detailRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(Theme.inkSoft)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .foregroundStyle(Theme.ink)
                .textSelection(.enabled)
        }
        .font(.subheadline)
    }

    // MARK: Connection Simulation

    private func toggleConnection() {

        simulationTask?.cancel()

        let isDisconnecting = status.isActive
        setStatus(isDisconnecting ? .disconnecting : .connecting)

        simulationTask = Task { @MainActor in

            try? await Task.sleep(for: .seconds(isDisconnecting ? 1.5 : 2.5))

            guard !Task.isCancelled else { return }

            if !isDisconnecting {
                connectedDate = Date()
            }
            setStatus(isDisconnecting ? .disconnected : .connected)
        }
    }

    private func setStatus(_ newStatus: VPNStatus) {
        withAnimation(.easeInOut(duration: 0.25)) {
            status = newStatus
        }
    }

    #if DEBUG
    /// Jumps straight to a state so the layout can be checked.
    private var previewStatus: Binding<VPNStatus> {
        Binding(
            get: { status },
            set: { newStatus in
                simulationTask?.cancel()
                if newStatus == .connected {
                    connectedDate = Date().addingTimeInterval(-2538)
                }
                setStatus(newStatus)
            }
        )
    }
    #endif
}

// MARK: - Background

/// The placeholder's two diagonal bands, fixed in place for every state.
private struct DiagonalBackground: View {

    /// How far down the screen the blue begins: 0 is the top, 1 is the bottom.
    private let level: CGFloat = 0.28

    var body: some View {
        ZStack {
            Theme.mist
            DiagonalFill(level: level, slope: 0.27)
                .fill(Theme.azure)
            DiagonalFill(level: level + 0.1, slope: 0.19)
                .fill(Theme.sky)
        }
        .accessibilityHidden(true)
    }
}

/// Fills everything below a line that climbs from left to right.
private struct DiagonalFill: Shape {

    let level: CGFloat
    let slope: CGFloat

    func path(in rect: CGRect) -> Path {
        let middle = rect.minY + rect.height * level
        let rise = rect.width * slope / 2

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: middle + rise))
        path.addLine(to: CGPoint(x: rect.maxX, y: middle - rise))
        path.addLine(to: CGPoint(x: rect.maxX, y: max(rect.maxY, middle + rise)))
        path.addLine(to: CGPoint(x: rect.minX, y: max(rect.maxY, middle + rise)))
        path.closeSubpath()
        return path
    }
}

// MARK: - Shared Pieces

private struct ServerLabel: View {

    let server: VPNServer

    var body: some View {
        HStack(spacing: 14) {
            Text(server.flag)
                .font(.largeTitle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(server.city)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Text(server.country)
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }
}

private struct LatencyLabel: View {

    let server: VPNServer

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: "cellularbars", variableValue: server.signal)
                    .font(.footnote)
                    .accessibilityHidden(true)
                Text("\(server.ping) ms")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            }
            .foregroundStyle(Theme.ink)

            Text(server.pingLabel)
                .font(.footnote)
                .foregroundStyle(Theme.inkSoft)
        }
        .accessibilityElement(children: .combine)
    }
}

/// An arc that circles the power button while connecting or disconnecting.
private struct ProgressRing: View {

    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate
                .truncatingRemainder(dividingBy: 1.4) / 1.4

            Circle()
                .trim(from: 0, to: 0.28)
                .stroke(
                    Theme.ink,
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .rotationEffect(.degrees(turn * 360))
                .padding(10)
        }
        .accessibilityHidden(true)
    }
}

private struct PressableStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Location Picker

private struct LocationPicker: View {

    @Binding var selectedServerID: String
    let status: VPNStatus
    let onDisconnect: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss

    private var canChange: Bool {
        status == .disconnected
    }

    private var servers: [VPNServer] {
        ServerCatalog.servers.sorted { $0.ping < $1.ping }
    }

    var body: some View {
        NavigationStack {
            List {
                if !canChange {
                    Section {
                        lockedNotice
                    }
                    .listRowBackground(Theme.sky)
                }

                Section("Fastest first") {
                    ForEach(servers) { server in
                        row(for: server)
                    }
                }
                .listRowBackground(Theme.panel)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.mist)
            .navigationTitle("Locations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Theme.ink)
    }

    private var lockedNotice: some View {
        HStack {
            Text("Disconnect to change location")
                .font(.subheadline)
            Spacer()
            if status == .connected {
                Button("Disconnect") { onDisconnect() }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderless)
            } else {
                ProgressView()
            }
        }
        .foregroundStyle(Theme.ink)
    }

    private func row(for server: VPNServer) -> some View {
        let isSelected = server.id == selectedServerID

        return Button {
            selectedServerID = server.id
            dismiss()
        } label: {
            HStack(spacing: 14) {
                ServerLabel(server: server)
                Spacer(minLength: 8)
                LatencyLabel(server: server)
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canChange)
        .opacity(canChange || isSelected ? 1 : 0.5)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Device Key Sheet

private struct DeviceKeySheet: View {

    private let deviceKey = "WAVELENGTH-DEVICE-8F29-A741-CC12"

    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {

                Text("This key identifies your device when it connects.")
                    .font(.body)
                    .foregroundStyle(Theme.inkSoft)

                Text(deviceKey)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(Theme.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(
                        Theme.panel,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )

                Button {
                    UIPasteboard.general.string = deviceKey
                    copied = true
                } label: {
                    Label(
                        copied ? "Copied" : "Copy key",
                        systemImage: copied ? "checkmark" : "doc.on.doc"
                    )
                    .font(.headline)
                    .foregroundStyle(Theme.panel)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.ink, in: Capsule())
                }
                .buttonStyle(PressableStyle())

                Spacer()
            }
            .padding(20)
            .background(Theme.mist.ignoresSafeArea())
            .navigationTitle("Device key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Theme.ink)
    }
}

// MARK: - VPN Status

enum VPNStatus: String, CaseIterable, Identifiable {

    case disconnected
    case connecting
    case connected
    case disconnecting

    var id: String { rawValue }

    var label: String {
        switch self {
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting"
        case .connected: return "Protected"
        case .disconnecting: return "Disconnecting"
        }
    }

    var description: String {
        switch self {
        case .disconnected: return "Your connection is not protected"
        case .connecting: return "Establishing secure connection…"
        case .connected: return "Your connection is protected"
        case .disconnecting: return "Closing secure connection…"
        }
    }

    var icon: String {
        switch self {
        case .disconnected: return "shield.slash"
        case .connecting, .disconnecting: return "shield.lefthalf.filled"
        case .connected: return "checkmark.shield.fill"
        }
    }

    var isActive: Bool {
        self == .connected || self == .disconnecting
    }

    var isBusy: Bool {
        self == .connecting || self == .disconnecting
    }
}

// MARK: - VPN Server

struct VPNServer: Identifiable {

    let id: String
    let country: String
    let city: String
    let flag: String
    let ping: Int

    var pingLabel: String {
        switch ping {
        case 0..<50: return "Excellent"
        case 50..<100: return "Good"
        default: return "Fair"
        }
    }

    /// Signal strength from 0 to 1, for the bars symbol.
    var signal: Double {
        switch ping {
        case 0..<50: return 1
        case 50..<100: return 0.7
        default: return 0.4
        }
    }
}

// MARK: - Server Catalog

enum ServerCatalog {

    static let servers: [VPNServer] = [
        VPNServer(id: "fra", country: "Germany", city: "Frankfurt", flag: "🇩🇪", ping: 24),
        VPNServer(id: "lon", country: "United Kingdom", city: "London", flag: "🇬🇧", ping: 12),
        VPNServer(id: "nyc", country: "United States", city: "New York", flag: "🇺🇸", ping: 86),
        VPNServer(id: "ams", country: "Netherlands", city: "Amsterdam", flag: "🇳🇱", ping: 19),
        VPNServer(id: "zrh", country: "Switzerland", city: "Zurich", flag: "🇨🇭", ping: 31),
        VPNServer(id: "tok", country: "Japan", city: "Tokyo", flag: "🇯🇵", ping: 178),
        VPNServer(id: "sin", country: "Singapore", city: "Singapore", flag: "🇸🇬", ping: 165)
    ]

    static func server(id: String) -> VPNServer? {
        servers.first { $0.id == id }
    }
}

// MARK: - Previews

#Preview("Protected") {
    DashboardView()
}

#Preview("Disconnected") {
    DashboardView(status: .disconnected)
}

#Preview("Dark") {
    DashboardView()
        .preferredColorScheme(.dark)
}
