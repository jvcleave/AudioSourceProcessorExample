import SwiftUI
import UniformTypeIdentifiers

private enum SourceMode: Equatable
{
    case live
    case audioFile
}

private struct AnalysisSummaryDisplayItem: Identifiable
{
    let id: String
    let title: String
    let value: Float
    let rangeText: String

    init(
        title: String,
        value: Float,
        rangeText: String
    )
    {
        id = title
        self.title = title
        self.value = value
        self.rangeText = rangeText
    }
}

private struct AdvancedAudioFeatureSummary
{
    let populatedFrameCount: Int
    let totalFrameCount: Int
    let maximumRMS: Float
    let maximumLoudness: Float
    let maximumSubBass: Float
    let maximumBass: Float
    let maximumLowMid: Float
    let maximumMid: Float
    let maximumHigh: Float
    let maximumSpectralFlux: Float
    let maximumSpectralCentroid: Float
    let maximumPeakHeldRMS: Float
    let maximumPeakHeldFlux: Float
    let maximumFastEnvelope: Float
    let maximumMediumEnvelope: Float
    let maximumSlowEnvelope: Float

    init(audioSource: AudioSource)
    {
        var populatedFrameCount = 0
        var maximumRMS: Float = 0
        var maximumLoudness: Float = 0
        var maximumSubBass: Float = 0
        var maximumBass: Float = 0
        var maximumLowMid: Float = 0
        var maximumMid: Float = 0
        var maximumHigh: Float = 0
        var maximumSpectralFlux: Float = 0
        var maximumSpectralCentroid: Float = 0
        var maximumPeakHeldRMS: Float = 0
        var maximumPeakHeldFlux: Float = 0
        var maximumFastEnvelope: Float = 0
        var maximumMediumEnvelope: Float = 0
        var maximumSlowEnvelope: Float = 0

        for audioFrame in audioSource.frames
        {
            let analysisFeatures = audioFrame.analysisFeatures
            if analysisFeatures.bandEnergies.subBass > 0 ||
                analysisFeatures.bandEnergies.bass > 0 ||
                analysisFeatures.bandEnergies.lowMid > 0 ||
                analysisFeatures.bandEnergies.mid > 0 ||
                analysisFeatures.bandEnergies.high > 0 ||
                analysisFeatures.spectralFlux > 0 ||
                analysisFeatures.spectralCentroid > 0
            {
                populatedFrameCount += 1
            }
            maximumRMS = max(maximumRMS, audioFrame.rmsNormalized)
            maximumLoudness = max(maximumLoudness, audioFrame.loudnessNormalized)
            maximumSubBass = max(
                maximumSubBass,
                analysisFeatures.bandEnergiesNormalized.subBass
            )
            maximumBass = max(
                maximumBass,
                analysisFeatures.bandEnergiesNormalized.bass
            )
            maximumLowMid = max(
                maximumLowMid,
                analysisFeatures.bandEnergiesNormalized.lowMid
            )
            maximumMid = max(
                maximumMid,
                analysisFeatures.bandEnergiesNormalized.mid
            )
            maximumHigh = max(
                maximumHigh,
                analysisFeatures.bandEnergiesNormalized.high
            )
            maximumSpectralFlux = max(
                maximumSpectralFlux,
                analysisFeatures.spectralFluxNormalized
            )
            maximumSpectralCentroid = max(
                maximumSpectralCentroid,
                analysisFeatures.spectralCentroidNormalized
            )
            maximumPeakHeldRMS = max(maximumPeakHeldRMS, analysisFeatures.peakHeldRMS)
            maximumPeakHeldFlux = max(maximumPeakHeldFlux, analysisFeatures.peakHeldFlux)
            maximumFastEnvelope = max(maximumFastEnvelope, analysisFeatures.fastEnvelope)
            maximumMediumEnvelope = max(
                maximumMediumEnvelope,
                analysisFeatures.mediumEnvelope
            )
            maximumSlowEnvelope = max(maximumSlowEnvelope, analysisFeatures.slowEnvelope)
        }

        self.populatedFrameCount = populatedFrameCount
        totalFrameCount = audioSource.frames.count
        self.maximumRMS = maximumRMS
        self.maximumLoudness = maximumLoudness
        self.maximumSubBass = maximumSubBass
        self.maximumBass = maximumBass
        self.maximumLowMid = maximumLowMid
        self.maximumMid = maximumMid
        self.maximumHigh = maximumHigh
        self.maximumSpectralFlux = maximumSpectralFlux
        self.maximumSpectralCentroid = maximumSpectralCentroid
        self.maximumPeakHeldRMS = maximumPeakHeldRMS
        self.maximumPeakHeldFlux = maximumPeakHeldFlux
        self.maximumFastEnvelope = maximumFastEnvelope
        self.maximumMediumEnvelope = maximumMediumEnvelope
        self.maximumSlowEnvelope = maximumSlowEnvelope
    }

    var displayItems: [AnalysisSummaryDisplayItem]
    {
        [
            AnalysisSummaryDisplayItem(
                title: "RMS",
                value: maximumRMS,
                rangeText: "0…1 normalized"
            ),
            AnalysisSummaryDisplayItem(
                title: "Loud",
                value: maximumLoudness,
                rangeText: "0…1 meter, -60…0 dB"
            ),
            AnalysisSummaryDisplayItem(
                title: "Sub",
                value: maximumSubBass,
                rangeText: "20…60 Hz, 0…1"
            ),
            AnalysisSummaryDisplayItem(
                title: "Bass",
                value: maximumBass,
                rangeText: "60…250 Hz, 0…1"
            ),
            AnalysisSummaryDisplayItem(
                title: "Low Mid",
                value: maximumLowMid,
                rangeText: "250…500 Hz, 0…1"
            ),
            AnalysisSummaryDisplayItem(
                title: "Mid",
                value: maximumMid,
                rangeText: "500…2000 Hz, 0…1"
            ),
            AnalysisSummaryDisplayItem(
                title: "High",
                value: maximumHigh,
                rangeText: "2000…20000 Hz, 0…1"
            ),
            AnalysisSummaryDisplayItem(
                title: "Flux",
                value: maximumSpectralFlux,
                rangeText: "0…1 normalized"
            ),
            AnalysisSummaryDisplayItem(
                title: "Centroid",
                value: maximumSpectralCentroid,
                rangeText: "0…Nyquist Hz, 0…1"
            ),
            AnalysisSummaryDisplayItem(
                title: "Peak RMS",
                value: maximumPeakHeldRMS,
                rangeText: "0…1 peak hold"
            ),
            AnalysisSummaryDisplayItem(
                title: "Peak Flux",
                value: maximumPeakHeldFlux,
                rangeText: "0…1 peak hold"
            ),
            AnalysisSummaryDisplayItem(
                title: "Fast Env",
                value: maximumFastEnvelope,
                rangeText: "0…1 envelope"
            ),
            AnalysisSummaryDisplayItem(
                title: "Med Env",
                value: maximumMediumEnvelope,
                rangeText: "0…1 envelope"
            ),
            AnalysisSummaryDisplayItem(
                title: "Slow Env",
                value: maximumSlowEnvelope,
                rangeText: "0…1 envelope"
            )
        ]
    }
}

struct ContentView: View
{
    @State private var sourceMode: SourceMode?
    @State private var isImporterPresented = false
    @State private var isProcessing = false
    @State private var selectedURL: URL?
    @State private var processedAudioURL: URL?
    @State private var audioSource: AudioSource?
    @State private var errorMessage: String?
    @State private var fpsText = "30"
    @State private var advancedAudioFeatureSummary: AdvancedAudioFeatureSummary?
    @State private var useConsolePlaybackRunner = false
    @State private var consolePlaybackRunner: AudioSourcePlaybackRunner?
    @State private var isConsolePlaybackRunning = false
    @State private var liveAudioViewModel = LiveAudioViewModel()

    private let processor = DefaultAudioSourceProcessor()

    var body: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 16)
            {
                Text("Audio Source Processor")
                    .font(.title2.weight(.semibold))

                HStack(spacing: 8)
                {
                    Text("FPS")
                        .foregroundStyle(.secondary)
                    TextField("30", text: $fpsText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                        .disabled(sourceMode != nil || isProcessing)
                }

                if let sourceMode
                {
                    switch sourceMode
                    {
                        case .live:
                            liveContent
                        case .audioFile:
                            audioFileContent
                    }
                }
                else
                {
                    sourceSelectionContent
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 620, minHeight: 460, alignment: .topLeading)
        .onDisappear
        {
            stopConsoleRunner()
            liveAudioViewModel.stop()
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        )
        { result in
            switch result
            {
                case .success(let urls):
                    if let url = urls.first
                    {
                        if let fps = parsedFPS
                        {
                            sourceMode = .audioFile
                            selectedURL = url
                            Task
                            {
                                await processFile(url, fps: fps)
                            }
                        }
                        else
                        {
                            errorMessage = "Enter a valid FPS value greater than 0."
                        }
                    }
                case .failure(let error):
                    errorMessage = error.localizedDescription
            }
        }
    }

    private var sourceSelectionContent: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            Text("Choose an analysis source.")
                .foregroundStyle(.secondary)

            HStack(spacing: 12)
            {
                Button("LIVE")
                {
                    startLiveAnalysis()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isProcessing)

                Button("AUDIO FILE")
                {
                    if parsedFPS == nil
                    {
                        errorMessage = "Enter a valid FPS value greater than 0."
                    }
                    else
                    {
                        errorMessage = nil
                        isImporterPresented = true
                    }
                }
                .controlSize(.large)
                .disabled(isProcessing)

                if isProcessing
                {
                    ProgressView()
                        .controlSize(.small)
                    Text("Starting…")
                        .foregroundStyle(.secondary)
                }
            }

            if let errorMessage
            {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.subheadline)
            }
        }
    }

    private var liveContent: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack
            {
                Text("Live Audio")
                    .font(.headline)
                Circle()
                    .fill(liveAudioViewModel.isRunning ? Color.green : Color.secondary)
                    .frame(width: 9, height: 9)
                Text(liveAudioViewModel.statusText)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Change Source")
                {
                    clearSelectedSource()
                }
            }

            GroupBox("Current Analysis")
            {
                VStack(alignment: .leading, spacing: 12)
                {
                    Text("Current Frame Data")
                        .font(.headline)

                    ForEach(liveAudioViewModel.analysisDisplayItems)
                    { displayItem in
                        analysisMeterRow(
                            title: displayItem.title,
                            value: displayItem.value,
                            valueText: displayItem.valueText,
                            rangeText: displayItem.rangeText
                        )
                    }

                    HStack(spacing: 10)
                    {
                        Circle()
                            .fill(liveAudioViewModel.currentFrame?.onset == nil ? Color.secondary.opacity(0.25) : Color.red)
                            .frame(width: 16, height: 16)
                        Text(liveAudioViewModel.currentFrame?.onset == nil ? "Waiting for onset" : "ONSET HIT")
                            .font(.headline)
                            .foregroundStyle(liveAudioViewModel.currentFrame?.onset == nil ? Color.secondary : Color.red)
                    }

                    HStack(spacing: 18)
                    {
                        Text(liveAudioViewModel.frameText)
                        Text("\(liveAudioViewModel.sampleRate) Hz")
                        Text("\(liveAudioViewModel.channelCount) channel\(liveAudioViewModel.channelCount == 1 ? "" : "s")")
                        Text(String(format: "%.1f FPS", liveAudioViewModel.analysisFPS))
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text("Live values use rolling normalization. The meters above expose the same analysis source values as the audio file path.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var audioFileContent: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            HStack
            {
                Text("Audio File")
                    .font(.headline)
                Spacer()
                Button("Change Source")
                {
                    clearSelectedSource()
                }
            }

            if let selectedURL
            {
                Text("Selected: \(selectedURL.lastPathComponent)")
                    .font(.subheadline)
            }

            if isProcessing
            {
                HStack(spacing: 10)
                {
                    ProgressView()
                        .controlSize(.small)
                    Text("Processing audio features…")
                        .foregroundStyle(.secondary)
                }
            }

            if let errorMessage
            {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.subheadline)
            }

            if let audioSource
            {
                summaryView(source: audioSource)
                advancedAnalysisSummaryView
                if let playbackURL = processedAudioURL ?? audioSource.audioFileURL
                {
                    Toggle(
                        "Use Console Playback Runner (prints to Xcode console)",
                        isOn: $useConsolePlaybackRunner
                    )
                    .onChange(of: useConsolePlaybackRunner)
                    { _, isEnabled in
                        if isEnabled == false
                        {
                            stopConsoleRunner()
                        }
                    }

                    if useConsolePlaybackRunner
                    {
                        consoleRunnerControls(source: audioSource)
                    }
                    else
                    {
                        AudioSourceVisualizerView(
                            audioSource: audioSource,
                            playbackURL: playbackURL
                        )
                    }
                }
            }
        }
    }

    private func analysisMeterRow(
        title: String,
        value: Double,
        valueText: String,
        rangeText: String
    ) -> some View
    {
        HStack(spacing: 10)
        {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: 105, alignment: .leading)
            ProgressView(value: min(max(value, 0), 1), total: 1)
                .progressViewStyle(.linear)
            Text(valueText)
                .monospacedDigit()
                .frame(width: 90, alignment: .trailing)
            Text(rangeText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 150, alignment: .leading)
        }
    }

    private var advancedAnalysisSummaryView: some View
    {
        GroupBox("Analysis Data Peaks")
        {
            if let advancedAudioFeatureSummary
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    summaryRow(
                        label: "Populated frames",
                        value: "\(advancedAudioFeatureSummary.populatedFrameCount) / \(advancedAudioFeatureSummary.totalFrameCount)"
                    )

                    ForEach(advancedAudioFeatureSummary.displayItems)
                    { displayItem in
                        analysisMeterRow(
                            title: displayItem.title,
                            value: Double(displayItem.value),
                            valueText: String(format: "%.3f", Double(displayItem.value)),
                            rangeText: displayItem.rangeText
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            else
            {
                Text("Process an audio file to populate AudioFrame.analysisFeatures.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func summaryView(source: AudioSource) -> some View
    {
        let onsetCount = source.frames.reduce(0)
        { count, audioFrame in
            count + (audioFrame.onset == nil ? 0 : 1)
        }

        return GroupBox("Audio Source Summary")
        {
            VStack(alignment: .leading, spacing: 8)
            {
                summaryRow(
                    label: "Source file",
                    value: selectedURL?.lastPathComponent ?? "Unknown"
                )
                summaryRow(
                    label: "Processed audio",
                    value: processedAudioURL?.lastPathComponent
                        ?? source.audioFileURL?.lastPathComponent
                        ?? "Unknown"
                )
                summaryRow(label: "Processor", value: "Default")
                summaryRow(label: "Duration", value: String(format: "%.2f s", Double(source.durationSeconds)))
                summaryRow(label: "Frames", value: "\(source.frames.count)")
                summaryRow(label: "Onsets", value: "\(onsetCount)")
                summaryRow(label: "FPS", value: String(format: "%.1f", Double(source.fps)))
                summaryRow(label: "Sample rate", value: "\(source.sampleRate) Hz")
                summaryRow(label: "Channels", value: "\(source.channelCount)")
                summaryRow(label: "Average BPM", value: String(format: "%.1f", Double(source.averageBPM)))
                summaryRow(label: "Average RMS", value: String(format: "%.4f", Double(source.averageRMS)))
                summaryRow(label: "Avg loudness", value: String(format: "%.2f dB", Double(source.averageLoudnessDB)))
                summaryRow(label: "Max loudness", value: String(format: "%.2f dB", Double(source.maxLoudnessDB)))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func summaryRow(
        label: String,
        value: String
    ) -> some View
    {
        HStack(alignment: .firstTextBaseline)
        {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 130, alignment: .leading)
            Text(value)
                .textSelection(.enabled)
        }
    }

    private func consoleRunnerControls(source: AudioSource) -> some View
    {
        GroupBox("Console Playback Runner")
        {
            VStack(alignment: .leading, spacing: 10)
            {
                HStack(spacing: 10)
                {
                    Button(isConsolePlaybackRunning ? "Restart Runner" : "Start Runner")
                    {
                        startConsoleRunner(source: source)
                    }
                    .disabled(isProcessing)

                    Button("Stop Runner")
                    {
                        stopConsoleRunner()
                    }
                    .disabled(isConsolePlaybackRunning == false)
                }

                Text("Playback output is printed to the Xcode console.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var parsedFPS: Double?
    {
        let normalizedFPS = fpsText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Double(normalizedFPS), value > 0
        {
            return value
        }
        return nil
    }

    private func startLiveAnalysis()
    {
        if let fps = parsedFPS
        {
            isProcessing = true
            errorMessage = nil
            Task
            {
                do
                {
                    try await liveAudioViewModel.start(fps: fps)
                    sourceMode = .live
                    isProcessing = false
                }
                catch
                {
                    liveAudioViewModel.stop()
                    errorMessage = error.localizedDescription
                    isProcessing = false
                }
            }
        }
        else
        {
            errorMessage = "Enter a valid FPS value greater than 0."
        }
    }

    private func processFile(_ url: URL, fps: Double) async
    {
        stopConsoleRunner()
        isProcessing = true
        errorMessage = nil
        audioSource = nil
        advancedAudioFeatureSummary = nil
        processedAudioURL = nil

        let hasSecurityScope = url.startAccessingSecurityScopedResource()
        defer
        {
            if hasSecurityScope
            {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do
        {
            let source = try await processor.processURL(url, fps: fps)
            processedAudioURL = url
            audioSource = source
            if let source
            {
                advancedAudioFeatureSummary = AdvancedAudioFeatureSummary(
                    audioSource: source
                )
            }
            if source == nil
            {
                errorMessage = "The file could not be processed."
            }
            isProcessing = false
        }
        catch
        {
            errorMessage = error.localizedDescription
            isProcessing = false
        }
    }

    private func clearSelectedSource()
    {
        stopConsoleRunner()
        liveAudioViewModel.stop()
        sourceMode = nil
        selectedURL = nil
        processedAudioURL = nil
        audioSource = nil
        advancedAudioFeatureSummary = nil
        errorMessage = nil
        isProcessing = false
        useConsolePlaybackRunner = false
    }

    private func startConsoleRunner(source: AudioSource)
    {
        do
        {
            let runner = AudioSourcePlaybackRunner(audioSource: source)
            runner.printsFrames = true
            runner.printsOnsets = true
            runner.printsSummary = true
            try runner.start()
            consolePlaybackRunner = runner
            isConsolePlaybackRunning = true
            errorMessage = nil
        }
        catch
        {
            errorMessage = error.localizedDescription
            stopConsoleRunner()
        }
    }

    private func stopConsoleRunner()
    {
        consolePlaybackRunner?.stop()
        consolePlaybackRunner = nil
        isConsolePlaybackRunning = false
    }
}

#Preview
{
    ContentView()
}
