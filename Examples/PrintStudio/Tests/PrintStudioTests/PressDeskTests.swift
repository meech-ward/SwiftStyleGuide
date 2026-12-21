import PrintStudio
import Testing

@Test func membersMoveUpTheLineAndAreCalledInOrder() async {
  let desk = PressDesk()
  let ana = await desk.join(memberID: "ana")
  let ben = await desk.join(memberID: "ben")
  let cleo = await desk.join(memberID: "cleo")
  #expect(await desk.waitingList.place(of: cleo) == 3)

  await desk.leave(ben)
  #expect(await desk.waitingList.place(of: cleo) == 2)

  #expect(await desk.callNext() == ana)
  #expect(await desk.callNext() == cleo)
}

@Test func aDeskWithNobodyWaitingShowsAnEmptyListAndCallsNobody() async {
  let desk = PressDesk()

  #expect(await desk.waitingList.tickets.isEmpty)
  #expect(await desk.callNext() == nil)
}

@Test func joiningAtBothKiosksAtOnceGivesOneTicket() async {
  let desk = PressDesk()
  async let atFrontKiosk = desk.join(memberID: "ana")
  async let atBackKiosk = desk.join(memberID: "ana")
  let (first, second) = await (atFrontKiosk, atBackKiosk)

  #expect(first == second)
  #expect(await desk.waitingList.tickets == [first])
}

@Test func aLateLeaveFromAnOldScreenKeepsTheNewPlace() async {
  let desk = PressDesk()
  let oldTicket = await desk.join(memberID: "ana")
  let ben = await desk.join(memberID: "ben")
  await desk.leave(oldTicket)
  let newTicket = await desk.join(memberID: "ana")

  let didLeave = await desk.leave(oldTicket)

  #expect(!didLeave)
  #expect(newTicket != oldTicket)
  #expect(await desk.waitingList.tickets == [ben, newTicket])
}

@Test func aTicketFromAnotherDeskCannotRemoveTheSameMembersNewPlace() async {
  let closed = PressDesk()
  let previous = await closed.join(memberID: "ana")
  let replacement = PressDesk()
  let current = await replacement.join(memberID: "ana")
  #expect(previous.number == current.number)

  let removed = await replacement.leave(previous)
  let list = await replacement.waitingList
  #expect(!removed)
  #expect(list.place(of: previous) == nil)
  #expect(list.place(of: current) == 1)
}
