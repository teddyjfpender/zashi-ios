import Foundation

struct BenchmarkRunner {
    private let writer = ResultsWriter()

    func runAllBenchmarks(buildConfig: String = "release") -> BenchmarkReport {
        print("🚀 Starting Tongo SDK Benchmark Suite")
        print("=" * 60)

        let startTime = Date()

        // Collect all benchmark suites
        var suites: [BenchmarkSuite] = []

        // Low-level operations
        suites.append(OperationBenchmarks.runFieldArithmeticBenchmarks())
        suites.append(OperationBenchmarks.runPointOperationsBenchmarks())
        suites.append(OperationBenchmarks.runHashingBenchmarks())
        suites.append(OperationBenchmarks.runCipherBalanceBenchmarks())

        // Range proofs (critical bottleneck)
        suites.append(ProverBenchmarks.runRangeProofBenchmarks())

        // All provers
        suites.append(ProverBenchmarks.runFundProverBenchmarks())
        suites.append(ProverBenchmarks.runAuditProverBenchmarks())
        suites.append(ProverBenchmarks.runRolloverProverBenchmarks())
        suites.append(ProverBenchmarks.runWithdrawProverBenchmarks())
        suites.append(ProverBenchmarks.runRagequitProverBenchmarks())
        suites.append(ProverBenchmarks.runTransferProverBenchmarks())

        let endTime = Date()
        let totalTime = endTime.timeIntervalSince(startTime)

        print("\n" + "=" * 60)
        print("✅ Benchmark suite completed in \(String(format: "%.2f", totalTime))s")

        // Create report
        let formatter = ISO8601DateFormatter()
        let report = BenchmarkReport(
            timestamp: formatter.string(from: startTime),
            platform: getPlatform(),
            swiftVersion: getSwiftVersion(),
            buildConfiguration: buildConfig,
            suites: suites
        )

        return report
    }

    func saveResults(_ report: BenchmarkReport) throws {
        print("\n💾 Saving benchmark results...")

        // Create timestamped directory
        let runDir = try writer.createRunDirectory()

        // Write JSON report
        try writer.writeReport(report, to: runDir)

        // Write markdown summary
        try writer.writeSummary(report, to: runDir)

        // Write metadata
        let metadata: [String: Any] = [
            "totalSuites": report.suites.count,
            "totalMeasurements": report.suites.reduce(0) { $0 + $1.measurements.count },
            "platform": report.platform,
            "swiftVersion": report.swiftVersion,
            "buildConfiguration": report.buildConfiguration
        ]
        try writer.writeMetadata(metadata, to: runDir)

        // Create latest symlink
        writer.createLatestSymlink(to: runDir)

        print("\n🎉 All results saved to: \(runDir)")
    }

    // MARK: - System Info

    private func getPlatform() -> String {
        #if os(macOS)
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        #elseif os(iOS)
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "iOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        #elseif os(Linux)
        return "Linux"
        #else
        return "Unknown"
        #endif
    }

    private func getSwiftVersion() -> String {
        #if swift(>=5.9)
        return "5.9+"
        #elseif swift(>=5.8)
        return "5.8"
        #elseif swift(>=5.7)
        return "5.7"
        #else
        return "5.x"
        #endif
    }
}

// MARK: - String Extension

extension String {
    static func *(lhs: String, rhs: Int) -> String {
        return String(repeating: lhs, count: rhs)
    }
}
