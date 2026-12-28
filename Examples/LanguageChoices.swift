// Swift 6.4. From this directory, run
// work=$(mktemp -d)
// swiftc -swift-version 6 -parse-as-library LanguageChoices.swift -o "$work/check" && "$work/check"

private func compareSearches() {
  let numbers = Array(1...10_000)
  var calls = 0
  func qualifies(_ number: Int) -> Bool {
    calls += 1
    return number.isMultiple(of: 3)
  }

  let found = numbers.contains(where: qualifies)
  print("contains", calls, "calls")
  calls = 0
  let first = numbers.first(where: qualifies)
  print("first", calls, "calls")
  calls = 0
  let filtered = numbers.filter(qualifies).first
  print("filter then first", calls, "calls")
  precondition(found && first == 3 && filtered == first)
}

// The same CSV value viewed through two interfaces. Only one requires a media type.
private protocol FileFormat {
  var fileExtension: String { get }
}

extension FileFormat {
  var mediaType: String { "text/plain" }

  func filename(stem: String) -> String {
    "\(stem).\(fileExtension)"
  }
}

private protocol ExportFormat: FileFormat {
  var mediaType: String { get }
}

private struct CSV: ExportFormat {
  var fileExtension: String { "csv" }
  var mediaType: String { "text/csv" }
}

private func compareFormats() {
  func extensionOnly(_ format: some FileFormat) -> String { format.mediaType }
  func required(_ format: some ExportFormat) -> String { format.mediaType }

  let csv = CSV()
  let file: any FileFormat = csv
  let export: any ExportFormat = csv
  print("Concrete", csv.mediaType)
  print("Extension only · generic", extensionOnly(csv), "· existential", file.mediaType)
  print("Requirement · generic", required(csv), "· existential", export.mediaType)
  precondition(csv.mediaType == "text/csv")
  precondition(extensionOnly(csv) == "text/plain" && file.mediaType == "text/plain")
  precondition(required(csv) == csv.mediaType && export.mediaType == csv.mediaType)
  precondition(file.filename(stem: "report") == "report.csv")
}

@main private enum LanguageChoices {
  static func main() {
    compareSearches()
    compareFormats()
  }
}
