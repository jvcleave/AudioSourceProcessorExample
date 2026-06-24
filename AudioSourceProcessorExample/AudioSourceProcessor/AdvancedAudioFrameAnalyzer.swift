import Accelerate
import Foundation

nonisolated final class AdvancedAudioFrameAnalyzer
{
    let fftSize = 2048

    private let fftSetup: FFTSetup
    private let window: [Float]
    private let highFrequencyRamp: [Float]
    private var previousLogMagnitudes: [Float]

    init?()
    {
        let log2FFTSize = vDSP_Length(log2(Float(fftSize)))
        if let fftSetup = vDSP_create_fftsetup(log2FFTSize, FFTRadix(kFFTRadix2))
        {
            self.fftSetup = fftSetup
        }
        else
        {
            return nil
        }

        window = vDSP.window(
            ofType: Float.self,
            usingSequence: .hanningDenormalized,
            count: fftSize,
            isHalfWindow: false
        )

        let halfFFTSize = fftSize / 2
        var highFrequencyRamp = [Float](repeating: 0, count: halfFFTSize)
        var rampStart: Float = 0
        var rampStep: Float = 1 / Float(halfFFTSize)
        vDSP_vramp(
            &rampStart,
            &rampStep,
            &highFrequencyRamp,
            1,
            vDSP_Length(halfFFTSize)
        )
        self.highFrequencyRamp = highFrequencyRamp
        previousLogMagnitudes = [Float](repeating: 0, count: halfFFTSize)
    }

    deinit
    {
        vDSP_destroy_fftsetup(fftSetup)
    }

    func analyzeSamples(_ samples: [Float], sampleRate: Float) -> AudioAnalysisFeatures
    {
        var frameSamples: [Float]
        if samples.count >= fftSize
        {
            frameSamples = Array(samples[0 ..< fftSize])
        }
        else
        {
            frameSamples = samples
            frameSamples.append(contentsOf: [Float](repeating: 0, count: fftSize - samples.count))
        }

        let halfFFTSize = fftSize / 2
        let log2FFTSize = vDSP_Length(log2(Float(fftSize)))
        var windowed = [Float](repeating: 0, count: fftSize)
        var real = [Float](repeating: 0, count: halfFFTSize)
        var imaginary = [Float](repeating: 0, count: halfFFTSize)
        var magnitudes = [Float](repeating: 0, count: halfFFTSize)
        vDSP.multiply(frameSamples, window, result: &windowed)

        real.withUnsafeMutableBufferPointer
        { realPointer in
            imaginary.withUnsafeMutableBufferPointer
            { imaginaryPointer in
                windowed.withUnsafeMutableBufferPointer
                { windowedPointer in
                    var splitComplex = DSPSplitComplex(
                        realp: realPointer.baseAddress!,
                        imagp: imaginaryPointer.baseAddress!
                    )
                    windowedPointer.baseAddress!.withMemoryRebound(
                        to: DSPComplex.self,
                        capacity: halfFFTSize
                    )
                    { complexPointer in
                        vDSP_ctoz(
                            complexPointer,
                            2,
                            &splitComplex,
                            1,
                            vDSP_Length(halfFFTSize)
                        )
                    }
                    vDSP_fft_zrip(
                        fftSetup,
                        &splitComplex,
                        1,
                        log2FFTSize,
                        FFTDirection(FFT_FORWARD)
                    )
                    vDSP_zvmags(
                        &splitComplex,
                        1,
                        &magnitudes,
                        1,
                        vDSP_Length(halfFFTSize)
                    )
                }
            }
        }

        var bandEnergies = AudioBandEnergies()
        var bandCounts = AudioBandEnergies()
        var weightedFrequencySum: Float = 0
        var magnitudeSum: Float = 0
        let nyquistFrequency = sampleRate * 0.5
        let topBandMaximum = min(Float(20_000), nyquistFrequency)

        for magnitudeIndex in 1 ..< magnitudes.count
        {
            let frequency = Float(magnitudeIndex) * sampleRate / Float(fftSize)
            let magnitude = max(0, magnitudes[magnitudeIndex])
            weightedFrequencySum += frequency * magnitude
            magnitudeSum += magnitude

            switch frequency
            {
                case 20 ..< 60:
                    bandEnergies.subBass += magnitude
                    bandCounts.subBass += 1
                case 60 ..< 250:
                    bandEnergies.bass += magnitude
                    bandCounts.bass += 1
                case 250 ..< 500:
                    bandEnergies.lowMid += magnitude
                    bandCounts.lowMid += 1
                case 500 ..< 2_000:
                    bandEnergies.mid += magnitude
                    bandCounts.mid += 1
                case let highFrequency where highFrequency >= 2_000 && highFrequency <= topBandMaximum:
                    bandEnergies.high += magnitude
                    bandCounts.high += 1
                default:
                    break
            }
        }

        if bandCounts.subBass > 0
        {
            bandEnergies.subBass /= bandCounts.subBass
        }
        if bandCounts.bass > 0
        {
            bandEnergies.bass /= bandCounts.bass
        }
        if bandCounts.lowMid > 0
        {
            bandEnergies.lowMid /= bandCounts.lowMid
        }
        if bandCounts.mid > 0
        {
            bandEnergies.mid /= bandCounts.mid
        }
        if bandCounts.high > 0
        {
            bandEnergies.high /= bandCounts.high
        }

        let spectralCentroid = magnitudeSum > 0 ? weightedFrequencySum / magnitudeSum : 0
        let spectralCentroidNormalized = nyquistFrequency > 0
            ? min(max(spectralCentroid / nyquistFrequency, 0), 1)
            : 0

        var adjustedMagnitudes = magnitudes
        var one: Float = 1
        vDSP_vsadd(
            adjustedMagnitudes,
            1,
            &one,
            &adjustedMagnitudes,
            1,
            vDSP_Length(halfFFTSize)
        )
        var logMagnitudes = [Float](repeating: 0, count: halfFFTSize)
        var logElementCount = Int32(halfFFTSize)
        vvlogf(&logMagnitudes, adjustedMagnitudes, &logElementCount)

        var difference = [Float](repeating: 0, count: halfFFTSize)
        vDSP_vsub(
            previousLogMagnitudes,
            1,
            logMagnitudes,
            1,
            &difference,
            1,
            vDSP_Length(halfFFTSize)
        )
        var zero: Float = 0
        vDSP_vthr(
            difference,
            1,
            &zero,
            &difference,
            1,
            vDSP_Length(halfFFTSize)
        )
        vDSP_vmul(
            difference,
            1,
            highFrequencyRamp,
            1,
            &difference,
            1,
            vDSP_Length(halfFFTSize)
        )
        var spectralFlux: Float = 0
        vDSP_sve(difference, 1, &spectralFlux, vDSP_Length(halfFFTSize))
        previousLogMagnitudes = logMagnitudes

        return AudioAnalysisFeatures(
            bandEnergies: bandEnergies,
            spectralFlux: spectralFlux,
            spectralCentroid: spectralCentroid,
            spectralCentroidNormalized: spectralCentroidNormalized
        )
    }
}
