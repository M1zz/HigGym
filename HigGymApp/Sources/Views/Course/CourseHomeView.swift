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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    intro
                    resumeCard

                    SectionLabel(String(localized: "\(Lesson.all.count)편", locale: HGLanguage.locale), accent: .hgAccent)
                    ForEach(Lesson.all) { lesson in
                        LessonRow(lesson: lesson, note: notebook.note(for: lesson),
                                  locked: !pro.allows(.lesson(id: lesson.id))) {
                            playing = lesson
                        }
                    }

                    footnote
                }
                .padding(18)
            }
            .background(Color.hgBackground)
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
        .fullScreenCover(item: $playing) { lesson in Group {
            // 잠긴 편이면 그 자리에 결제 화면이 뜨고, 결제하면 같은 자리에서 레슨이 열린다.
            ProGate(feature: .lesson(id: lesson.id), onClose: { playing = nil }) {
                LessonPlayerView(lesson: lesson) { playing = nil }
            }
            .coverConfined()
        }.arabicLayout() }
    }

    private var intro: some View {
        Text("한 편에 결정 하나입니다. **직접 써보고 → 느낀 것을 적고 → 이유를 확인하고 → 어긴 화면과 비교하고 → 배운 것을 남깁니다.** 쓰는 칸이 있어야 남기 때문에 순서를 건너뛸 수 없게 두었습니다.")
            .font(.subheadline)
            .foregroundStyle(.hgMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                HStack {
                    Text(done == 0 ? "아직 시작 전입니다" : "\(done) / \(total) 편 마침")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(done == 0 ? .hgDim : .hgText)
                    Spacer()
                    if done > 0 {
                        Text("\(Int(Double(done) / Double(total) * 100))%")
                            .font(.system(.subheadline, design: .hgMono, weight: .bold))
                            .foregroundStyle(.hgAccent)
                    }
                }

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
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(.hgBrand, in: .rect(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(resumeTitle(done: done, next: next))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.hgText)
                            Text("\(next.number). \(next.title)")
                                .font(.footnote)
                                .foregroundStyle(.hgDim)
                                .lineLimit(2)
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

    /// 편수는 레슨 목록에서 센다 — 레슨을 더해도 글이 따라온다.
    private var footnote: some View {
        let total = Lesson.all.count
        let fromApp = Lesson.sampleAppCount
        return Text("\(1)–\(fromApp)편은 같은 앱 한 벌에서 결정 하나씩을 뒤집습니다. \(fromApp + 1)–\(total)편은 그 앱으로는 볼 수 없는 것들로, 오버플로 순서 · 사진 위 가장자리 효과 · 큰 글씨에서의 잘림 · 배지 · 가짜 탭 같은 것입니다. 더 넓은 자료(항목 68 · 실수 100 · 원칙 7)는 **자료** 탭에 있습니다.")
            .font(.footnote)
            .foregroundStyle(.hgDim)
            .padding(.top, 4)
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
