import Foundation

/// A numbered entry in one desk's waiting list.
///
/// Only a desk issues tickets, and it never reuses a number. A member who leaves and joins again holds a
/// different ticket. The number is fixed, while the place in line moves up as others leave or are called.
public struct Ticket: Sendable, Equatable {
  public let number: Int
  public let memberID: String
  // Another desk may issue ticket 1 to the same member, even after an app restart.
  fileprivate let issuer: UUID
}

/// Everyone waiting at one moment, in the order they will be called.
public struct WaitingList: Sendable, Equatable {
  public let tickets: [Ticket]

  /// The ticket's position in line, counting from 1. `nil` means the ticket has left or been called.
  public func place(of ticket: Ticket) -> Int? {
    tickets.firstIndex(of: ticket).map { $0 + 1 }
  }
}

/// Owns the waiting list for one press.
///
/// Any number of kiosks can share a desk. Its methods never suspend, so each call completes before the next one
/// starts. When two kiosks act at the same moment, either can go first.
public actor PressDesk {
  private let id = UUID()
  private var waiting: [Ticket] = []
  private var lastNumber = 0

  public init() {}

  /// A snapshot for display. It is empty when nobody is waiting.
  public var waitingList: WaitingList {
    WaitingList(tickets: waiting)
  }

  /// Adds a member to the end of the line, or returns their existing ticket if they are already waiting.
  ///
  /// - Parameter memberID: A unique ID. Two members can share a display name.
  public func join(memberID: String) -> Ticket {
    if let existing = waiting.first(where: { $0.memberID == memberID }) {
      return existing
    }

    lastNumber += 1
    let ticket = Ticket(number: lastNumber, memberID: memberID, issuer: id)
    waiting.append(ticket)
    return ticket
  }

  /// Gives up the place held by this exact ticket.
  ///
  /// The desk ignores tickets it never issued and tickets that have already left or been called.
  ///
  /// - Returns: `true` if this call removed the ticket.
  @discardableResult
  public func leave(_ ticket: Ticket) -> Bool {
    guard let index = waiting.firstIndex(of: ticket) else { return false }
    waiting.remove(at: index)
    return true
  }

  /// Removes and returns the first ticket in line, or returns `nil` when nobody is waiting.
  ///
  /// The called member is no longer waiting, so joining again gives them a fresh ticket.
  public func callNext() -> Ticket? {
    guard !waiting.isEmpty else { return nil }
    return waiting.removeFirst()
  }
}
