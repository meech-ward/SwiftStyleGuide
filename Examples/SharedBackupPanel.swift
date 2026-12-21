// A shared display for a screen with several readers. Compile alongside BackupState.swift.
// The view that owns the display also owns the single observation task.
#if canImport(SwiftUI)
  import SwiftUI
  import Observation

  @MainActor
  struct SharedBackupPanel: View {
    let backup: Backup

    var body: some View {
      SharedPanel(backup: backup)
        .id(ObjectIdentifier(backup))
    }
  }

  @MainActor @Observable
  private final class BackupDisplay {
    private(set) var status: BackupStatus?

    func observe(_ backup: Backup) async {
      for await value in await backup.updates() {
        guard !Task.isCancelled else { return }
        status = value
      }
    }
  }

  @MainActor
  private struct SharedPanel: View {
    let backup: Backup
    @State private var display = BackupDisplay()

    var body: some View {
      VStack {
        ProgressLabel(display: display)
        StopControl(display: display, backup: backup)
      }
      .task { await display.observe(backup) }
    }
  }

  @MainActor
  private struct ProgressLabel: View {
    let display: BackupDisplay

    var body: some View {
      Text(display.status?.label ?? "Reading status…")
    }
  }

  @MainActor
  private struct StopControl: View {
    let display: BackupDisplay
    let backup: Backup

    var body: some View {
      Button("Stop") { Task { _ = await backup.requestStop() } }
        .disabled(display.status?.phase != .running)
    }
  }
#endif
