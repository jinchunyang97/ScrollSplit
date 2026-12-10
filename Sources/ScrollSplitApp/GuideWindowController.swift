import AppKit
import SwiftUI

/// Observable state bridge driving the ultra-minimal setup & status popover window.
@MainActor
final class GuideViewModel: ObservableObject {
    @Published var isTrusted: Bool = false
    @Published var isEnabled: Bool = true
    @Published var isRunning: Bool = false
    @Published var launchAtLogin: Bool = false
    @Published var launchAtLoginSupported: Bool = false

    var onRequestPermission: (() -> Void)?
    var onToggleEnabled: ((Bool) -> Void)?
    var onToggleLaunchAtLogin: ((Bool) -> Void)?
    var onDismiss: (() -> Void)?
}

/// Compact Apple-style setup/status card shown only on first run or when re-opening the app icon.
@MainActor
final class GuideWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    let viewModel = GuideViewModel()

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    func showWindow() {
        if window == nil {
            let hosting = NSHostingController(rootView: GuideWindowView(model: viewModel))

            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 310),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.title = L10n.appName
            win.titlebarAppearsTransparent = true
            win.titleVisibility = .hidden
            win.isMovableByWindowBackground = true
            win.isReleasedWhenClosed = false
            win.backgroundColor = .windowBackgroundColor
            win.contentViewController = hosting
            win.delegate = self
            win.center()

            window = win
        }

        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func closeWindow() {
        window?.orderOut(nil)
    }

    func windowWillClose(_ notification: Notification) {
        viewModel.onDismiss?()
    }
}

private struct GuideWindowView: View {
    @ObservedObject var model: GuideViewModel

    private var appIconImage: NSImage {
        NSApp.applicationIconImage
            ?? NSImage(systemSymbolName: "computermouse.fill", accessibilityDescription: nil)
            ?? NSImage()
    }

    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: appIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 60, height: 60)
                .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
                .padding(.top, 6)

            if !model.isTrusted {
                VStack(spacing: 8) {
                    Text(L10n.guideNeedsPermissionTitle)
                        .font(.system(size: 19, weight: .bold))
                    Text(L10n.guideNeedsPermissionDesc)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    model.onRequestPermission?()
                } label: {
                    Text(L10n.guideOpenSettingsButton)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 4)
            } else {
                VStack(spacing: 5) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(model.isEnabled && model.isRunning ? Color.green : Color.orange)
                            .frame(width: 9, height: 9)
                        Text(model.isEnabled && model.isRunning ? L10n.guideActiveTitle : L10n.guidePausedTitle)
                            .font(.system(size: 19, weight: .bold))
                    }
                    Text(L10n.guideModeSummary)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 0) {
                    toggleRow(
                        title: L10n.guideEnableRow,
                        isOn: Binding(
                            get: { model.isEnabled },
                            set: { model.onToggleEnabled?($0) }
                        )
                    )
                    Divider().padding(.horizontal, 12)
                    toggleRow(
                        title: L10n.guideLaunchAtLoginRow,
                        isOn: Binding(
                            get: { model.launchAtLogin },
                            set: { model.onToggleLaunchAtLogin?($0) }
                        ),
                        disabled: !model.launchAtLoginSupported
                    )
                }
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                Button {
                    model.onDismiss?()
                } label: {
                    Text(L10n.guideDoneButton)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 20)
        .frame(width: 320)
    }

    private func toggleRow(title: String, isOn: Binding<Bool>, disabled: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13.5, weight: .medium))
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(disabled)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
