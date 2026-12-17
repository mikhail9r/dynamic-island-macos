import SwiftUI
import Combine

@MainActor
final class NotchDragAndDropEventsHandler {
    private let notchViewModel: NotchViewModel
    private let airDropViewModel: AirDropNotchViewModel
    private let onlineTransferService: OnlineTransferService
    private let fileTrayViewModel: FileTrayViewModel
    private let settingsViewModel: SettingsViewModel
    private var cancellables = Set<AnyCancellable>()
    private var registeredAirDropTransferID: UUID?
    private var restoreTrayAfterSharing = false

    init(
        notchViewModel: NotchViewModel,
        airDropViewModel: AirDropNotchViewModel,
        onlineTransferService: OnlineTransferService,
        fileTrayViewModel: FileTrayViewModel,
        settingsViewModel: SettingsViewModel
    ) {
        self.notchViewModel = notchViewModel
        self.airDropViewModel = airDropViewModel
        self.onlineTransferService = onlineTransferService
        self.fileTrayViewModel = fileTrayViewModel
        self.settingsViewModel = settingsViewModel

        setupItemCallbacks()
    }

    func handleAirDrop(_ event: AirDropEvent) {
        switch event {
        case .dragStarted:
            showDragAndDropLiveActivity()
        case .dragEnded, .dropped:
            notchViewModel.setDropPresentation(nil)
        }
    }

    func refreshDragAndDropPresentation() {
        guard airDropViewModel.isDraggingFile else { return }
        showDragAndDropLiveActivity()
    }

    func syncAirDropTransferLiveActivity() {
        guard settingsViewModel.isLiveActivityEnabled(.drop),
              settingsViewModel.mediaAndFiles.isAirDropLiveActivityEnabled,
              let transfer = airDropViewModel.activeTransfer else {
            registeredAirDropTransferID = nil
            if restoreTrayAfterSharing && settingsViewModel.mediaAndFiles.isTrayLiveActivityEnabled && !fileTrayViewModel.items.isEmpty {
                notchViewModel.setPreferredLiveActivity(id: NotchContentRegistry.DragAndDrop.trayActive.id)
            }
            restoreTrayAfterSharing = false
            notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.DragAndDrop.airDropTransferActive.id))
            return
        }

        guard registeredAirDropTransferID != transfer.id else { return }
        if registeredAirDropTransferID == nil {
            restoreTrayAfterSharing = notchViewModel.notchModel.liveActivityContent?.id == NotchContentRegistry.DragAndDrop.trayActive.id
        }
        registeredAirDropTransferID = transfer.id
        notchViewModel.setPreferredLiveActivity(id: NotchContentRegistry.DragAndDrop.airDropTransferActive.id)

        notchViewModel.send(
            .showLiveActivity(
                AirDropActiveNotchContent(
                    airDropViewModel: airDropViewModel,
                    mediaSettings: settingsViewModel.mediaAndFiles
                )
            )
        )
    }

    func syncFileTrayLiveActivity(hasItems: Bool? = nil) {
        let hasTrayItems = (hasItems ?? !fileTrayViewModel.items.isEmpty) || fileTrayViewModel.isImporting

        guard settingsViewModel.isLiveActivityEnabled(.drop),
              settingsViewModel.mediaAndFiles.isTrayLiveActivityEnabled,
              hasTrayItems else {
            notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.DragAndDrop.trayActive.id))
            return
        }

        notchViewModel.send(
            .showLiveActivity(
                TrayActiveNotchContent(
                    fileTrayViewModel: fileTrayViewModel,
                    mediaSettings: settingsViewModel.mediaAndFiles
                )
            )
        )
    }

    private func setupItemCallbacks() {
        self.fileTrayViewModel.onItemsChange = { [weak self] items in
            guard let self else { return }
            self.syncFileTrayLiveActivity(hasItems: !items.isEmpty)
        }

        onlineTransferService.$pendingFileName
            .sink { [weak self] pendingName in
                guard let self else { return }
                if pendingName != nil {
                    self.notchViewModel.send(.showLiveActivity(OnlineTransferNotchContent(transfer: self.onlineTransferService)))
                } else {
                    self.notchViewModel.send(.hideLiveActivity(id: OnlineTransferNotchContent.activityID))
                }
            }
            .store(in: &cancellables)

        fileTrayViewModel.$isImporting
            .removeDuplicates()
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] importing in
                guard let self else { return }
                if importing && self.settingsViewModel.mediaAndFiles.isTrayLiveActivityEnabled {
                    self.notchViewModel.setPreferredLiveActivity(id: NotchContentRegistry.DragAndDrop.trayActive.id)
                }
                self.syncFileTrayLiveActivity()
            }
            .store(in: &cancellables)

        self.airDropViewModel.$activeTransfer
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.syncAirDropTransferLiveActivity()
            }
            .store(in: &cancellables)
    }

    private func showDragAndDropLiveActivity() {
        let content: NotchContentProtocol? = switch settingsViewModel.mediaAndFiles.enabledDropMode {
        case .airDrop:
            AirDropNotchContent(airDropViewModel: airDropViewModel, settingsViewModel: settingsViewModel)
        case .tray:
            TrayNotchContent(airDropViewModel: airDropViewModel, settingsViewModel: settingsViewModel)
        case .combined:
            DragAndDropCombinedNotchContent(airDropViewModel: airDropViewModel, settingsViewModel: settingsViewModel)
        case nil:
            nil
        }
        notchViewModel.setDropPresentation(content)
    }

    func hideAllDragAndDropActivities() {
        notchViewModel.setDropPresentation(nil)
        notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.DragAndDrop.trayActive.id))
        notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.DragAndDrop.airDropTransferActive.id))
        registeredAirDropTransferID = nil
        restoreTrayAfterSharing = false
    }
}
