import Accelerate
@preconcurrency import AVFoundation
import Foundation

struct LiveAudioOnsetSnapshot: Sendable
{
    let time: Float
    let loudnessDB: Float
    let rms: Float
    let descriptor: Float
    let threshold: Float
    let descriptorNormalized: Float
    let loudnessNormalized: Float
}

struct LiveAudioAnalysisSnapshot: Sendable
{
    let index: Int
    let time: Float
    let samples: [Float]
    let rms: Float
    let rmsNormalized: Float
    let loudnessDB: Float
    let loudnessNormalized: Float
    let relativeLoudnessNormalized: Float
    let onset: LiveAudioOnsetSnapshot?
    let analysisFeatures: AudioAnalysisFeatures
    let sampleRate: Int
    let channelCount: AVAudioChannelCount
    let analysisFPS: Double
}

nonisolated final class LiveAudioAnalyzer: @unchecked Sendable
{
    private let engine = AVAudioEngine()
    private let analysisQueue = DispatchQueue(
        label: "AudioSourceProcessorExample.LiveAudioAnalyzer",
        qos: .userInteractive
    )
    private var frameAnalyzer: AdvancedAudioFrameAnalyzer?
    private var pendingMonoSamples: [Float] = []
    private var fluxHistory: [Float] = []
    private var rollingRMSValues: [Float] = []
    private var rollingLoudnessDBValues: [Float] = []
    private var rollingBandEnergies: [AudioBandEnergies] = []
    private var rollingSpectralFluxValues: [Float] = []
    private var frameIndex = 0
    private var lastOnsetFrameIndex: Int?
    private var cumulativeSampleCount: Double = 0
    private var peakHeldRMS: Float = 0
    private var peakHeldFlux: Float = 0
    private var fastEnvelope: Float = 0
    private var mediumEnvelope: Float = 0
    private var slowEnvelope: Float = 0
    private var hasInputTap = false
    private var isRunning = false
    private var analysisFPS: Double = 30
    private var snapshotHandler: (@Sendable (LiveAudioAnalysisSnapshot) -> Void)?

    func start(
        fps: Double,
        snapshotHandler: @escaping @Sendable (LiveAudioAnalysisSnapshot) -> Void
    ) async throws
    {
        if fps <= 0
        {
            throw NSError(
                domain: "LiveAudioAnalyzer",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Analysis FPS must be greater than zero."]
            )
        }

        let authorizationStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        let hasAudioAccess: Bool
        switch authorizationStatus
        {
            case .authorized:
                hasAudioAccess = true
            case .notDetermined:
                hasAudioAccess = await AVCaptureDevice.requestAccess(for: .audio)
            case .denied, .restricted:
                hasAudioAccess = false
            @unknown default:
                hasAudioAccess = false
        }
        if hasAudioAccess == false
        {
            throw NSError(
                domain: "LiveAudioAnalyzer",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Microphone access was denied."]
            )
        }

        try await withCheckedThrowingContinuation
        { (continuation: CheckedContinuation<Void, Error>) in
            analysisQueue.async
            { [weak self] in
                if let self
                {
                    self.stopAnalysis()
                    if let frameAnalyzer = AdvancedAudioFrameAnalyzer()
                    {
                        self.frameAnalyzer = frameAnalyzer
                    }
                    else
                    {
                        continuation.resume(
                            throwing: NSError(
                                domain: "LiveAudioAnalyzer",
                                code: 3,
                                userInfo: [NSLocalizedDescriptionKey: "The FFT analyzer could not be created."]
                            )
                        )
                        return
                    }

                    let inputNode = self.engine.inputNode
                    let inputFormat = inputNode.inputFormat(forBus: 0)
                    if inputFormat.sampleRate <= 0 || inputFormat.channelCount == 0
                    {
                        self.stopAnalysis()
                        continuation.resume(
                            throwing: NSError(
                                domain: "LiveAudioAnalyzer",
                                code: 4,
                                userInfo: [NSLocalizedDescriptionKey: "The default audio input is unavailable."]
                            )
                        )
                        return
                    }

                    self.analysisFPS = fps
                    self.snapshotHandler = snapshotHandler
                    inputNode.installTap(
                        onBus: 0,
                        bufferSize: 1024,
                        format: inputFormat
                    )
                    { [weak self] buffer, _ in
                        if let self,
                           let channelData = buffer.floatChannelData
                        {
                            let frameLength = Int(buffer.frameLength)
                            let inputChannelCount = Int(buffer.format.channelCount)
                            var monoSamples = [Float](repeating: 0, count: frameLength)

                            if inputChannelCount == 1
                            {
                                for sampleIndex in 0 ..< frameLength
                                {
                                    monoSamples[sampleIndex] = channelData[0][sampleIndex]
                                }
                            }
                            else
                            {
                                for sampleIndex in 0 ..< frameLength
                                {
                                    var sampleSum: Float = 0
                                    for channelIndex in 0 ..< inputChannelCount
                                    {
                                        sampleSum += channelData[channelIndex][sampleIndex]
                                    }
                                    monoSamples[sampleIndex] = sampleSum / Float(inputChannelCount)
                                }
                            }

                            let inputSampleRate = buffer.format.sampleRate
                            let channelCount = buffer.format.channelCount
                            self.analysisQueue.async
                            { [weak self] in
                                self?.consumeMonoSamples(
                                    monoSamples,
                                    sampleRate: inputSampleRate,
                                    channelCount: channelCount
                                )
                            }
                        }
                    }
                    self.hasInputTap = true

                    self.engine.prepare()
                    do
                    {
                        try self.engine.start()
                        self.isRunning = true
                        continuation.resume()
                    }
                    catch
                    {
                        self.stopAnalysis()
                        continuation.resume(throwing: error)
                    }
                }
                else
                {
                    continuation.resume(
                        throwing: NSError(
                            domain: "LiveAudioAnalyzer",
                            code: 5,
                            userInfo: [NSLocalizedDescriptionKey: "The live analyzer was released before startup completed."]
                        )
                    )
                }
            }
        }
    }

    func stop()
    {
        analysisQueue.sync
        {
            stopAnalysis()
        }
    }

    private func stopAnalysis()
    {
        isRunning = false
        snapshotHandler = nil
        if hasInputTap
        {
            engine.inputNode.removeTap(onBus: 0)
            hasInputTap = false
        }
        if engine.isRunning
        {
            engine.stop()
        }
        frameAnalyzer = nil
        pendingMonoSamples.removeAll(keepingCapacity: false)
        fluxHistory.removeAll(keepingCapacity: false)
        rollingRMSValues.removeAll(keepingCapacity: false)
        rollingLoudnessDBValues.removeAll(keepingCapacity: false)
        rollingBandEnergies.removeAll(keepingCapacity: false)
        rollingSpectralFluxValues.removeAll(keepingCapacity: false)
        frameIndex = 0
        lastOnsetFrameIndex = nil
        cumulativeSampleCount = 0
        peakHeldRMS = 0
        peakHeldFlux = 0
        fastEnvelope = 0
        mediumEnvelope = 0
        slowEnvelope = 0
    }

    private func consumeMonoSamples(
        _ monoSamples: [Float],
        sampleRate: Double,
        channelCount: AVAudioChannelCount
    )
    {
        if isRunning == false
        {
            return
        }
        if let frameAnalyzer
        {
            pendingMonoSamples.append(contentsOf: monoSamples)
            let hopSize = max(1, Int(sampleRate / analysisFPS))
            let requiredSampleCount = max(hopSize, frameAnalyzer.fftSize)
            let rollingFrameLimit = 180
            let descriptorHistoryLimit = 17
            let minimumHitGapFrames = 2

            while pendingMonoSamples.count >= requiredSampleCount
            {
                let exactFrameSamples = Array(pendingMonoSamples[0 ..< hopSize])
                let analysisSamples = Array(pendingMonoSamples[0 ..< frameAnalyzer.fftSize])
                pendingMonoSamples.removeFirst(hopSize)

                var analysisFeatures = frameAnalyzer.analyzeSamples(
                    analysisSamples,
                    sampleRate: Float(sampleRate)
                )
                var rms: Float = 0
                vDSP_rmsqv(
                    exactFrameSamples,
                    1,
                    &rms,
                    vDSP_Length(exactFrameSamples.count)
                )
                let loudnessDB = rms > 1e-7 ? 20 * log10f(rms) : -140
                let loudnessNormalized = min(max((loudnessDB + 60) / 60, 0), 1)

                fluxHistory.append(analysisFeatures.spectralFlux)
                if fluxHistory.count > descriptorHistoryLimit
                {
                    fluxHistory.removeFirst()
                }
                var descriptorMinimum = analysisFeatures.spectralFlux
                var descriptorMaximum = analysisFeatures.spectralFlux
                var previousDescriptorSum: Float = 0
                for fluxHistoryIndex in 0 ..< fluxHistory.count
                {
                    let fluxValue = fluxHistory[fluxHistoryIndex]
                    descriptorMinimum = min(descriptorMinimum, fluxValue)
                    descriptorMaximum = max(descriptorMaximum, fluxValue)
                    if fluxHistoryIndex < fluxHistory.count - 1
                    {
                        previousDescriptorSum += fluxValue
                    }
                }
                let descriptorRange = descriptorMaximum - descriptorMinimum
                let descriptorNormalized = descriptorRange > 0
                    ? (analysisFeatures.spectralFlux - descriptorMinimum) / descriptorRange
                    : 0
                let previousDescriptor = fluxHistory.count > 1
                    ? fluxHistory[fluxHistory.count - 2]
                    : 0
                let previousDescriptorAverage = fluxHistory.count > 1
                    ? previousDescriptorSum / Float(fluxHistory.count - 1)
                    : 0
                let onsetThreshold = previousDescriptorAverage * 1.2
                var didDetectOnset = false
                if fluxHistory.count > 3 &&
                    analysisFeatures.spectralFlux > onsetThreshold &&
                    analysisFeatures.spectralFlux > previousDescriptor
                {
                    if let lastOnsetFrameIndex
                    {
                        didDetectOnset = frameIndex - lastOnsetFrameIndex >= minimumHitGapFrames
                    }
                    else
                    {
                        didDetectOnset = true
                    }
                }
                if didDetectOnset
                {
                    lastOnsetFrameIndex = frameIndex
                }

                rollingRMSValues.append(rms)
                rollingLoudnessDBValues.append(loudnessDB)
                rollingBandEnergies.append(analysisFeatures.bandEnergies)
                rollingSpectralFluxValues.append(analysisFeatures.spectralFlux)
                if rollingRMSValues.count > rollingFrameLimit
                {
                    rollingRMSValues.removeFirst()
                    rollingLoudnessDBValues.removeFirst()
                    rollingBandEnergies.removeFirst()
                    rollingSpectralFluxValues.removeFirst()
                }

                var maximumRMS: Float = 0
                var maximumLoudnessDB: Float = -140
                var maximumBandEnergies = AudioBandEnergies()
                var maximumSpectralFlux: Float = 0
                for rollingFrameIndex in 0 ..< rollingRMSValues.count
                {
                    maximumRMS = max(maximumRMS, rollingRMSValues[rollingFrameIndex])
                    maximumLoudnessDB = max(
                        maximumLoudnessDB,
                        rollingLoudnessDBValues[rollingFrameIndex]
                    )
                    maximumBandEnergies.mergeMax(rollingBandEnergies[rollingFrameIndex])
                    maximumSpectralFlux = max(
                        maximumSpectralFlux,
                        rollingSpectralFluxValues[rollingFrameIndex]
                    )
                }

                let rmsNormalized = maximumRMS > 0 ? rms / maximumRMS : 0
                analysisFeatures.bandEnergiesNormalized = analysisFeatures.bandEnergies.normalized(
                    maxima: maximumBandEnergies
                )
                analysisFeatures.spectralFluxNormalized = maximumSpectralFlux > 0
                    ? analysisFeatures.spectralFlux / maximumSpectralFlux
                    : 0
                peakHeldRMS = max(rmsNormalized, peakHeldRMS * 0.88)
                peakHeldFlux = max(
                    analysisFeatures.spectralFluxNormalized,
                    peakHeldFlux * 0.88
                )
                fastEnvelope = max(rmsNormalized, fastEnvelope * 0.45)
                mediumEnvelope = max(rmsNormalized, mediumEnvelope * 0.82)
                slowEnvelope = max(rmsNormalized, slowEnvelope * 0.96)
                analysisFeatures.peakHeldRMS = peakHeldRMS
                analysisFeatures.peakHeldFlux = peakHeldFlux
                analysisFeatures.fastEnvelope = fastEnvelope
                analysisFeatures.mediumEnvelope = mediumEnvelope
                analysisFeatures.slowEnvelope = slowEnvelope

                let currentTime = Float(cumulativeSampleCount / sampleRate)
                let onset: LiveAudioOnsetSnapshot?
                if didDetectOnset
                {
                    onset = LiveAudioOnsetSnapshot(
                        time: currentTime,
                        loudnessDB: loudnessDB,
                        rms: rms,
                        descriptor: analysisFeatures.spectralFlux,
                        threshold: onsetThreshold,
                        descriptorNormalized: descriptorNormalized,
                        loudnessNormalized: loudnessNormalized
                    )
                }
                else
                {
                    onset = nil
                }

                let relativeLoudnessNormalized = min(
                    max((loudnessDB - (maximumLoudnessDB - 60)) / 60, 0),
                    1
                )
                snapshotHandler?(
                    LiveAudioAnalysisSnapshot(
                        index: frameIndex,
                        time: currentTime,
                        samples: exactFrameSamples,
                        rms: rms,
                        rmsNormalized: rmsNormalized,
                        loudnessDB: loudnessDB,
                        loudnessNormalized: loudnessNormalized,
                        relativeLoudnessNormalized: relativeLoudnessNormalized,
                        onset: onset,
                        analysisFeatures: analysisFeatures,
                        sampleRate: Int(sampleRate.rounded()),
                        channelCount: channelCount,
                        analysisFPS: analysisFPS
                    )
                )
                frameIndex += 1
                cumulativeSampleCount += Double(hopSize)
            }
        }
    }
}
