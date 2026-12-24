import UIKit

struct Result: Codable {
    let set, scene, method: String
    let framesPerSecond, missedPercent, worstGap, processorTime: Double
    let chipTime: Double?
    var passed: Bool { framesPerSecond >= 59 && missedPercent < 2 }
}
private struct Report: Codable { let phone, system, screen, heatBefore, heatAfter: String; let lowPower: Bool; let results: [Result] }

/// Plays every scene with every method at 60 frames a second and notes what it managed.
///
/// Launch with `-auto` to start by itself, or `-still <method 0-2> <scene>` to hold one picture for a screenshot.
final class TestController: UIViewController {
    private let file = try! SceneFile()
    private let methods: [any Renderer.Type] = [CoreGraphicsRenderer.self, CanvasRenderer.self, MetalRenderer.self]
    private let text = UITextView(), button = UIButton(configuration: .borderedProminent())
    private var stage: (any Renderer)?, link: CADisplayLink?
    private var jobs: [(scene: TestScene, method: any Renderer.Type)] = [], results: [Result] = []
    private var ticks: [CFTimeInterval] = [], frame = 0, warmUp = 0, processorStart = 0.0, heatBefore = ""
    private let testFrames = 180, warmFrames = 45

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        text.isEditable = false; text.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        text.text = "Thallo drawing speed test\n\nThis plays \(file.scenes.count) scenes three ways and takes about three minutes.\nTurn Low Power Mode off and leave the phone alone until it finishes."
        button.setTitle("Start", for: .normal); button.addAction(UIAction { [weak self] _ in self?.start() }, for: .touchUpInside)
        for v in [text, button] { v.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(v) }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([text.topAnchor.constraint(equalTo: safe.topAnchor, constant: 60), text.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
                                     text.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12), text.bottomAnchor.constraint(equalTo: button.topAnchor, constant: -12),
                                     button.centerXAnchor.constraint(equalTo: safe.centerXAnchor), button.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -40)])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let arguments = CommandLine.arguments
        if let i = arguments.firstIndex(of: "-still"), let method = Int(arguments[i + 1]), let scene = Int(arguments[i + 2]) {
            set(methods[method], file.scenes[scene]); stage?.show(0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.stage?.show(1) }
        } else if arguments.contains("-auto") { start() }
    }

    private func start() {
        guard jobs.isEmpty else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        button.isHidden = true; text.isHidden = true; results = []; heatBefore = heat
        jobs = file.scenes.flatMap { scene in methods.map { (scene, $0) } }
        next()
    }

    private func set(_ method: any Renderer.Type, _ scene: TestScene) {
        stage?.removeFromSuperview()
        let made = method.init(frame: view.bounds)
        made.load(scene, from: file)
        view.addSubview(made); made.layoutIfNeeded(); stage = made
    }

    private func next() {
        link?.invalidate(); link = nil
        guard let job = jobs.first else { return finish() }
        set(job.method, job.scene)
        ticks = []; frame = 0; warmUp = warmFrames
        let made = CADisplayLink(target: self, selector: #selector(tick))
        made.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        made.add(to: .main, forMode: .common); link = made
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard let job = jobs.first, let stage else { return }
        let count = job.scene.frames.count, step = frame % (2 * count - 2)
        frame += 1
        stage.show(step < count ? step : 2 * count - 2 - step)
        if warmUp > 0 { // slow methods warm up for less, so a bad case does not hold up the test
            warmUp -= 1
            if warmUp == 0 || (frame > 2 && link.timestamp - (ticks.first ?? link.timestamp) > 1) { warmUp = 0; ticks = []; processorStart = processorTime() } else if ticks.isEmpty { ticks = [link.timestamp] }
            return
        }
        ticks.append(link.timestamp)
        let time = link.timestamp - ticks[0]
        guard ticks.count > testFrames || (time > 3.5 && ticks.count > 2) else { return }
        let gaps = zip(ticks.dropFirst(), ticks).map { ($0 - $1) * 1000 }.sorted(), frames = Double(gaps.count), chip = stage.chipTimes.suffix(gaps.count).sorted()
        results.append(Result(set: job.scene.set, scene: job.scene.name, method: job.method.title, framesPerSecond: frames / time, missedPercent: max(0, 100 * (1 - frames / (time * 60).rounded())),
                              worstGap: gaps[Int(frames * 0.99)], processorTime: (processorTime() - processorStart) / frames * 1000, chipTime: chip.isEmpty ? nil : chip[Int(Double(chip.count) * 0.95)] * 1000))
        print("\(results.count) of \(file.scenes.count * methods.count) done")
        jobs.removeFirst()
        next()
    }

    private func finish() {
        stage?.removeFromSuperview(); stage = nil
        UIApplication.shared.isIdleTimerDisabled = false
        let native = view.window?.screen.nativeBounds.size ?? .zero, device = UIDevice.current
        let report = Report(phone: model, system: device.systemName + " " + device.systemVersion, screen: "\(Int(native.width)) x \(Int(native.height))", heatBefore: heatBefore, heatAfter: heat, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, results: results)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(report), let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first { try? data.write(to: folder.appendingPathComponent("results.json")) }
        var lines = ["\(report.phone), \(report.system), \(report.screen)", "Heat \(report.heatBefore) to \(report.heatAfter)\(report.lowPower ? ", LOW POWER MODE ON" : "")"]
        for scene in file.scenes {
            lines.append("\n\(scene.name)")
            for r in results where r.scene == scene.name {
                lines.append("\(r.passed ? "✓" : "✗") \(r.method.padding(toLength: 15, withPad: " ", startingAt: 0))\(String(format: "%5.1f fps  cpu %5.1f", r.framesPerSecond, r.processorTime))\(r.chipTime.map { String(format: "  gpu %4.1f", $0) } ?? "") ms")
            }
        }
        text.text = lines.joined(separator: "\n"); print("RESULTS READY\n" + text.text)
        text.isHidden = false; button.isHidden = false; button.setTitle("Run again", for: .normal)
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
