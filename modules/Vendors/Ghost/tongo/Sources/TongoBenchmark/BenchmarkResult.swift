import Foundation

/// Represents a single benchmark measurement
struct BenchmarkMeasurement: Codable {
    let name: String
    let inputSize: Int?
    let iterations: Int
    let totalTimeSeconds: Double
    let averageTimeSeconds: Double
    let minTimeSeconds: Double
    let maxTimeSeconds: Double
    let standardDeviation: Double
    let metadata: [String: String]

    init(
        name: String,
        inputSize: Int? = nil,
        iterations: Int,
        totalTimeSeconds: Double,
        averageTimeSeconds: Double,
        minTimeSeconds: Double,
        maxTimeSeconds: Double,
        standardDeviation: Double,
        metadata: [String: String] = [:]
    ) {
        self.name = name
        self.inputSize = inputSize
        self.iterations = iterations
        self.totalTimeSeconds = totalTimeSeconds
        self.averageTimeSeconds = averageTimeSeconds
        self.minTimeSeconds = minTimeSeconds
        self.maxTimeSeconds = maxTimeSeconds
        self.standardDeviation = standardDeviation
        self.metadata = metadata
    }
}

/// Collection of benchmark measurements for a specific category
struct BenchmarkSuite: Codable {
    let name: String
    let description: String
    let measurements: [BenchmarkMeasurement]

    init(name: String, description: String, measurements: [BenchmarkMeasurement]) {
        self.name = name
        self.description = description
        self.measurements = measurements
    }
}

/// Complete benchmark run results
struct BenchmarkReport: Codable {
    let timestamp: String
    let platform: String
    let swiftVersion: String
    let buildConfiguration: String
    let suites: [BenchmarkSuite]

    init(
        timestamp: String,
        platform: String,
        swiftVersion: String,
        buildConfiguration: String,
        suites: [BenchmarkSuite]
    ) {
        self.timestamp = timestamp
        self.platform = platform
        self.swiftVersion = swiftVersion
        self.buildConfiguration = buildConfiguration
        self.suites = suites
    }

    /// Convert to JSON string
    func toJSON() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(self)
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Helper for timing operations
struct BenchmarkTimer {
    private var startTime: CFAbsoluteTime = 0

    mutating func start() {
        startTime = CFAbsoluteTimeGetCurrent()
    }

    func elapsed() -> Double {
        return CFAbsoluteTimeGetCurrent() - startTime
    }
}

/// Runs a benchmark multiple times and collects statistics
func runBenchmark(
    name: String,
    inputSize: Int? = nil,
    iterations: Int = 10,
    warmupIterations: Int = 2,
    metadata: [String: String] = [:],
    operation: () throws -> Void
) rethrows -> BenchmarkMeasurement {
    var timer = BenchmarkTimer()
    var times: [Double] = []

    // Warmup
    for _ in 0..<warmupIterations {
        try operation()
    }

    // Actual measurements
    for _ in 0..<iterations {
        timer.start()
        try operation()
        times.append(timer.elapsed())
    }

    let total = times.reduce(0, +)
    let average = total / Double(iterations)
    let min = times.min() ?? 0
    let max = times.max() ?? 0

    // Calculate standard deviation
    let variance = times.map { pow($0 - average, 2) }.reduce(0, +) / Double(iterations)
    let stdDev = sqrt(variance)

    return BenchmarkMeasurement(
        name: name,
        inputSize: inputSize,
        iterations: iterations,
        totalTimeSeconds: total,
        averageTimeSeconds: average,
        minTimeSeconds: min,
        maxTimeSeconds: max,
        standardDeviation: stdDev,
        metadata: metadata
    )
}
