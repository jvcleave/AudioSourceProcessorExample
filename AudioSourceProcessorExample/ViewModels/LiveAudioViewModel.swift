import AVFoundation
import Observation

struct LiveAnalysisDisplayItem: Identifiable
{
    let id: String
    let title: String
    let value: Double
    let valueText: String
    let rangeText: String

    init(
        title: String,
        value: Double,
        valueText: String,
        rangeText: String
    )
    {
        id = title
        self.title = title
        self.value = value
        self.valueText = valueText
        self.rangeText = rangeText
    }
}

@MainActor
@Observable
final class LiveAudioViewModel
{
    enum State: Equatable
    {
        case stopped
        case starting
        case running
    }

    @ObservationIgnored private let analyzer = LiveAudioAnalyzer()
    @ObservationIgnored private var startRequestID: UUID?

    var state: State = .stopped
    var currentFrame: AudioFrame?
    var sampleRate: Int = 0
    var channelCount: AVAudioChannelCount = 0
    var analysisFPS: Double = 30

    deinit
    {
        analyzer.stop()
    }

    var isRunning: Bool
    {
        state == .running
    }

    var statusText: String
    {
        switch state
        {
            case .stopped:
                return "Stopped"
            case .starting:
                return "Starting"
            case .running:
                return "Listening"
        }
    }

    var rmsValue: Double
    {
        Double(currentFrame?.rmsNormalized ?? 0)
    }

    var loudnessValue: Double
    {
        Double(currentFrame?.loudnessNormalized ?? 0)
    }

    var analysisDisplayItems: [LiveAnalysisDisplayItem]
    {
        let analysisFeatures = currentFrame?.analysisFeatures
        let bandEnergies = analysisFeatures?.bandEnergiesNormalized ?? AudioBandEnergies()

        return [
            LiveAnalysisDisplayItem(
                title: "RMS",
                value: rmsValue,
                valueText: String(format: "%.3f", rmsValue),
                rangeText: "0…1 normalized"
            ),
            LiveAnalysisDisplayItem(
                title: "Loud",
                value: loudnessValue,
                valueText: loudnessText,
                rangeText: "0…1 meter, -60…0 dB"
            ),
            LiveAnalysisDisplayItem(
                title: "Sub",
                value: Double(bandEnergies.subBass),
                valueText: String(format: "%.3f", Double(bandEnergies.subBass)),
                rangeText: "20…60 Hz, 0…1"
            ),
            LiveAnalysisDisplayItem(
                title: "Bass",
                value: Double(bandEnergies.bass),
                valueText: String(format: "%.3f", Double(bandEnergies.bass)),
                rangeText: "60…250 Hz, 0…1"
            ),
            LiveAnalysisDisplayItem(
                title: "Low Mid",
                value: Double(bandEnergies.lowMid),
                valueText: String(format: "%.3f", Double(bandEnergies.lowMid)),
                rangeText: "250…500 Hz, 0…1"
            ),
            LiveAnalysisDisplayItem(
                title: "Mid",
                value: Double(bandEnergies.mid),
                valueText: String(format: "%.3f", Double(bandEnergies.mid)),
                rangeText: "500…2000 Hz, 0…1"
            ),
            LiveAnalysisDisplayItem(
                title: "High",
                value: Double(bandEnergies.high),
                valueText: String(format: "%.3f", Double(bandEnergies.high)),
                rangeText: "2000…20000 Hz, 0…1"
            ),
            LiveAnalysisDisplayItem(
                title: "Flux",
                value: Double(analysisFeatures?.spectralFluxNormalized ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.spectralFluxNormalized ?? 0)),
                rangeText: "0…1 normalized"
            ),
            LiveAnalysisDisplayItem(
                title: "Centroid",
                value: Double(analysisFeatures?.spectralCentroidNormalized ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.spectralCentroidNormalized ?? 0)),
                rangeText: "0…Nyquist Hz, 0…1"
            ),
            LiveAnalysisDisplayItem(
                title: "Peak RMS",
                value: Double(analysisFeatures?.peakHeldRMS ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.peakHeldRMS ?? 0)),
                rangeText: "0…1 peak hold"
            ),
            LiveAnalysisDisplayItem(
                title: "Peak Flux",
                value: Double(analysisFeatures?.peakHeldFlux ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.peakHeldFlux ?? 0)),
                rangeText: "0…1 peak hold"
            ),
            LiveAnalysisDisplayItem(
                title: "Fast Env",
                value: Double(analysisFeatures?.fastEnvelope ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.fastEnvelope ?? 0)),
                rangeText: "0…1 envelope"
            ),
            LiveAnalysisDisplayItem(
                title: "Med Env",
                value: Double(analysisFeatures?.mediumEnvelope ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.mediumEnvelope ?? 0)),
                rangeText: "0…1 envelope"
            ),
            LiveAnalysisDisplayItem(
                title: "Slow Env",
                value: Double(analysisFeatures?.slowEnvelope ?? 0),
                valueText: String(format: "%.3f", Double(analysisFeatures?.slowEnvelope ?? 0)),
                rangeText: "0…1 envelope"
            )
        ]
    }

    var loudnessText: String
    {
        String(format: "%.1f dB", Double(currentFrame?.loudnessDB ?? -140.0))
    }

    var frameText: String
    {
        if let currentFrame
        {
            return "Frame \(currentFrame.index) at \(String(format: "%.2f", Double(currentFrame.time))) s"
        }
        return "Waiting for audio"
    }

    func start(fps: Double) async throws
    {
        stop()
        let requestID = UUID()
        startRequestID = requestID
        analysisFPS = fps
        state = .starting

        do
        {
            try await analyzer.start(fps: fps)
            { [weak self] snapshot in
                Task
                { @MainActor [weak self] in
                    self?.applySnapshot(snapshot)
                }
            }
            if startRequestID == requestID
            {
                state = .running
            }
            else
            {
                analyzer.stop()
            }
        }
        catch
        {
            if startRequestID == requestID
            {
                startRequestID = nil
                state = .stopped
            }
            throw error
        }
    }

    func stop()
    {
        startRequestID = nil
        analyzer.stop()
        currentFrame = nil
        sampleRate = 0
        channelCount = 0
        state = .stopped
    }

    private func applySnapshot(_ snapshot: LiveAudioAnalysisSnapshot)
    {
        if state == .stopped
        {
            return
        }

        let audioFrame = AudioFrame()
        audioFrame.index = snapshot.index
        audioFrame.samples = snapshot.samples
        audioFrame.playbackSamples = snapshot.samples
        audioFrame.rms = snapshot.rms
        audioFrame.rmsNormalized = snapshot.rmsNormalized
        audioFrame.loudnessDB = snapshot.loudnessDB
        audioFrame.loudnessNormalized = snapshot.loudnessNormalized
        audioFrame.relativeLoudnessNormalized = snapshot.relativeLoudnessNormalized
        audioFrame.analysisFeatures = snapshot.analysisFeatures
        audioFrame.time = snapshot.time

        if let onsetSnapshot = snapshot.onset
        {
            let onset = AudioOnset()
            onset.time = onsetSnapshot.time
            onset.dbValue = onsetSnapshot.loudnessDB
            onset.linearValue = onsetSnapshot.rms
            onset.levelDetection = onsetSnapshot.descriptor
            onset.frameNum = snapshot.index
            onset.descriptor = onsetSnapshot.descriptor
            onset.thresholded_descriptor = onsetSnapshot.threshold
            onset.descriptorNormalized = onsetSnapshot.descriptorNormalized
            onset.loudnessNormalized = onsetSnapshot.loudnessNormalized
            onset.rms = onsetSnapshot.rms
            audioFrame.onset = onset
            audioFrame.onsets = [onset]
        }

        currentFrame = audioFrame
        sampleRate = snapshot.sampleRate
        channelCount = snapshot.channelCount
        analysisFPS = snapshot.analysisFPS
    }
}
