import SwiftUI

/// Small extras on a session's row in the hover list: the "job" tag for a command run with buddy-run
/// (see `Model/Jobs.swift`), and the CI status of the session's branch (see `System/CIStatus.swift`).

/// Tells a buddy-run job from a Claude Code session.
struct JobTag: View {
    var body: some View {
        Text("job")
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .padding(.vertical, 0.5)
            .background(Capsule().fill(Color.primary.opacity(0.1)))
            .help("A command run with buddy-run")
    }
}

/// The latest CI run on the session's branch: "CI" in red when it failed, green when it passed,
/// blue while it runs. Click it to open the run on GitHub. Nothing while CI status is off.
struct CIBadge: View {
    let session: SessionStore.Session
    @ObservedObject private var ci = CIMonitor.shared

    var body: some View {
        if let run = ci.run(for: session), let look = Self.look(run.indicator) {
            Button {
                CIMonitor.open(run)
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: look.symbol).font(.system(size: 9.5, weight: .semibold))
                    Text(look.label).font(.system(size: 11, weight: run.indicator == .failing ? .semibold : .regular, design: .rounded))
                }
                .foregroundStyle(look.color)
                .fixedSize()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("\(run.workflow): \(look.help) on \(session.branch ?? "this branch"). Click to open the run on GitHub")
        }
    }

    static func look(_ indicator: CIRun.Indicator) -> (symbol: String, label: String, color: Color, help: String)? {
        switch indicator {
        case .failing: ("xmark.circle.fill", "CI", MochiPalette.alert, "failed")
        case .passing: ("checkmark.circle.fill", "CI", Color(red: 0.30, green: 0.72, blue: 0.42), "passed")
        case .running: ("circle.dotted", "CI", Color(red: 0.36, green: 0.60, blue: 0.96), "running")
        case .neutral: nil
        }
    }
}

/// Settings ▸ Advanced: turning CI status on, and how often it checks.
struct CIStatusSettings: View {
    @ObservedObject private var ci = CIMonitor.shared

    var body: some View {
        Section {
            Toggle(isOn: $ci.enabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show CI Status for Session Branches")
                    Text("A red “CI” in the session list when the branch's latest GitHub Actions run failed. Click it to open the run")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Picker("Check Every", selection: $ci.minutes) {
                ForEach(CIMonitor.intervals, id: \.self) { minutes in Text("\(minutes) minutes").tag(minutes) }
            }
            .disabled(!ci.enabled)
            if ci.enabled, let problem = ci.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("CI Status")
        } footer: {
            Text("Off by default. Runs the GitHub CLI (gh run list) in each session's folder, only while there are sessions; gh asks api.github.com with your own login.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
