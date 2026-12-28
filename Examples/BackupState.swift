// Run on macOS with full Xcode and Swift 6.4 from this directory.
// work=$(mktemp -d)
// xcrun --sdk macosx swiftc -swift-version 6 -parse-as-library BackupState.swift -o "$work/check" && "$work/check"
// The driver copies temporary files. It controls when the caller acts on a displayed value.

import Foundation
import Synchronization

nonisolated struct BackupStatus: Sendable, Equatable {
  enum Phase: String, Sendable {
    case running, stopping, stopped, finished, failed
  }

  let total: Int
  var copied = 0
  var phase = Phase.running

  var ended: Bool { phase == .finished || phase == .stopped || phase == .failed }
  var label: String { "\(copied)/\(total) \(phase.rawValue)" }
}

// Only the worker reports copy outcomes. Any client can read status or request a stop.
actor Backup {
  private(set) var status: BackupStatus
  private var copying = false
  private let gate = CopyGate()
  private var listeners: [UUID: AsyncStream<BackupStatus>.Continuation] = [:]

  init(fileCount: Int) {
    precondition(fileCount > 0)
    status = BackupStatus(total: fileCount)
  }

  deinit {
    for listener in listeners.values { listener.finish() }
  }

  // Validate and change the state in one actor turn. A screen may be behind.
  func requestStop() -> Bool {
    guard status.phase == .running else { return false }
    gate.close()
    status.phase = copying ? .stopping : .stopped
    publish()
    return true
  }

  // One worker calls this sequentially. A stop can arrive during the copy.
  // The worker decides when to check its task flag. Here we handle what the copy reports.
  fileprivate func copyNext(_ copy: @Sendable (CopyGate) async throws -> Bool) async throws {
    guard status.phase != .stopped else { return }
    precondition(!copying && !status.ended)
    copying = true
    defer { copying = false }
    let didCopy: Bool
    do {
      didCopy = try await copy(gate)
    }
    catch {
      status.phase = error is CancellationError ? .stopped : .failed
      publish()
      throw error
    }
    if didCopy {
      status.copied += 1
      if status.copied == status.total {
        status.phase = .finished
      }
      else if status.phase == .stopping {
        status.phase = .stopped
      }
    }
    else {
      precondition(status.phase == .stopping)
      status.phase = .stopped
    }
    publish()
  }

  // Seed each screen with the current status. A later update can replace it before the first read.
  func updates() -> AsyncStream<BackupStatus> {
    let (stream, listener) = AsyncStream.makeStream(
      of: BackupStatus.self,
      bufferingPolicy: .bufferingNewest(1)
    )
    listener.yield(status)
    if status.ended {
      listener.finish()
    }
    else {
      let id = UUID()
      listener.onTermination = { [weak self] _ in
        Task { await self?.removeListener(id) }
      }
      listeners[id] = listener
    }
    return stream
  }

  private func removeListener(_ id: UUID) {
    listeners[id] = nil
  }

  private func publish() {
    for listener in listeners.values {
      listener.yield(status)
      if status.ended { listener.finish() }
    }
    if status.ended { listeners.removeAll() }
  }
}

// This delegate must return a Bool before FileManager can proceed.
// Closing the gate prevents future approvals. An approved copy can still finish.
private nonisolated final class CopyGate: NSObject, FileManagerDelegate, Sendable {
  private let allowed = Mutex(true)

  func close() {
    allowed.withLock { $0 = false }
  }

  func fileManager(_ fileManager: FileManager, shouldCopyItemAt srcURL: URL, to dstURL: URL) -> Bool {
    allowed.withLock { $0 }
  }
}

#if canImport(SwiftUI)
  import SwiftUI

  // A real call site. The CLI exercises the same API without launching a window.
  @MainActor
  struct BackupRow: View {
    let backup: Backup

    var body: some View {
      // Keep the observation task and its last value with the same backup.
      BackupRowContent(backup: backup)
        .id(ObjectIdentifier(backup))
    }
  }

  @MainActor
  private struct BackupRowContent: View {
    let backup: Backup
    @State private var displayed: BackupStatus?

    var body: some View {
      HStack {
        Text(displayed?.label ?? "Reading status…")
        Button("Stop") {
          Task { _ = await backup.requestStop() }
        }
        .disabled(displayed?.phase != .running)
      }
      .task {
        for await status in await backup.updates() {
          guard !Task.isCancelled else { return }
          displayed = status
        }
      }
    }
  }
#endif

// MARK: - Deterministic demonstration

// Run synchronous disk operations on a dispatch queue. No lock spans the copy.
private nonisolated func copyTestFile(using gate: CopyGate, createSource: Bool = true) async throws -> Bool {
  try await withCheckedThrowingContinuation { continuation in
    DispatchQueue.global(qos: .utility).async {
      continuation.resume(
        with: Result {
          let manager = FileManager()
          let folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
          try manager.createDirectory(at: folder, withIntermediateDirectories: false)
          defer { try? manager.removeItem(at: folder) }
          let source = folder.appendingPathComponent("source")
          let target = folder.appendingPathComponent("target")
          let contents = Data("temporary test file".utf8)
          if createSource { try contents.write(to: source) }
          manager.delegate = gate
          try manager.copyItem(at: source, to: target)
          guard manager.fileExists(atPath: target.path) else { return false }
          let copied = try Data(contentsOf: target)
          precondition(copied == contents)
          return true
        }
      )
    }
  }
}

@main
enum Demo {
  nonisolated enum StopTiming: String, CaseIterable, Sendable {
    case beforeApproval, beforeCompletionReport, afterCompletionReport
  }

  static func main() async throws {
    for timing in StopTiming.allCases {
      try await run(timing)
    }
    try await run(.beforeCompletionReport, total: 3)
    await checkThrownCancellation()
    await checkOwnerRelease()
    await checkMissingFile()
  }

  private nonisolated static func run(_ timing: StopTiming, total: Int = 2) async throws {
    let backup = Backup(fileCount: total)
    // The owner already has a real status, even before any work or UI subscription.
    let initial = await backup.status
    precondition(initial.total == total && initial.copied == 0 && initial.phase == .running)
    try await backup.copyNext { try await copyTestFile(using: $0) }

    // A late subscriber gets the current state. Hold that frame while work proceeds.
    var screen = await backup.updates().makeAsyncIterator()
    guard let shown = await screen.next() else { fatalError("Missing initial status") }
    precondition(shown.copied == 1 && shown.phase == .running)

    // Place the stop on either side of approval and completion without sleeps.
    try await backup.copyNext { gate in
      if timing == .beforeApproval {
        let accepted = await backup.requestStop()
        precondition(accepted)
      }
      let copied = try await copyTestFile(using: gate)
      if timing == .beforeCompletionReport {
        let accepted = await backup.requestStop()
        precondition(accepted)
      }
      return copied
    }

    let actual = await backup.status
    let nextFrame = await screen.next()
    let end = await screen.next()
    let canStillStop = await backup.requestStop()
    precondition(!canStillStop && nextFrame == actual && end == nil)
    let stopped = timing == .beforeApproval || total > 2
    precondition(actual.phase == (stopped ? .stopped : .finished))
    precondition(actual.copied == (timing == .beforeApproval ? 1 : 2))
    print("\(timing) | screen \(shown.label) | final \(actual.label)")
  }

  private nonisolated static func checkThrownCancellation() async {
    let backup = Backup(fileCount: 2)
    let result = await Result {
      try await backup.copyNext { _ in throw CancellationError() }
    }
    guard case .failure(is CancellationError) = result else { fatalError("Lost cancellation") }
    let status = await backup.status
    precondition(status.phase == .stopped)
    print("A thrown CancellationError stopped the backup and reached the caller")
  }

  private nonisolated static func checkOwnerRelease() async {
    func updates() async -> AsyncStream<BackupStatus> {
      await Backup(fileCount: 2).updates()
    }
    var screen = await updates().makeAsyncIterator()
    let initial = await screen.next()
    let end = await screen.next()
    precondition(initial?.phase == .running && end == nil)
    print("Reader ended when the worker went away")
  }

  private nonisolated static func checkMissingFile() async {
    let backup = Backup(fileCount: 2)
    var screen = await backup.updates().makeAsyncIterator()
    let initial = await screen.next()
    precondition(initial?.phase == .running)
    let outcome = await Result {
      try await backup.copyNext { try await copyTestFile(using: $0, createSource: false) }
    }
    guard case .failure(let error as CocoaError) = outcome, error.code == .fileReadNoSuchFile else {
      fatalError("Expected the original missing-file error")
    }

    let final = await screen.next()
    let end = await screen.next()
    var late = await backup.updates().makeAsyncIterator()
    let replay = await late.next()
    let lateEnd = await late.next()
    let accepted = await backup.requestStop()
    precondition(final?.phase == .failed && final?.copied == 0 && !accepted)
    precondition(replay == final && end == nil && lateEnd == nil)
    print("Missing source | both readers received failure and ended")
  }
}
