# AudioSourceProcessorExample

A macOS sample app for generating audio-analysis frames from either an audio file or the default microphone input.

The project demonstrates two related paths:

- `DefaultAudioSourceProcessor` analyzes a finite audio file and returns a completed `AudioSource`.
- `LiveAudioAnalyzer` analyzes microphone input continuously and emits live frame snapshots.

Both paths produce the same core frame data so an app can build UI, triggering, visualization, or routing logic from one shared `AudioFrame` model.

## Screenshots

### Live input

<img width="993" height="939" alt="Live audio analysis screen" src="https://github.com/user-attachments/assets/43bed6d1-7cdd-4ae4-b8a2-868d5e28e5f6" />

### Audio file analysis

<img width="1195" height="1346" alt="Audio file analysis screen" src="https://github.com/user-attachments/assets/d59565e4-9eba-4479-a054-47418d47f246" />

## Running the Example

1. Open `AudioSourceProcessorExample.xcodeproj`.
2. Build and run the macOS app.
3. Enter the desired analysis FPS.
4. Choose one source:
   - `LIVE` requests microphone permission and starts the default input device.
   - `AUDIO FILE` opens a read-only audio importer and analyzes the selected file.
5. Use `Change Source` to stop the active source and return to source selection.

The app target enables sandboxed audio input and provides `NSMicrophoneUsageDescription`. If microphone access is denied or the default input is unavailable, live mode reports the error and does not start capture.

## Analysis Data

Each `AudioFrame` includes:

- RMS and normalized RMS
- Loudness in dB and normalized loudness
- Onset metadata
- Sub-bass, bass, low-mid, mid, and high-band energies
- Spectral flux and spectral centroid
- Peak-held RMS and spectral flux
- Fast, medium, and slow envelopes

The UI displays the normalized meter value and the lane range for each analysis source:

| Lane | Displayed range | Notes |
| --- | --- | --- |
| RMS | `0…1 normalized` | File mode normalizes against the loudest file frame. Live mode normalizes against the rolling live window. |
| Loud | `0…1 meter, -60…0 dB` | Meter value is normalized from dB. The value label shows dB in live mode. |
| Sub | `20…60 Hz, 0…1` | Normalized sub-bass band energy. |
| Bass | `60…250 Hz, 0…1` | Normalized bass band energy. |
| Low Mid | `250…500 Hz, 0…1` | Normalized low-mid band energy. |
| Mid | `500…2000 Hz, 0…1` | Normalized mid-band energy. |
| High | `2000…20000 Hz, 0…1` | Normalized high-band energy, capped by Nyquist. |
| Flux | `0…1 normalized` | Normalized spectral flux. |
| Centroid | `0…Nyquist Hz, 0…1` | Spectral centroid normalized against Nyquist. |
| Peak RMS | `0…1 peak hold` | Released peak hold from normalized RMS. |
| Peak Flux | `0…1 peak hold` | Released peak hold from normalized spectral flux. |
| Fast Env | `0…1 envelope` | Fast-release envelope from normalized RMS. |
| Med Env | `0…1 envelope` | Medium-release envelope from normalized RMS. |
| Slow Env | `0…1 envelope` | Slow-release envelope from normalized RMS. |

File analysis normalizes against the complete source. Live analysis uses a rolling 180-frame window because future samples and whole-source maxima are unavailable.

## Main Types

### `AudioSource`

`AudioSource` is the completed offline analysis result. It contains source metadata, aggregate values, and an ordered `frames` array.

Important fields:

- `sampleRate`
- `durationSeconds`
- `fps`
- `frames`
- `averageBPM`
- `averageRMS`
- `averageLoudnessDB`
- `maxLoudnessDB`
- `audioFileURL`

### `AudioFrame`

`AudioFrame` is the shared per-frame model used by the file processor and live display path.

Important fields:

- `index`
- `samples`
- `rms`
- `rmsNormalized`
- `loudnessDB`
- `loudnessNormalized`
- `relativeLoudnessNormalized`
- `onset`
- `onsets`
- `analysisFeatures`

### `AudioAnalysisFeatures`

`AudioAnalysisFeatures` holds the advanced values attached to each frame:

- `bandEnergies`
- `bandEnergiesNormalized`
- `spectralFlux`
- `spectralFluxNormalized`
- `spectralCentroid`
- `spectralCentroidNormalized`
- `peakHeldRMS`
- `peakHeldFlux`
- `fastEnvelope`
- `mediumEnvelope`
- `slowEnvelope`

### `DefaultAudioSourceProcessor`

The offline processor. It decodes an audio file, converts it to mono, creates analysis frames at the requested FPS, detects onsets, computes summary values, and populates `AudioFrame.analysisFeatures`.

```swift
let processor = DefaultAudioSourceProcessor()
let audioSource = try await processor.processURL(audioURL, fps: 30)
```

Example frame access:

```swift
if let frame = audioSource?.frames.first {
    let rms = frame.rmsNormalized
    let loudnessDB = frame.loudnessDB
    let bass = frame.analysisFeatures.bandEnergiesNormalized.bass
    let flux = frame.analysisFeatures.spectralFluxNormalized
    let fastEnvelope = frame.analysisFeatures.fastEnvelope
}
```

### `LiveAudioAnalyzer`

The live analyzer. It is a nonisolated service built on `AVAudioEngine` input taps. It requests microphone access, captures microphone buffers, performs DSP on a dedicated serial queue, and emits immutable `LiveAudioAnalysisSnapshot` values.

```swift
let analyzer = LiveAudioAnalyzer()

try await analyzer.start(fps: 30) { snapshot in
    print(snapshot.rmsNormalized)
    print(snapshot.analysisFeatures.spectralFluxNormalized)
}

analyzer.stop()
```

`LiveAudioAnalyzer` is intentionally not a `BaseAudioSourceProcessor` subclass. `BaseAudioSourceProcessor` accepts a finite URL and returns a completed `AudioSource`; live capture is an open-ended stream.

### `LiveAudioViewModel`

The sample SwiftUI display layer. It is isolated to the MainActor, receives snapshots from `LiveAudioAnalyzer`, creates the current display `AudioFrame`, and owns formatted strings for the UI.

This is sample-app code, not required by the processor layer. Implementors can keep `LiveAudioAnalyzer` and build their own UI model around the emitted snapshots.

## Using the Processor Code in Another App

For offline file analysis, copy or depend on:

- `AudioSource.swift`
- `AudioSourceProcessing.swift`
- `BaseAudioSourceProcessor.swift`
- `DefaultAudioSourceProcessor.swift`
- `AdvancedAudioFrameAnalyzer.swift`

For live microphone analysis, also include:

- `LiveAudioAnalyzer.swift`

For the sample SwiftUI live display, include:

- `LiveAudioViewModel.swift`

Framework requirements:

- `AVFoundation` / `AVFAudio` for file decoding, playback-related audio types, and live capture.
- `Accelerate` for FFT and vectorized DSP.
- `Observation` and `SwiftUI` only for the sample UI/view-model layer.

If your app is sandboxed and uses live input, enable audio input and provide a microphone usage description:

- `ENABLE_RESOURCE_ACCESS_AUDIO_INPUT = YES`
- `NSMicrophoneUsageDescription`

If your app uses file import, make sure selected files are accessed with the appropriate security-scoped resource handling before processing.

## File Mode Behavior

After file analysis, the sample app shows:

- Source summary values
- Populated-frame count
- Peak normalized values for every analysis lane
- Playback controls
- Onset markers and threshold filtering
- An optional console runner that prints frames and onsets

The console runner must remain strongly referenced while playback is active. `ContentView` manages that lifetime in this example.

## Live Mode Behavior

Live mode shows the latest frame from the microphone stream. Values are rolling-normalized, so the displayed range adapts as new input arrives.

When leaving live mode, call `stop()` to remove the input tap, stop the audio engine, clear analysis state, and release the snapshot callback.

## Implementing Another File Processor

Create another `BaseAudioSourceProcessor` subclass and override `processURL(_:fps:)`:

```swift
final class CustomAudioSourceProcessor: BaseAudioSourceProcessor
{
    override func processURL(
        _ audioURL: URL,
        fps: Double
    ) async throws -> AudioSource?
    {
        // Decode the file and return a completed AudioSource.
        return nil
    }
}
```

As long as the processor returns a valid `AudioSource`, the existing file summary and playback visualizer can consume it.

## Notes for Implementors

- Choose an FPS appropriate for the UI or trigger resolution you need. Higher FPS produces more frames and more work.
- Live and file normalization are intentionally different because live input cannot know the future source maximum.
- `AudioFrame.samples` contains the frame samples used by downstream UI/debug paths.
- `AudioFrame.analysisFeatures.bandEnergies` and `spectralFlux` are raw feature values. Use the normalized fields for UI meters and threshold-style controls.
- Onset detection is designed for a practical sample app, not a full tempo-analysis engine.
