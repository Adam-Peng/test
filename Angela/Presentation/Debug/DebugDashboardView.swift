import SwiftUI
import UIKit

struct DebugDashboardView: View {
    @ObservedObject var viewModel: DebugDashboardViewModel
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.09, blue: 0.12),
                        Color(red: 0.03, green: 0.04, blue: 0.05)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(viewModel.snapshotSections) { section in
                            DebugGlassPanel(title: section.title) {
                                SelectableMonospacedText(text: section.lines.joined(separator: "\n"))
                            }
                        }

                        DebugGlassPanel(title: "Recent Events") {
                            SelectableMonospacedText(text: viewModel.eventsDescription)
                        }

                        DebugGlassPanel(title: "Full Copyable Report") {
                            SelectableMonospacedText(text: viewModel.copyableReport)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Debug Dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .top) {
                DebugActionBar(
                    refresh: {
                        Task {
                            await viewModel.reload()
                        }
                    },
                    clear: {
                        Task {
                            await viewModel.clearSessionLog()
                        }
                    },
                    copy: {
                        Task {
                            await viewModel.copyReport()
                        }
                    }
                )
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", action: onClose)
                }
            }
            .task {
                await viewModel.reload()
            }
        }
    }
}

private struct SelectableMonospacedText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.footnote, design: .monospaced))
            .foregroundStyle(.white.opacity(0.88))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DebugGlassPanel<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.68))

            content
        }
        .padding(18)
        .angelaGlassCard(cornerRadius: 28, tint: Color.white.opacity(0.04), shadowOpacity: 0.14)
    }
}

private struct DebugActionBar: View {
    let refresh: () -> Void
    let clear: () -> Void
    let copy: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                Button("Refresh", action: refresh)
                Button("Clear Session Log", action: clear)
                Button("Copy Debug Report", action: copy)
            }
            .buttonStyle(.glass)
            .padding(.vertical, 2)
        }
    }
}

struct TripleFingerTapCaptureView: UIViewRepresentable {
    let onTrigger: () -> Void

    func makeUIView(context: Context) -> GestureAttachmentView {
        let view = GestureAttachmentView()
        view.coordinator = context.coordinator
        return view
    }

    func updateUIView(_ uiView: GestureAttachmentView, context: Context) {
        uiView.coordinator = context.coordinator
        uiView.attachRecognizerIfNeeded()
    }

    static func dismantleUIView(_ uiView: GestureAttachmentView, coordinator: Coordinator) {
        coordinator.detachRecognizer()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onTrigger: onTrigger)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private let onTrigger: () -> Void
        private weak var recognizer: UITapGestureRecognizer?

        init(onTrigger: @escaping () -> Void) {
            self.onTrigger = onTrigger
        }

        @objc func handleTap() {
            onTrigger()
        }

        func attachRecognizer(to view: UIView) {
            guard recognizer?.view !== view else {
                return
            }

            detachRecognizer()

            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            recognizer.numberOfTouchesRequired = 3
            recognizer.numberOfTapsRequired = 1
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
            self.recognizer = recognizer
        }

        func detachRecognizer() {
            guard let recognizer else {
                return
            }

            recognizer.view?.removeGestureRecognizer(recognizer)
            self.recognizer = nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }

    final class GestureAttachmentView: UIView {
        weak var coordinator: Coordinator?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) {
            nil
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attachRecognizerIfNeeded()
        }

        func attachRecognizerIfNeeded() {
            guard let coordinator, let window else {
                return
            }

            coordinator.attachRecognizer(to: window)
        }
    }
}
