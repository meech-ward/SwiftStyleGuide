// Count predicate calls, independent of elapsed time. The counter does not affect which pages qualify.
private struct Page {
  let path: String
  let expired: Bool
}

@main
private enum Check {
  static func main() {
    for matches in [10, 11, 10_000] {
      let pages = (0..<10_000).map { Page(path: String($0), expired: $0 < matches) }
      var count = 0
      func qualifies(_ page: Page) -> Bool {
        count += 1
        return page.expired
      }
      let paths = Array(pages.lazy.filter(qualifies).prefix(10).map(\.path))
      let lazyCalls = count

      count = 0
      var firstTen: [String] = []
      for page in pages where qualifies(page) {
        firstTen.append(page.path)
        if firstTen.count == 10 { break }
      }
      precondition(paths == firstTen && firstTen.count == 10 && count == 10)
      print("Matches", matches, "· lazy", lazyCalls, "· loop", count)
    }
  }
}
