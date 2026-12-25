import SwiftUI
import ThalloEngine

enum Method: String, CaseIterable { case canvas = "Canvas", coreGraphics = "CoreGraph", sprites = "SpriteKit" }

struct Job: Identifiable {
    let id: Int
    let name: String
    let method: Method
    let sketch: Sketch
    let look: Look
    let isStill: Bool
}

/// Plays finished, moving pieces with every method and notes what each one managed. The engine runs live, as it would in the app.
///
/// Launch with `-auto` to start by itself, or `-still <method 0-2> <piece>` to hold one picture.
@Observable final class SpeedTest {
    private struct Result { let name: String, method: Method, framesPerSecond, slowest, processor, engine: Double }

    static let design = try! Design(json: file("design"))
    static let starters = try! Starters(json: file("starters")).starters
    /// Three long loops, about as much as anyone draws before it turns to mush.
    private static let busy: [[ThalloEngine.Point]] = (0 ..< 3).map { j in
        (0 ..< 60).map { i in
            let t = Double(i) / 59, a = t * 9 + Double(j) * 2.1, r = 0.18 + 0.1 * Double(j) + 0.12 * sin(t * 17 + Double(j))
            return [0.1 * Double(j) + r * cos(a), -0.35 + r * sin(a)]
        }
    }
    static let cases: [(name: String, strokes: [[ThalloEngine.Point]], look: Look)] = {
        func look(_ style: Style, _ change: (inout Look) -> Void = { _ in }) -> Look {
            var look = design.defaults
            (look.style, look.rainbow) = (style, .full)
            change(&look)
            return look
        }
        let plain = design.styles.map { (name: "\($0)", strokes: starters[0], look: look($0)) }
        return plain + [
            ("bloom, filled", starters[0], look(.bloom) { $0.pen = .fill }),
            ("kaleido, distance", starters[0], look(.kaleido) { $0.pen = .fill; $0.colorBy = .distance }),
            ("bloom, busy", busy, look(.bloom) { $0.copies = 12; $0.pen = .bold; $0.size = 0 }),
            ("shrink, busy", busy, look(.shrink) { $0.copies = 4; $0.size = 0.5 }),
            ("disk, busy", busy, look(.disk) { $0.size = 1 }),
            ("edges, busy", busy, look(.edges) { $0.copies = 6; $0.size = 0.75 }),
        ]
    }()
    private static func file(_ name: String) throws -> Data { try Data(contentsOf: Bundle.main.url(forResource: name, withExtension: "json")!) }

    private(set) var job: Job?
    private(set) var report = ""
    @ObservationIgnored var size = CGSize.zero
    @ObservationIgnored var isAwake = true { didSet { if isAwake != oldValue { restart() } } }
    @ObservationIgnored private var jobs: [Job] = []
    @ObservationIgnored private var results: [Result] = []
    @ObservationIgnored private var engine = Engine(design: design)
    @ObservationIgnored private var ticks: [Double] = []
    @ObservationIgnored private var engineTime = 0.0
    @ObservationIgnored private var processorStart = 0.0
    @ObservationIgnored private var frame = 0
    @ObservationIgnored private var began = 0.0
    @ObservationIgnored private var heatBefore = ""
    @ObservationIgnored private var nextID = 0
    @ObservationIgnored private var slowestSetup = 0.0
    private let warmUp = 0.8, length = 3.0

    init() {
        let words = CommandLine.arguments
        if let i = words.firstIndex(of: "-still"), let method = Int(words[i + 1]), let piece = Int(words[i + 2]) {
            job = make(piece, Method.allCases[method], isStill: true)
        } else if words.contains("-auto") { start() }
    }

    private func make(_ piece: Int, _ method: Method, isStill: Bool = false) -> Job {
        nextID += 1
        let c = Self.cases[piece]
        return Job(id: nextID, name: c.name, method: method, sketch: Sketch(c.strokes)!, look: c.look, isStill: isStill)
    }

    func start() {
        (results, report, heatBefore) = ([], "", heat)
        jobs = Self.cases.indices.flatMap { piece in Method.allCases.map { make(piece, $0) } }
        job = jobs.first
        restart()
    }

    private func restart() { (ticks, frame, began, engineTime) = ([], 0, 0, 0) }

    /// The next picture to draw. Called once for every frame that a method really draws.
    func picture(_ job: Job, bendsLines: Bool) -> ThalloEngine.Scene {
        let now = ProcessInfo.processInfo.systemUptime
        if job.id == self.job?.id, !job.isStill { count(job, now) }
        let motion = job.isStill ? 0.4 : 0.001 + Double(frame) / 60 * Self.design.timing.roundsPerSecond
        let scene = engine.scene(job.sketch, job.look, growth: 1e6, motion: motion, width: size.width, height: size.height, bendsLines: bendsLines)
        engineTime += ProcessInfo.processInfo.systemUptime - now
        return scene
    }

    /// SpriteKit measures each new drawing once, before it can show it.
    func measured(_ seconds: Double) { slowestSetup = max(slowestSetup, seconds) }

    private func count(_ job: Job, _ now: Double) {
        guard isAwake else { return }
        frame += 1
        if began == 0 { began = now }
        guard now - began > warmUp else { return }
        if ticks.isEmpty { (engineTime, processorStart) = (0, processorTime()) }
        ticks.append(now)
        guard now - ticks[0] > length, ticks.count > 1 else { return }
        let gaps = zip(ticks.dropFirst(), ticks).map { ($0 - $1) * 1000 }.sorted(), frames = Double(gaps.count)
        results.append(Result(name: job.name, method: job.method, framesPerSecond: frames / (now - ticks[0]), slowest: gaps[min(gaps.count - 1, Int(frames * 0.95))],
                              processor: (processorTime() - processorStart) / frames * 1000, engine: engineTime / frames * 1000))
        print("\(job.name), \(job.method.rawValue): \(Int(results[results.count - 1].framesPerSecond)) fps")
        restart()
        jobs.removeFirst()
        Task { self.restart(); self.job = self.jobs.first; if self.jobs.isEmpty { self.finish() } } // not while a picture is being drawn
    }

    private func finish() {
        var lines = ["\(model), watchOS \(ProcessInfo.processInfo.operatingSystemVersion.majorVersion), \(Int(size.width))x\(Int(size.height))", "heat \(heatBefore) to \(heat)\(ProcessInfo.processInfo.isLowPowerModeEnabled ? ", LOW POWER" : "")", "fps, slow, cpu, engine"]
        for c in Self.cases {
            lines.append("\n" + c.name)
            for r in results where r.name == c.name {
                let mark = r.framesPerSecond >= 58 ? "✓" : r.framesPerSecond >= 29 ? "~" : "✗"
                lines.append(mark + r.method.rawValue.padding(toLength: 10, withPad: " ", startingAt: 0) + String(format: "%3.0f %4.0f %5.1f %4.1f", r.framesPerSecond, r.slowest, r.processor, r.engine))
            }
        }
        lines.append("\nSpriteKit setup, at most \(Int(slowestSetup * 1000)) ms for a drawing")
        report = lines.joined(separator: "\n")
        print("RESULTS READY\n" + report)
        try? Data(report.utf8).write(to: URL.documentsDirectory.appending(path: "results.txt"))
    }

    private var heat: String { ["normal", "warm", "hot", "critical"][ProcessInfo.processInfo.thermalState.rawValue] }
    private var model: String {
        var info = utsname(); uname(&info)
        return withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    /// Processor time used by the whole app so far, on every core.
    private func processorTime() -> Double {
        var use = rusage(); getrusage(RUSAGE_SELF, &use)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
        return seconds(use.ru_utime) + seconds(use.ru_stime)
    }
}
