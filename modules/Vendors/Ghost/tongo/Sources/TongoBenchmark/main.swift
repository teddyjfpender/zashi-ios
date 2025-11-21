import Foundation

/// Tongo SDK Benchmark Suite
/// Usage: swift run TongoBenchmark [--config <debug|release>]

func main() {
    print("""
    ╔═══════════════════════════════════════════════════════════╗
    ║         Tongo SDK Comprehensive Benchmark Suite          ║
    ╚═══════════════════════════════════════════════════════════╝
    """)

    // Parse command line arguments
    let args = CommandLine.arguments
    var buildConfig = "release"

    if args.count > 1 {
        if let configIndex = args.firstIndex(of: "--config"), configIndex + 1 < args.count {
            buildConfig = args[configIndex + 1]
        }
    }

    print("Build Configuration: \(buildConfig)")
    print("")

    if buildConfig != "release" {
        print("⚠️  WARNING: Running benchmarks in non-release mode!")
        print("   For accurate results, compile with: swift run -c release TongoBenchmark")
        print("")
    }

    // Run benchmarks
    let runner = BenchmarkRunner()

    do {
        let report = runner.runAllBenchmarks(buildConfig: buildConfig)
        try runner.saveResults(report)

        print("\n📈 Quick Summary:")
        print("   Total Suites: \(report.suites.count)")
        print("   Total Measurements: \(report.suites.reduce(0) { $0 + $1.measurements.count })")

        // Print slowest operations
        print("\n🐢 Slowest Operations (Top 5):")
        let allMeasurements = report.suites.flatMap { $0.measurements }
        let slowest = allMeasurements.sorted { $0.averageTimeSeconds > $1.averageTimeSeconds }.prefix(5)

        for (index, measurement) in slowest.enumerated() {
            let inputInfo = measurement.inputSize.map { " (size: \($0))" } ?? ""
            print("   \(index + 1). \(measurement.name)\(inputInfo): \(String(format: "%.4f", measurement.averageTimeSeconds))s")
        }

        // Print fastest operations
        print("\n⚡ Fastest Operations (Top 5):")
        let fastest = allMeasurements.sorted { $0.averageTimeSeconds < $1.averageTimeSeconds }.prefix(5)

        for (index, measurement) in fastest.enumerated() {
            let inputInfo = measurement.inputSize.map { " (size: \($0))" } ?? ""
            print("   \(index + 1). \(measurement.name)\(inputInfo): \(String(format: "%.6f", measurement.averageTimeSeconds))s")
        }

        print("\n" + "═" * 63)
        print("✨ Benchmark suite completed successfully!")
        print("   Results: benchmarks/results/latest/")
        print("═" * 63)

    } catch {
        print("\n❌ Error running benchmarks: \(error)")
        exit(1)
    }
}

// Run the benchmark suite
main()
