#if os(iOS)
import SwiftUI
import UIKit

struct StatisticsTextCopyButton: View {
    private enum Report {
        case immediate(() -> String?)
        case background(@Sendable () -> String?)
    }

    private let report: Report

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var feedbackID: UUID?
    @State private var requestID: UUID?
    @State private var copyTask: Task<Void, Never>?

    init(makeReport: @escaping () -> String?) {
        report = .immediate(makeReport)
    }

    init(backgroundReport: @escaping @Sendable () -> String?) {
        report = .background(backgroundReport)
    }

    var body: some View {
        let activeFeedback = feedbackID
        Button(action: copy) {
            Group {
                let symbol = Image(systemName: activeFeedback == nil ? "doc.on.doc" : "checkmark")
                if #available(iOS 17.0, *), !reduceMotion {
                    symbol.contentTransition(.symbolEffect(.replace))
                } else {
                ZStack {
                    Image(systemName: "doc.on.doc").opacity(activeFeedback == nil ? 1 : 0)
                    Image(systemName: "checkmark").opacity(activeFeedback == nil ? 0 : 1)
                }
                }
            }
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
            .compatibleGlass(in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(activeFeedback == nil ? Text("statistics.copy") : Text("statistics.copied"))
        .accessibilityIdentifier("statistics-copy-text")
        .task(id: activeFeedback) {
            guard let activeFeedback else { return }
            do {
                try await Task.sleep(nanoseconds: 2_000_000_000)
            } catch { return }
            if feedbackID == activeFeedback { updateFeedback(nil) }
        }
        .onDisappear {
            requestID = nil
            copyTask?.cancel()
            copyTask = nil
            feedbackID = nil
        }
    }

    private func copy() {
        switch report {
        case .immediate(let makeReport):
            publish(makeReport())
        case .background(let makeReport):
            copyTask?.cancel()
            let id = UUID()
            requestID = id
            let worker = Task.detached(priority: .userInitiated) { makeReport() }
            copyTask = Task {
                let text = await withTaskCancellationHandler(operation: { await worker.value },
                    onCancel: { worker.cancel() })
                guard !Task.isCancelled, requestID == id else { return }
                copyTask = nil
                requestID = nil
                publish(text)
            }
        }
    }

    private func publish(_ text: String?) {
        guard let text, !text.isEmpty else { return }
        UIPasteboard.general.string = text
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        updateFeedback(UUID())
    }

    private func updateFeedback(_ id: UUID?) {
        if reduceMotion || (feedbackID != nil && id != nil) {
            feedbackID = id
        } else if #available(iOS 26.0, *) {
            withAnimation(.smooth) { feedbackID = id }
        } else {
            withAnimation(.default) { feedbackID = id }
        }
    }
}

struct StatisticsTextCopyToolbarItem: ToolbarContent {
    var hidden = false
    let makeReport: () -> String?

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            copyButton
        }
    }

    @available(iOS 26.0, *)
    var separated: some ToolbarContent { body.sharedBackgroundVisibility(.hidden) }

    private var copyButton: some View {
        StatisticsTextCopyButton(makeReport: makeReport)
            .disabled(hidden)
            .opacity(hidden ? 0 : 1)
            .accessibilityHidden(hidden)
    }
}

struct StatisticsTextCopyToolbar: ViewModifier {
    let makeReport: () -> String?

    func body(content: Content) -> some View {
        let item = StatisticsTextCopyToolbarItem(makeReport: makeReport)
        if #available(iOS 26.0, *) {
            content.toolbar { item.separated }
        } else {
            content.toolbar { item }
        }
    }
}
#endif
