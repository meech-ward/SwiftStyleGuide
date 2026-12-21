import PrintStudio

// Every kiosk in the studio would share this one desk.
let desk = PressDesk()
print(listing(for: await desk.waitingList))

let ana = await desk.join(memberID: "ana")
let ben = await desk.join(memberID: "ben")
print(listing(for: await desk.waitingList))

await desk.leave(ana)
if let place = await desk.waitingList.place(of: ben) {
  print("ana left. Ticket \(ben.number) is now number \(place) in line.")
}

if let called = await desk.callNext() {
  print("Calling ticket \(called.number): \(called.memberID)")
}
print(listing(for: await desk.waitingList))

func listing(for list: WaitingList) -> String {
  guard !list.tickets.isEmpty else { return "Nobody is waiting." }
  return list.tickets
    .map { "Ticket \($0.number): \($0.memberID)" }
    .joined(separator: "\n")
}
