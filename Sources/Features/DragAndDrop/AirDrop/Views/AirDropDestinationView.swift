import SwiftUI
import UniformTypeIdentifiers
internal import AppKit

struct DragAndDropDestinationView: NSViewRepresentable {
    @Binding var isTargeted: Bool
    @Binding var targetedDropTarget: DragAndDropTarget?
    
    let mode: DragAndDropActivityMode
    let onDropPasteboard: (DragAndDropTarget, NSPasteboard) -> Bool

    func makeNSView(context: Context) -> DragAndDropView {
        let view = DragAndDropView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ nsView: DragAndDropView, context: Context) {
        nsView.mode = mode
        nsView.onTargetChange = { target in
            if isTargeted != (target != nil) { isTargeted = target != nil }
            if targetedDropTarget != target { targetedDropTarget = target }
        }
        nsView.onDropPasteboard = onDropPasteboard
    }
}

final class DragAndDropView: NSView {
    var mode: DragAndDropActivityMode = .combined
    var onTargetChange: (DragAndDropTarget?) -> Void = { _ in }
    var onDropPasteboard: (DragAndDropTarget, NSPasteboard) -> Bool = { _, _ in false }
    private var dragSequence: Int?
    private var acceptsFiles = false
    private var currentTarget: DragAndDropTarget?
    private var workspaceObserver: NSObjectProtocol?
    private var screenUnlockObserver: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerTypes()
        setupNotificationObservers()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        removeNotificationObservers()
    }

    func registerTypes() {
        let dragTypes: [NSPasteboard.PasteboardType] = [
            .fileURL,
            .URL,
            NSPasteboard.PasteboardType(UTType.data.identifier)
        ]
        registerForDraggedTypes(dragTypes)
        window?.registerForDraggedTypes(dragTypes)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            registerTypes()
        }
    }

    private func setupNotificationObservers() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.registerTypes()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.registerTypes()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                self?.registerTypes()
            }
        }

        screenUnlockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.registerTypes()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.registerTypes()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                self?.registerTypes()
            }
        }
    }

    private func removeNotificationObservers() {
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            workspaceObserver = nil
        }
        if let observer = screenUnlockObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            screenUnlockObserver = nil
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        switch NSApp.currentEvent?.type {
        case .leftMouseDown,
             .leftMouseUp,
             .rightMouseDown,
             .rightMouseUp,
             .otherMouseDown,
             .otherMouseUp,
             .scrollWheel,
             .swipe,
             .gesture,
             .magnify,
             .rotate,
             .beginGesture,
             .endGesture,
             .smartMagnify,
             .mouseMoved,
             .mouseEntered,
             .mouseExited,
             .cursorUpdate:
            return nil
        default:
            return super.hitTest(point)
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        updateTarget(for: sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        updateTarget(for: sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        resetDrag(for: sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !updateTarget(for: sender).isEmpty
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { resetDrag(for: sender) }
        guard !updateTarget(for: sender).isEmpty, let target = currentTarget else { return false }
        return onDropPasteboard(target, sender.draggingPasteboard)
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        resetDrag(for: sender)
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        resetDrag(for: sender)
    }

    private func updateTarget(for sender: NSDraggingInfo) -> NSDragOperation {
        if dragSequence != sender.draggingSequenceNumber {
            dragSequence = sender.draggingSequenceNumber
            let pasteboard = sender.draggingPasteboard
            acceptsFiles = !pasteboard.isFileTrayLocalDrag &&
                (pasteboard.availableType(from: [.fileURL]) != nil || pasteboard.containsAirDropFiles)
        }

        let operations = sender.draggingSourceOperationMask
        let operation: NSDragOperation = operations.contains(.copy) ? .copy : operations.intersection(.generic)
        let point = convert(sender.draggingLocation, from: nil)
        let target = acceptsFiles && !operation.isEmpty ? mode.target(at: point, in: bounds) : nil
        setTarget(target)
        return target == nil ? [] : operation
    }

    private func setTarget(_ target: DragAndDropTarget?) {
        guard currentTarget != target else { return }
        currentTarget = target
        onTargetChange(target)
    }

    private func resetDrag(for sender: NSDraggingInfo?) {
        if let sender, sender.draggingSequenceNumber != dragSequence { return }
        dragSequence = nil
        acceptsFiles = false
        setTarget(nil)
    }
}
