// A connection has two logical channels. The SDK has already received the
// first command on each. Each reply can release one more queued command.
// One owner processes every call here. No thread race is needed.
private struct Channel {
  var sent = 1
  var result: Int?

  mutating func applyReply(_ value: Int, canSubmit: Bool) {
    result = value
    if canSubmit { sent += 1 }
  }
}

private enum Policy: CaseIterable {
  case waitForCleanup
  case stopOneAtATime
  case stopAtCapture
}

private func replay(_ policy: Policy) -> (replies: [Int], submissions: [Int]) {
  var channels = [Channel(), Channel()]
  var accepting = [true, true]

  // Replies were received first. Neither has been applied yet.
  let replies = [41, 42]

  // The transport now closes. It will take another turn to finish cleanup.
  if policy == .stopAtCapture { accepting = [false, false] }

  // While the first channel drains, its observer asks for the second
  // channel's up-to-date value. That request drains the second reply.
  if policy == .stopOneAtATime { accepting[0] = false }
  channels[0].applyReply(replies[0], canSubmit: accepting[0])
  channels[1].applyReply(replies[1], canSubmit: accepting[1])

  return (channels.compactMap(\.result), channels.map(\.sent))
}

@main private enum Demo {
  static func main() {
    for policy in Policy.allCases {
      let outcome = replay(policy)
      precondition(outcome.replies == [41, 42])
      let expected =
        switch policy {
        case .waitForCleanup: [2, 2]
        case .stopOneAtATime: [1, 2]
        case .stopAtCapture: [1, 1]
        }
      precondition(outcome.submissions == expected)
      print(policy, "replies", outcome.replies, "submissions", outcome.submissions)
    }
  }
}
