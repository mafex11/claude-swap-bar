import AppKit
import ServiceManagement
import SwapCore
import SwiftUI

extension Presentation.Tone {
    var color: Color {
        switch self {
        case .normal: return .secondary
        case .good: return .green
        case .warn: return .orange
        case .bad: return .red
        case .dim: return Color.secondary.opacity(0.6)
        }
    }
}

/// Small quiet button used across the panel.
struct ChipStyle: ButtonStyle {
    var prominent = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(prominent ? Color.accentColor : Color.primary.opacity(configuration.isPressed ? 0.2 : 0.1)))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Rectangle())
    }
}

struct Panel: View {
    @EnvironmentObject var model: Model
    /// Off when drawing the panel to a picture (`--render`): there is no window to pin.
    var pinned = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.login != nil {
                LoginView()
                Divider()
            }
            MachineSection(machine: model.local)
            if let remote = model.remote {
                MachineSection(machine: remote)
            }
            Footer()
        }
        .padding(14)
        .frame(width: 320)
        .background { if pinned { PinToMenuBar() } }
        .onAppear { model.opened() }
    }
}

struct MachineSection: View {
    @EnvironmentObject var model: Model
    let machine: Machine

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(machine.title.uppercased())
                    .font(.caption2.weight(.semibold)).kerning(0.6).foregroundStyle(.secondary)
                Spacer()
                if let s = machine.snapshot {
                    Text(Presentation.summary(s, now: model.now))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            if let problem = machine.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let s = machine.snapshot {
                VStack(alignment: .leading, spacing: 8) {
                    if let active = s.accounts.first(where: { $0.active }) {
                        ActiveCard(account: active)
                    }
                    VStack(spacing: 0) {
                        ForEach(s.accounts.filter { !$0.active }) { account in
                            AccountRow(account: account, machine: machine)
                        }
                    }
                }
                .opacity(machine.isRemote && machine.problem != nil ? 0.55 : 1)
                let extra = Presentation.extraUSD(s)
                if extra > 0 {
                    Text(String(format: "Extra usage this month: $%.2f", extra))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private func tooltip(_ account: Account, now: Double) -> String {
    let weekly = Presentation.weekly(account, now: now)
    return [account.email, Presentation.note(account, now: now).text,
            weekly.isEmpty ? nil : "Weekly: \(weekly)",
            account.checkedAt.map { "Checked \(Presentation.ago($0, now: now))" }]
        .compactMap { $0 }.joined(separator: "\n")
}

/// The account in use: the one thing worth reading at a glance.
struct ActiveCard: View {
    @EnvironmentObject var model: Model
    let account: Account

    var body: some View {
        let now = model.now
        let percent = Presentation.sessionPercent(account, now: now)
        let tone = Presentation.usageTone(percent)
        let note = Presentation.note(account, now: now)
        let weekly = Presentation.weekly(account, now: now)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(account.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text("IN USE")
                    .font(.system(size: 9, weight: .bold)).kerning(0.5)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .foregroundStyle(Color.accentColor)
                    .background(Capsule().fill(Color.accentColor.opacity(0.18)))
                Spacer()
                if account.login == .ok {
                    (Text("\(percent)").font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
                     + Text("%").font(.system(size: 13, weight: .semibold, design: .rounded)))
                        .foregroundColor(tone.color)
                }
            }
            if account.login == .ok {
                UsageBar(percent: percent, tone: tone).frame(height: 6)
            }
            HStack {
                Text(note.text).foregroundStyle(note.tone.color)
                Spacer()
                if !weekly.isEmpty { Text(weekly).foregroundStyle(.secondary) }
            }
            .font(.caption2).lineLimit(1)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.07)))
        .help(tooltip(account, now: now))
    }
}

struct AccountRow: View {
    @EnvironmentObject var model: Model
    let account: Account
    let machine: Machine
    @State private var hovering = false

    var body: some View {
        let now = model.now
        let percent = Presentation.sessionPercent(account, now: now)
        let tone = Presentation.usageTone(percent)
        let note = Presentation.shortNote(account, now: now)
        let idle = model.busy == nil && model.login == nil
        HStack(spacing: 8) {
            Text(account.name)
                .font(.system(size: 12))
                .foregroundStyle(account.login == .ok ? .primary : .secondary)
                .frame(width: 72, alignment: .leading).lineLimit(1)
            if account.login == .ok {
                UsageBar(percent: percent, tone: tone).frame(height: 4)
                Text("\(percent)%").font(.system(size: 12, weight: .medium)).monospacedDigit()
                    .foregroundStyle(tone.color)
                    .frame(width: 34, alignment: .trailing)
                if hovering, !machine.isRemote {
                    Button("Use") { model.use(account) }
                        .buttonStyle(ChipStyle(prominent: true)).disabled(!idle)
                        .frame(width: 70, alignment: .trailing)
                } else {
                    Text(note.text).font(.caption2).monospacedDigit()
                        .foregroundStyle(note.tone.color)
                        .frame(width: 70, alignment: .trailing).lineLimit(1)
                }
            } else {
                Text(note.text).font(.caption2).foregroundStyle(note.tone.color)
                Spacer(minLength: 0)
                if machine.loginHelper != nil {
                    Button("Log in") { model.startLogin(account, on: machine) }
                        .buttonStyle(ChipStyle()).disabled(!idle)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color.primary.opacity(hovering ? 0.06 : 0)))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .help(tooltip(account, now: now))
    }
}

struct UsageBar: View {
    let percent: Int
    let tone: Presentation.Tone

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule().fill(tone.color)
                    .frame(width: max(percent > 0 ? geo.size.height : 0, geo.size.width * CGFloat(min(percent, 100)) / 100))
            }
        }
    }
}

struct LoginView: View {
    @EnvironmentObject var model: Model

    var body: some View {
        if let flow = model.login {
            VStack(alignment: .leading, spacing: 6) {
                Text("Log in \(flow.account.name) on \(flow.isRemote ? (model.remote?.title ?? "the other machine") : "this Mac")")
                    .font(.headline)
                switch flow.phase {
                case .starting:
                    HStack { ProgressView().controlSize(.small); Text("Getting a sign-in link…") }
                case .waitingForCode, .finishing:
                    Text("Sign in as \(flow.account.email) in the browser, approve, then paste the code it shows. If the browser is signed in to another account, copy the link into a private window instead.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        TextField("Code", text: Binding(get: { model.login?.code ?? "" },
                                                        set: { model.login?.code = $0 }))
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { model.finishLogin() }
                        if flow.phase == .finishing {
                            ProgressView().controlSize(.small)
                        } else {
                            Button("Finish") { model.finishLogin() }
                                .keyboardShortcut(.defaultAction)
                                .disabled(flow.code.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    .disabled(flow.phase == .finishing)
                case .failed(let why):
                    Label(why, systemImage: "xmark.octagon.fill")
                        .font(.caption).foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    if let link = flow.link, flow.phase == .waitingForCode {
                        Button("Open Link Again") { NSWorkspace.shared.open(link) }
                        Button("Copy Link") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(link.absoluteString, forType: .string)
                        }
                    }
                    if case .failed = flow.phase {
                        Button("Try Again") {
                            if let machine = flow.isRemote ? model.remote : model.local {
                                model.startLogin(flow.account, on: machine)
                            }
                        }
                    }
                    Spacer()
                    Button("Cancel") { model.cancelLogin() }.disabled(flow.phase == .finishing)
                }
                .controlSize(.small)
            }
        }
    }
}

struct Footer: View {
    @EnvironmentObject var model: Model
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let busy = model.busy {
                HStack { ProgressView().controlSize(.small); Text(busy).font(.caption) }
            } else if let notice = model.notice {
                Text(notice).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 6) {
                Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(ChipStyle()).disabled(model.busy != nil).help("Check usage now")
                if let s = model.local.snapshot {
                    Text("Updated \(Presentation.ago(s.writtenAt, now: model.now))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    do {
                        if opensAtLogin { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
                    } catch {
                        model.notice = "Couldn't change the login item: \(error.localizedDescription)"
                    }
                    opensAtLogin = SMAppService.mainApp.status == .enabled
                } label: {
                    Label("At login", systemImage: opensAtLogin ? "checkmark.circle.fill" : "circle")
                }
                .buttonStyle(ChipStyle()).help("Open Claude Swap when you log in")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .buttonStyle(ChipStyle()).help("Quit Claude Swap")
            }
        }
    }
}
