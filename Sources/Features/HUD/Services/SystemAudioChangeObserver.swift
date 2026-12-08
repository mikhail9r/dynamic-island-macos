import CoreAudio
import Foundation

final class SystemAudioChangeObserver {

    var onVolumeChange: ((_ level: Int, _ deviceName: String?) -> Void)?

    private let audioService: SystemAudioVolumeService

    private let candidateElements: [AudioObjectPropertyElement] = [
        kAudioObjectPropertyElementMain,
        AudioObjectPropertyElement(1),
        AudioObjectPropertyElement(2)
    ]

    private var isObserving = false
    private var observedDeviceID: AudioDeviceID = 0
    private var lastReportedLevel: Int = -1
    private var lastDefaultDeviceChangeAt: Date = .distantPast

    private let programmaticEchoWindow: TimeInterval = 0.3
    private let deviceChangeIgnoreWindow: TimeInterval = 1.0

    private lazy var listenerBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in

        self?.handleDeviceLevelChange()
    }

    private lazy var deviceChangeBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        self?.handleDefaultDeviceChange()
    }

    init(audioService: SystemAudioVolumeService) {
        self.audioService = audioService
    }

    func startObserving() {
        guard !isObserving else { return }
        isObserving = true

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            deviceChangeBlock
        )

        registerDeviceListeners(for: audioService.currentOutputDeviceID)
        lastReportedLevel = currentLevel()
    }

    func stopObserving() {
        guard isObserving else { return }
        isObserving = false

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            deviceChangeBlock
        )

        unregisterDeviceListeners()
    }

    private func registerDeviceListeners(for deviceID: AudioDeviceID) {
        guard deviceID != 0 else { return }
        observedDeviceID = deviceID

        for selector in [kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyMute] {
            for element in candidateElements {
                var address = AudioObjectPropertyAddress(
                    mSelector: selector,
                    mScope: kAudioDevicePropertyScopeOutput,
                    mElement: element
                )
                guard AudioObjectHasProperty(deviceID, &address) else { continue }
                AudioObjectAddPropertyListenerBlock(
                    deviceID,
                    &address,
                    DispatchQueue.main,
                    listenerBlock
                )
            }
        }
    }

    private func unregisterDeviceListeners() {
        guard observedDeviceID != 0 else { return }

        for selector in [kAudioDevicePropertyVolumeScalar, kAudioDevicePropertyMute] {
            for element in candidateElements {
                var address = AudioObjectPropertyAddress(
                    mSelector: selector,
                    mScope: kAudioDevicePropertyScopeOutput,
                    mElement: element
                )
                guard AudioObjectHasProperty(observedDeviceID, &address) else { continue }
                AudioObjectRemovePropertyListenerBlock(
                    observedDeviceID,
                    &address,
                    DispatchQueue.main,
                    listenerBlock
                )
            }
        }

        observedDeviceID = 0
    }

    private func handleDefaultDeviceChange() {
        guard isObserving else { return }

        lastDefaultDeviceChangeAt = Date()

        unregisterDeviceListeners()
        let newDeviceID = audioService.currentOutputDeviceID
        registerDeviceListeners(for: newDeviceID)

        let level = currentLevel()
        lastReportedLevel = level
    }

    private func handleDeviceLevelChange() {
        guard isObserving else { return }

        if Date().timeIntervalSince(lastDefaultDeviceChangeAt) < deviceChangeIgnoreWindow {

            lastReportedLevel = currentLevel()
            return
        }

        if Date().timeIntervalSince(audioService.lastProgrammaticChangeAt) < programmaticEchoWindow {

            lastReportedLevel = currentLevel()
            return
        }

        let level = currentLevel()
        guard level != lastReportedLevel else { return }
        lastReportedLevel = level

        onVolumeChange?(level, audioService.currentDeviceName)
    }

    private func currentLevel() -> Int {
        Int((audioService.currentEffectiveVolume * 100).rounded())
    }
}
