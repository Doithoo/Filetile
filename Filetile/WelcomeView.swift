import SwiftUI
import Observation

@Observable
final class WelcomePlayback {
    let page: WelcomePage
    let frames: [TourFrame]
    private(set) var index = 0
    var paused = false

    init(_ page: WelcomePage) {
        self.page = page
        frames = TourFrame.story(page)
    }

    var frame: TourFrame { frames[index] }
    var finished: Bool { index == frames.count - 1 }

    func seek(_ position: Int) {
        paused = true
        index = min(max(position, 0), frames.count - 1)
    }

    func playOrPause() {
        if finished { index = 0; paused = false }
        else { paused.toggle() }
    }

    func play() async {
        do {
            while !finished, !paused {
                try await Task.sleep(for: .milliseconds(frame.milliseconds))
                try Task.checkCancellation()
                guard !finished, !paused else { return }
                withAnimation(.easeInOut(duration: frames[index + 1].motion)) { index += 1 }
            }
        } catch { return }
    }
}

struct WelcomeView: View {
    static let size = NSSize(width: 620, height: 488)
    let guide: GettingStarted
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let page = guide.page
        VStack(spacing: 0) {
            WelcomePlayer(tour: guide.tour)
                .id(ObjectIdentifier(guide.tour))
                .frame(height: 304)
            VStack(spacing: 10) {
                Text(page.title)
                    .font(.system(size: 26, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(page.subtitle)
                    .font(.system(size: 14))
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 502)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .id(page)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 10)
            ZStack {
                HStack(spacing: 12) {
                    Button(L10n.tr("Skip")) { guide.close() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .keyboardShortcut(.cancelAction)
                        .padding(.horizontal, 8)
                    Spacer()
                    if page != .welcome {
                        Button(L10n.tr("Previous")) { guide.back() }
                            .buttonStyle(.plain)
                            .keyboardShortcut(.leftArrow, modifiers: [])
                            .padding(.horizontal, 6)
                    }
                    Button(action: guide.advance) {
                        Text(page == WelcomePage.allCases.last ? L10n.tr("Get Started") : L10n.tr("Continue"))
                            .frame(minWidth: 76)
                    }
                    .controlSize(.large)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                }
                HStack(spacing: 0) {
                    ForEach(WelcomePage.allCases, id: \.self) { target in
                        Button { guide.select(target) } label: {
                            Capsule().fill(target == page ? Color.primary : Color.secondary.opacity(0.35))
                                .frame(width: target == page ? 15 : 6, height: 6)
                                .frame(width: 22, height: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(target.title)
                        .accessibilityLabel(L10n.tr("Page \(target.rawValue + 1) of \(WelcomePage.allCases.count): \(target.title)"))
                        .accessibilityAddTraits(target == page ? .isSelected : [])
                    }
                }
            }
            .padding(.horizontal, 26).padding(.bottom, 20)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: page)
    }
}

private struct WelcomePlayer: View {
    let tour: WelcomePlayback
    @Environment(\.appearsActive) private var active
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let playing = active && !reduceMotion && !tour.paused && !tour.finished
        VStack(spacing: 10) {
            TourWorkspace(scene: tour.frame)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            if tour.page != .welcome {
                controls
                    .frame(width: TourWorkspace.width, height: 30)
            }
        }
        .background {
            RadialGradient(colors: [.blue.opacity(0.16), .clear], center: .center,
                           startRadius: 24, endRadius: 226)
                .scaleEffect(x: 1.45, y: 0.73)
        }
        .task(id: playing) {
            if playing { await tour.play() }
        }
    }

    private var controls: some View {
        HStack(spacing: 6) {
            if !tour.frame.key.isEmpty {
                Text(verbatim: tour.frame.key)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 7).frame(minWidth: 26, minHeight: 21)
                    .background(.background, in: RoundedRectangle(cornerRadius: 5))
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.13)) }
            }
            Text(tour.frame.instruction)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .id(tour.frame.instruction)
                .transition(.opacity)
            Spacer(minLength: 2)
            control("backward.end.fill", L10n.tr("Previous step")) { tour.seek(tour.index - 1) }
                .disabled(tour.index == 0)
            if tour.finished {
                control("arrow.counterclockwise", L10n.tr("Replay demo")) { tour.playOrPause() }
            } else if !reduceMotion {
                control(tour.paused ? "play.fill" : "pause.fill",
                        tour.paused ? L10n.tr("Resume demo") : L10n.tr("Pause demo")) { tour.playOrPause() }
            }
            control("forward.end.fill", L10n.tr("Next step")) { tour.seek(tour.index + 1) }
                .disabled(tour.finished)
        }
        .transaction { $0.animation = nil }
    }

    private func control(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12))
                .frame(width: 24, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }
}
