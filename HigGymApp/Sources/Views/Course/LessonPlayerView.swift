import SwiftUI
import TipKit
import LeeoKit

/// 레슨 한 편을 다섯 단계로 진행하는 화면.
///
/// 순서가 중요하다. **먼저 써보게 하고, 답을 보기 전에 쓰게 한다.** 답을 먼저 보면
/// "알고 있었다"고 느끼고 넘어가지만, 자기 문장으로 써본 뒤에 답을 보면 어긋난 지점이 남는다.
struct LessonPlayerView: View {
    let lesson: Lesson
    let onClose: () -> Void

    @Environment(NotebookStore.self) private var notebook

    @State private var step = Step.use
    @State private var impression = ""
    @State private var takeaway = ""
    @State private var showReference = false
    private let referenceTip = LessonReferenceTip()
    /// '동작 줄이기'를 켠 사람에게는 단계 표시가 미끄러지지 않고 바로 바뀐다.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var stepAnimation: Animation? { reduceMotion ? nil : .snappy(duration: 0.2) }

    enum Step: Int, CaseIterable, Identifiable {
        case use, write, reveal, compare, takeaway
        var id: Int { rawValue }

        var title: String {
            switch self {
            case .use:      String(localized: "써보기")
            case .write:    String(localized: "적어보기")
            case .reveal:   String(localized: "이유 확인")
            case .compare:  String(localized: "비교")
            case .takeaway: String(localized: "배운 것")
            }
        }
        var symbol: String {
            switch self {
            case .use:      "hand.tap"
            case .write:    "square.and.pencil"
            case .reveal:   "lightbulb"
            case .compare:  "arrow.left.arrow.right"
            case .takeaway: "checkmark.seal"
            }
        }
        /// 화면 전체를 써야 하는 단계 - 앱을 실제 크기로 보여준다.
        var isFullBleed: Bool { self == .use || self == .compare }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 머리 · 발은 시스템 막대처럼 어느 크기에서 멈춘다. 끝까지 키우면 둘이 화면을 다 차지해
            // 정작 실습 화면과 쓰는 칸이 남지 않는다.
            header
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)

            Group {
                switch step {
                case .use:      useStep
                case .write:    writeStep
                case .reveal:   revealStep
                case .compare:  compareStep
                case .takeaway: takeawayStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            footer
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .background(Color.hgBackground)
        .onAppear {
            let note = notebook.note(for: lesson)
            impression = note.impression
            takeaway = note.takeaway
            step = Step(rawValue: notebook.resumeStep(for: lesson)) ?? .use
            if let raw = DebugLaunch.lessonStep, let target = Step(rawValue: raw) { step = target }
            HigGymFunnel.reach(.lessonStarted)
        }
        .onChange(of: step) { _, _ in save() }
        // 단계를 넘길 때 손에 작은 마디를 준다 - 다섯 단계 중 어디까지 왔는지 몸으로도 안다.
        .sensoryFeedback(.selection, trigger: step)
        .sheet(isPresented: $showReference) { Group {
            LessonReferenceSheet(lesson: lesson)
        }.arabicLayout() }
    }

    private func save() {
        var note = notebook.note(for: lesson)
        note.impression = impression
        note.takeaway = takeaway
        notebook.write(note, for: lesson)
        notebook.markPosition(lesson, step: step.rawValue)
    }

    // MARK: 머리 - 지금 어느 단계인가

    private var header: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Button {
                    save()
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.hgMuted)
                        .frame(width: 30, height: 30)
                        .background(Color.hgCard, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("닫기")
                .accessibilityHint("쓴 글을 저장하고 레슨을 닫습니다")
                .accessibilityInputLabels([Text("닫기"), Text("레슨 닫기")])

                VStack(alignment: .leading, spacing: 1) {
                    // 제목은 줄을 바꿔서라도 끝까지 보인다 (큰 글자에서 '…'로 자르지 않는다)
                    Text("\(lesson.number). \(lesson.title)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.hgText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(lesson.subtitle)
                        .font(.caption)
                        .foregroundStyle(.hgDim)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Button {
                    referenceTip.invalidate(reason: .actionPerformed)
                    showReference = true
                } label: {
                    Image(systemName: "book")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.hgAccent)
                        .frame(width: 30, height: 30)
                        .background(Color.hgCard, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("근거 본문 보기")
                .accessibilityInputLabels([Text("근거"), Text("근거 본문"), Text("책")])
                .popoverTip(referenceTip, arrowEdge: .top)
            }

            // 알약 줄에 단계 이름까지 들어가지 않으면(큰 글자) 이름을 알약 밖 아래 줄로 내린다.
            // 알약 안에서 줄을 바꾸면 이름이 한 글자씩 세로로 쌓인다.
            ViewThatFits(in: .horizontal) {
                stepPills(namesCurrent: true)
                VStack(alignment: .leading, spacing: 6) {
                    stepPills(namesCurrent: false)
                    Text(step.title)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.hgAccent)
                }
            }
            // 아이콘 다섯 개를 하나씩 읽히지 않고 "지금 몇 번째 단계인가" 한 줄로 읽는다.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("진행 단계")
            .accessibilityValue("\(Step.allCases.count)단계 중 \(step.rawValue + 1)단계, \(step.title)")
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private func stepPills(namesCurrent: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(Step.allCases) { item in
                let done = item.rawValue < step.rawValue
                let now = item == step
                HStack(spacing: 4) {
                    Image(systemName: done ? "checkmark" : item.symbol)
                        .font(.caption.weight(.bold))
                    if now && namesCurrent {
                        Text(item.title)
                            .font(.caption.weight(.bold))
                            .fixedSize()
                    }
                }
                .foregroundStyle(now ? .white : (done ? .hgGreen : .hgDim))
                .padding(.horizontal, now ? 9 : 7)
                .padding(.vertical, 5)
                .background(
                    now ? AnyShapeStyle(.hgBrand) : AnyShapeStyle(Color.hgCard),
                    in: .capsule
                )
                .animation(stepAnimation, value: step)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: ① 써보기

    private var useStep: some View {
        VStack(spacing: 0) {
            taskCard

            practiceScreen
                #if targetEnvironment(macCatalyst)
                // Mac 에서는 아이폰 한 대로 세운다. 테두리는 베젤이 대신한다.
                .phoneStaged()
                #else
                .clipShape(.rect(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.hgLine, lineWidth: 1))
                #endif
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
        }
    }

    /// ① 에서 만져볼 화면은 **어긴 쪽**이다.
    ///
    /// 고친 화면을 먼저 쥐여주면 만족스러운 경험만 하고 지나간다 - 느낄 마찰이 없으니
    /// "무엇을 느꼈나"라는 질문도 헛돈다. 잘못된 쪽을 먼저 겪어야 몸이 먼저 알아채고,
    /// 그 어긋남을 자기 문장으로 쓴 다음에 이유를 보게 된다. 어느 쪽인지는 ③ 에서 밝힌다.
    @ViewBuilder
    private var practiceScreen: some View {
        switch lesson.source {
        case .sampleApp(let knob): knob.surface(NoteAppConfig.recommended.flipping(knob))
        case .pair(let pair):      pair.view(broken: true)
        }
    }

    private var taskCard: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "hand.tap.fill")
                .font(.footnote)
                .foregroundStyle(.hgAmber)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("해볼 것")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.hgAmber)
                // 할 일은 잘리지 않는다 - 모자라는 자리는 아래 실습 화면이 내준다
                MarkdownText(raw: lesson.task, font: .subheadline, color: .hgText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("lesson.task")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.hgAmber.opacity(0.1), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hgAmber.opacity(0.3), lineWidth: 1))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    // MARK: ② 적어보기

    private var writeStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                questionCard

                LessonEditor(
                    text: $impression,
                    label: Step.write.title,
                    placeholder: lesson.placeholder,
                    minHeight: 190
                )

                Text("정답을 맞히는 칸이 아닙니다. 방금 손으로 겪은 것을 그대로 적으면 됩니다. **아무 이상 없었다면 그렇게 적어도 됩니다**, 못 느끼고 지나가는 것이 어디인지가 다음 단계에서 더 중요해집니다.")
                    .font(.footnote)
                    .foregroundStyle(.hgDim)
            }
            .padding(16)
        }
        // 쓰다가 아래 안내를 보려고 끌어내리면 자판이 따라 내려간다 - 자판에 가려 읽지 못하는 일이 없게.
        .scrollDismissesKeyboard(.interactively)
    }

    private var questionCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("질문", systemImage: "questionmark.circle")
                .font(.caption.weight(.bold))
                .foregroundStyle(.hgAccent2)
            MarkdownText(raw: lesson.question, font: .callout, color: .hgText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.hgAccent2.opacity(0.07), in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hgAccent2.opacity(0.25), lineWidth: 1))
    }

    // MARK: ③ 이유 확인 - 내가 쓴 것과 나란히

    private var revealStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                revealBanner

                if !impression.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("내가 쓴 것", systemImage: "person.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.hgDim)
                        Text(impression)
                            .font(.subheadline)
                            .foregroundStyle(.hgText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .background(Color.hgFill, in: .rect(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hgLine, lineWidth: 1))
                }

                block("이 앱이 한 결정", lesson.decision, .hgAccent, "checkmark.circle")
                block("왜 그렇게 했나", lesson.why, .hgAccent2, "lightbulb")
                block("뒤집으면", lesson.ifFlipped, .hgRed, "exclamationmark.triangle")

                HStack(spacing: 6) {
                    Text("근거")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.hgDim)
                    ForEach(lesson.sources, id: \.self) { Pill(text: $0) }
                    Spacer()
                }
            }
            .padding(16)
        }
    }

    /// 앞 단계에서 만진 화면이 어느 쪽이었는지 여기서 밝힌다. 밝히지 않으면
    /// 학습자는 자기가 겪은 불편을 자기 탓으로 돌린 채 넘어간다.
    private var revealBanner: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "xmark.octagon.fill")
                .font(.subheadline)
                .foregroundStyle(.hgRed)
                .padding(.top, 1)
            Text("방금 만진 화면은 **어긴 쪽**이었습니다. 이상한 데가 있었다면 그건 이것 때문입니다.")
                .font(.subheadline)
                .foregroundStyle(.hgText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13)
        .background(Color.hgRed.opacity(0.08), in: .rect(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.hgRed.opacity(0.28), lineWidth: 1))
    }

    private func block(_ title: LocalizedStringKey, _ body: String, _ tint: Color, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
            MarkdownText(raw: body, font: .subheadline, color: .hgText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(tint.opacity(0.06), in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(tint.opacity(0.22), lineWidth: 1))
    }

    // MARK: ④ 비교

    @ViewBuilder
    private var compareStep: some View {
        switch lesson.source {
        case .sampleApp(let knob):
            ABCompareView(knob: knob, diff: lesson.diff, startOnFixed: true)
        case .pair(let pair):
            ABCompareView(
                diff: lesson.diff,
                startOnFixed: true,
                broken: { pair.view(broken: true) },
                fixed: { pair.view(broken: false) }
            )
        }
    }

    // MARK: ⑤ 배운 것

    private var takeawayStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Label("이 레슨에서 배운 것", systemImage: "checkmark.seal")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.hgGreen)
                    Text("다음에 같은 상황을 만났을 때 꺼내 쓸 수 있는 문장으로 적어보세요. 남긴 글은 **노트** 탭에 쌓입니다.")
                        .font(.subheadline)
                        .foregroundStyle(.hgMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.hgGreen.opacity(0.07), in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hgGreen.opacity(0.25), lineWidth: 1))

                LessonEditor(
                    text: $takeaway,
                    label: Step.takeaway.title,
                    placeholder: String(localized: "예: 자리를 정할 땐 중요도가 아니라 하루에 몇 번 누르는지를 먼저 센다."),
                    minHeight: 160
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("이 레슨의 기준")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.hgDim)
                    MarkdownText(raw: lesson.why, font: .footnote, color: .hgDim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: 발 - 다음으로

    private var footer: some View {
        HStack(spacing: 10) {
            if step != .use {
                Button {
                    withAnimation(stepAnimation) {
                        step = Step(rawValue: step.rawValue - 1) ?? .use
                    }
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.hgMuted)
                        .frame(width: 46, height: 46)
                        .background(Color.hgCard, in: .rect(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("이전 단계")
                .accessibilityInputLabels([Text("이전"), Text("뒤로")])
            }

            Button {
                if step == .takeaway {
                    save()
                    notebook.complete(lesson)
                    // 한 편을 끝까지 마친 순간 - 만족도 질문(리뷰 요청)의 근거로 센다.
                    LeeoEngagement.shared.registerSignificantEvent()
                    HigGymFunnel.reach(.lessonCompleted)
                    // 화면이 닫히며 노트 탭에 글이 쌓인다 - 눈으로 못 보는 사람에게도 알린다.
                    AccessibilityNotification.Announcement(
                        String(localized: "레슨을 마쳤습니다. 쓴 글은 노트 탭에 모였습니다.")
                    ).post()
                    onClose()
                } else {
                    withAnimation(stepAnimation) {
                        step = Step(rawValue: step.rawValue + 1) ?? .takeaway
                    }
                }
            } label: {
                // 단추 글은 잘리지 않게 제 높이를 지킨다: 모자라는 자리는 위 본문(스크롤)이 내준다.
                Text(nextLabel)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(.hgBrand, in: .rect(cornerRadius: 13))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("lesson.next")
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private var nextLabel: String {
        switch step {
        case .use:      String(localized: "다 해봤어요")
        case .write:    impression.isEmpty ? String(localized: "건너뛰고 이유 보기") : String(localized: "이유 확인하기")
        case .reveal:   String(localized: "어긴 화면과 비교하기")
        case .compare:  String(localized: "배운 것 적기")
        case .takeaway: String(localized: "이 레슨 마치기")
        }
    }
}

// MARK: - 글 쓰는 칸

/// 레슨에서 쓰는 입력칸. 비어 있을 때 예시를 흐리게 깔아 무엇을 쓰라는 건지 알려준다.
private struct LessonEditor: View {
    @Binding var text: String
    /// VoiceOver·음성 명령이 부르는 칸 이름. 깔린 예시는 이름이 아니라 힌트로 읽힌다.
    let label: String
    let placeholder: String
    var minHeight: CGFloat = 160

    @FocusState private var focused: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(.subheadline)
                    .foregroundStyle(.hgDim)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextEditor(text: $text)
                .font(.callout)
                .foregroundStyle(.hgText)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .focused($focused)
                .accessibilityLabel(label)
                .accessibilityHint(placeholder)
        }
        .frame(minHeight: minHeight)
        .background(Color.hgCard, in: .rect(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(focused ? Color.hgAccent : Color.hgLine, lineWidth: focused ? 2 : 1)
        )
        .toolbar {
            if focused {
                ToolbarItem(placement: .keyboard) {
                    HStack {
                        Spacer()
                        Button("완료") { focused = false }
                            .font(.callout.weight(.semibold))
                    }
                }
            }
        }
    }
}

// MARK: - 근거 자료

/// 레슨 중에 본문 항목을 꺼내 볼 수 있게 - 참고 자료는 흐름을 끊지 않고 옆에서 열린다.
private struct LessonReferenceSheet: View {
    let lesson: Lesson

    @Environment(\.dismiss) private var dismiss
    private let store = ContentStore.shared

    private var entries: [Entry] {
        lesson.sources.compactMap { index in
            (store.entries + store.principles).first { $0.index == index }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 7) {
                                Pill(text: entry.index)
                                Text(entry.title)
                                    .font(.callout.weight(.bold))
                                    .foregroundStyle(.hgText)
                            }
                            MarkdownText(raw: entry.summary, font: .subheadline, color: .hgMuted)
                            if !entry.why.isEmpty {
                                MarkdownText(raw: entry.why, font: .subheadline, color: .hgText)
                            } else if !entry.criterion.isEmpty {
                                MarkdownText(raw: entry.criterion, font: .subheadline, color: .hgText)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Color.hgCard, in: .rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hgLine, lineWidth: 1))
                    }
                }
                .padding(16)
            }
            .background(Color.hgBackground)
            .navigationTitle("근거 본문")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
