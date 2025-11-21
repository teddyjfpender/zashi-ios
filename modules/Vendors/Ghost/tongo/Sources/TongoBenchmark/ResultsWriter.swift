import Foundation

struct ResultsWriter {
    private let baseDirectory: String

    init(baseDirectory: String = "benchmarks/results") {
        self.baseDirectory = baseDirectory
    }

    /// Creates a timestamped directory for this benchmark run
    func createRunDirectory() throws -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        formatter.timeZone = TimeZone.current
        let timestamp = formatter.string(from: Date())

        let runDir = "\(baseDirectory)/\(timestamp)"

        let fileManager = FileManager.default
        try fileManager.createDirectory(
            atPath: runDir,
            withIntermediateDirectories: true,
            attributes: nil
        )

        return runDir
    }

    /// Writes benchmark report to JSON file
    func writeReport(_ report: BenchmarkReport, to directory: String) throws {
        let jsonString = try report.toJSON()
        let filePath = "\(directory)/benchmark-results.json"

        try jsonString.write(toFile: filePath, atomically: true, encoding: .utf8)

        print("📊 Benchmark results written to: \(filePath)")
    }

    /// Writes a summary markdown file
    func writeSummary(_ report: BenchmarkReport, to directory: String) throws {
        var markdown = "# Benchmark Results\n\n"
        markdown += "**Timestamp**: \(report.timestamp)\n"
        markdown += "**Platform**: \(report.platform)\n"
        markdown += "**Swift Version**: \(report.swiftVersion)\n"
        markdown += "**Build Configuration**: \(report.buildConfiguration)\n\n"

        for suite in report.suites {
            markdown += "## \(suite.name)\n\n"
            markdown += "\(suite.description)\n\n"
            markdown += "| Operation | Input Size | Avg Time (s) | Min (s) | Max (s) | Std Dev (s) |\n"
            markdown += "|-----------|-----------|--------------|---------|---------|-------------|\n"

            for measurement in suite.measurements {
                let inputSizeStr = measurement.inputSize.map { String($0) } ?? "N/A"
                markdown += String(format: "| %@ | %@ | %.6f | %.6f | %.6f | %.6f |\n",
                    measurement.name,
                    inputSizeStr,
                    measurement.averageTimeSeconds,
                    measurement.minTimeSeconds,
                    measurement.maxTimeSeconds,
                    measurement.standardDeviation
                )
            }
            markdown += "\n"
        }

        let filePath = "\(directory)/SUMMARY.md"
        try markdown.write(toFile: filePath, atomically: true, encoding: .utf8)

        print("📝 Summary written to: \(filePath)")
    }

    /// Writes benchmark metadata
    func writeMetadata(_ metadata: [String: Any], to directory: String) throws {
        let jsonData = try JSONSerialization.data(withJSONObject: metadata, options: .prettyPrinted)
        let filePath = "\(directory)/metadata.json"

        try jsonData.write(to: URL(fileURLWithPath: filePath))

        print("ℹ️  Metadata written to: \(filePath)")
    }

    /// Creates a latest symlink to the most recent results
    func createLatestSymlink(to directory: String) {
        let latestPath = "\(baseDirectory)/latest"
        let fileManager = FileManager.default

        // Remove existing symlink
        try? fileManager.removeItem(atPath: latestPath)

        // Create new symlink
        let targetPath = URL(fileURLWithPath: directory).lastPathComponent
        try? fileManager.createSymbolicLink(
            atPath: latestPath,
            withDestinationPath: targetPath
        )
    }
}
