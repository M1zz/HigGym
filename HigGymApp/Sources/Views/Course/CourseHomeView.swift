import SwiftUI
import LeeoKit
import AppIntents

/// 앱의 첫 화면 - 여덟 편짜리 코스.
///
/// 목록이지만 도감이 아니다. 순서가 있고, 어디까지 왔는지가 보이고,
/// 무엇보다 **이어서 할 곳**이 맨 위에 있다.
struct CourseHomeView: View {
    @Environment(NotebookStore.self) private var notebook
    @Environment(Router.self) private var router
    @ObservedObject private var pro = HigGymPro.shared
    @State private var playing: Lesson?
    /// 첫 편을 마친 직후 한 번 뜨는 결제 화면. 무료로 쓰는 사람에게 평생 한 번뿐이다.
    @State private var offersAfterFirstLesson = false
    @State private var showsFirstLessonPaywall = false
    @AppStorage("firstLessonPaywallShown") private var firstLessonPaywallShown = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    resumeCard

                    SectionLabel(String(localized: "\(Lesson.all.count)편", locale: HGLanguage.locale), accent: .hgAccent)
                    ForEach(Lesson.all) { lesson in
                        LessonRow(lesson: lesson, note: notebook.note(for: lesson),
                                  locked: !pro.allows(.lesson(id: lesson.id))) {
                            playing = lesson
                        }
                    }
                }
                .padding(18)
            }
            .background(Color.hgBackground)
            // 조명 변화: 여덟 편을 모두 마친 상태면 화면에 따뜻한 빛이 든다
            .leeoWarmth(notebook.completedCount >= Lesson.all.count)
            .navigationTitle("학습")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("설정", systemImage: "gearshape")
                    }
                }
            }
            .task {
                if let id = DebugLaunch.lessonID { playing = Lesson.lesson(id) }
            }
            // 단축어 "이어서 학습하기" - RootView 가 열 레슨을 넣어 두면 여기서 띄운다.
            .onChange(of: router.lessonToOpen, initial: true) { _, id in
                guard let id else { return }
                router.lessonToOpen = nil
                playing = Lesson.lesson(id)
            }
        }
        // 첫 편을 마친 순간: 해 본 방식이 손에 남아 있을 때라 이어 갈 마음이 가장 크다.
        // 레슨 화면이 닫힌 뒤에 띄우고, 닫으면 다시 뜨지 않는다. 이미 여러 편을 마친 사람에게는 뜨지 않는다.
        .onChange(of: notebook.completedCount) { old, new in
            if old == 0, new >= 1, !firstLessonPaywallShown, !pro.hasPro { offersAfterFirstLesson = true }
        }
        .onChange(of: playing?.id) { _, id in
            guard id == nil, offersAfterFirstLesson else { return }
            offersAfterFirstLesson = false
            firstLessonPaywallShown = true
            Task {
                try? await Task.sleep(for: .seconds(0.6))
                showsFirstLessonPaywall = true
            }
        }
        .fullScreenCover(isPresented: $showsFirstLessonPaywall) {
            HigGymPaywallView(feature: .firstLesson).arabicLayout()
        }
        .fullScreenCover(item: $playing) { lesson in Group {
            // 잠긴 편이면 그 자리에 결제 화면이 뜨고, 결제하면 같은 자리에서 레슨이 열린다.
            ProGate(feature: .lesson(id: lesson.id), onClose: { playing = nil }) {
                LessonPlayerView(lesson: lesson) { playing = nil }
            }
            .coverConfined()
        }.arabicLayout() }
    }

    /// 카드 전체가 버튼이다. 진행 막대를 눌러도 멈춘 자리로 돌아간다.
    private var resumeCard: some View {
        let done = notebook.completedCount
        let total = Lesson.all.count
        let next = notebook.next

        return Button {
            if let next {
                playing = next
                // Siri 가 "이어서 학습하기" 를 알맞은 때에 권하도록 알린다
                IntentDonationManager.shared.donate(intent: ResumeLessonIntent())
            }
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                Text(done == 0 ? "아직 시작 전입니다" : "\(done) / \(total) 편 마침")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(done == 0 ? .hgDim : .hgText)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.hgFill)
                        Capsule().fill(.hgBrand)
                            .frame(width: geo.size.width * CGFloat(done) / CGFloat(total))
                    }
                }
                .frame(height: 6)

                if let next {
                    HStack(spacing: 10) {
                        Image(systemName: pro.allows(.lesson(id: next.id)) ? "play.fill" : "lock.fill")
                            .font(.subheadline.weight(.bold))
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                            .foregroundStyle(.white)
                            .frame(minWidth: 32, minHeight: 32)
                            .background(.hgBrand, in: .rect(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(resumeTitle(done: done, next: next))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.hgText)
                            Text("\(next.number). \(next.title)")
                                .font(.footnote)
                                .foregroundStyle(.hgDim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.hgDim)
                    }
                }
            }
            .padding(14)
            .background(Color.hgCard, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.hgAccent.opacity(0.35), lineWidth: 1))
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(next == nil)
    }

    /// 레슨 중간에 멈췄으면 어느 단계에서 이어지는지까지 알려준다.
    private func resumeTitle(done: Int, next: Lesson) -> String {
        let step = notebook.resumeStep(for: next)
        if step > 0, let name = LessonPlayerView.Step(rawValue: step)?.title {
            return String(localized: "이어서 하기 · \(name)부터", locale: HGLanguage.locale)
        }
        return done == 0 && next.id == Lesson.all.first?.id ? String(localized: "1편부터 시작하기") : String(localized: "이어서 하기")
    }

}

private struct LessonRow: View {
    let lesson: Lesson
    let note: LessonNote
    var locked = false
    let action: () -> Void

    private var state: (label: String, color: Color, symbol: String) {
        if note.isCompleted { return (String(localized: "마침"), .hgGreen, "checkmark.circle.fill") }
        if !note.isEmpty { return (String(localized: "쓰는 중"), .hgAmber, "ellipsis.circle.fill") }
        return ("", .hgDim, "circle")
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Text("\(lesson.number)")
                    .font(.system(.subheadline, design: .hgMono, weight: .bold))
                    .foregroundStyle(note.isCompleted ? .hgGreen : .hgAccent)
                    .frame(width: 30, height: 30)
                    .background(
                        (note.isCompleted ? Color.hgGreen : Color.hgAccent).opacity(0.12),
                        in: .rect(cornerRadius: 9)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(lesson.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.hgText)
                        .multilineTextAlignment(.leading)
                    Text(lesson.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.hgMuted)
                        .multilineTextAlignment(.leading)

                    if !state.label.isEmpty {
                        Label(state.label, systemImage: state.symbol)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(state.color)
                            .padding(.top, 2)
                    }
                }

                Spacer(minLength: 0)

                if locked {
                    ProBadge()
                        .padding(.top, 6)
                } else {
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.hgDim)
                        .padding(.top, 8)
                }
            }
            .padding(13)
            .background(Color.hgCard, in: .rect(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(note.isCompleted ? Color.hgGreen.opacity(0.35) : Color.hgLine, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
