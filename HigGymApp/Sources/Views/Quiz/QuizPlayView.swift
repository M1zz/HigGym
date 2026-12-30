import SwiftUI
import LeeoKit

struct QuizPlayView: View {
    @Bindable var session: QuizSession
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var progress
    @State private var presentedLab: LabID?
    /// '동작 줄이기'를 켠 사람에게는 해설이 아래에서 밀려 올라오지 않고 제자리에서 나타난다.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var stepAnimation: Animation? { reduceMotion ? nil : .snappy(duration: 0.2) }

    /// 채점한 순간의 결과 - 손에 맞았는지 틀렸는지를 알려 주는 진동의 방아쇠.
    private var answerFeedback: SensoryFeedback? {
        guard let selection = session.selection, let question = session.current else { return nil }
        return selection == question.answerIndex ? .success : .error
    }

    var body: some View {
        NavigationStack {
            Group {
                if session.questions.isEmpty {
                    empty
                } else if let question = session.current {
                    playing(question)
                } else {
                    QuizResultView(session: session, onClose: onClose)
                }
            }
            .background(Color.hgBackground)
            .navigationTitle(session.mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기", systemImage: "xmark") { onClose() }
                }
            }
        }
        .fullScreenCover(item: $presentedLab) { lab in labDestination(lab).arabicLayout() }
        .sensoryFeedback(trigger: session.selection) { _, _ in answerFeedback }
        .onChange(of: session.selection) { _, selection in
            // 해설 카드는 화면 아래에 생긴다. VoiceOver 사용자가 거기까지 가지 않아도 결과를 듣게 한다.
            guard selection != nil, let feedback = answerFeedback else { return }
            AccessibilityNotification.Announcement(
                feedback == .success ? String(localized: "정답입니다") : String(localized: "오답입니다")
            ).post()
        }
    }

    private var empty: some View {
        ContentUnavailableView(
            "복습할 문제가 없습니다",
            systemImage: "checkmark.circle",
            description: Text("틀린 문제가 생기면 여기 모입니다.")
        )
    }

    private func playing(_ question: Question) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ProgressView(value: session.progress)
                    .tint(.hgAccent)
                Text("\(session.index + 1) / \(session.questions.count)")
                    .font(.system(.footnote, design: .hgMono))
                    .foregroundStyle(.hgDim)
                    .leeoRolling(session.index)
            }
            .padding(.horizontal, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(question)
                    if let subject = question.subject {
                        subjectCard(subject)
                    }
                    options(question)
                    if session.isAnswered {
                        explanation(question)
                    }
                }
                .padding(18)
            }

            if session.isAnswered {
                nextButton
            }
        }
        .onAppear {
            if let choice = DebugLaunch.autoAnswer { session.select(choice, progress: progress) }
        }
    }

    private func header(_ question: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Pill(text: question.kind.label, color: kindColor(question.kind))
                Spacer()
            }
            MarkdownText(raw: question.prompt, font: .headline)
        }
    }

    private func kindColor(_ kind: Question.Kind) -> Color {
        switch kind {
        case .judgement:      .hgGreen
        case .whenMatch:      .hgAmber
        case .principleMatch: .hgAccent2
        case .scenario:       .hgAccent
        }
    }

    private func subjectCard(_ subject: String) -> some View {
        MarkdownText(raw: subject, font: .callout, color: .hgText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.hgCardHigh, in: .rect(cornerRadius: 14))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(.hgBrand)
                    .frame(width: 3)
                    .padding(.vertical, 10)
            }
    }

    @ViewBuilder
    private func options(_ question: Question) -> some View {
        if question.optionSources.count == question.options.count, !question.optionSources.isEmpty {
            mockupOptions(question)
        } else {
            VStack(spacing: 9) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, text in
                    Button {
                        withAnimation(stepAnimation) {
                            session.select(index, progress: progress)
                        }
                    } label: {
                        OptionRow(
                            text: text,
                            state: state(for: index, question: question)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(session.isAnswered)
                    // 틀린 보기를 골랐을 때만 그 보기를 살짝 흔든다.
                    .leeoShake(trigger: session.selection, when: session.selection == index && index != question.answerIndex)
                }
            }
        }
    }

    /// 배치를 묻는 문제는 글이 아니라 **그림**으로 고르는 게 맞다.
    private func mockupOptions(_ question: Question) -> some View {
        LazyVGrid(columns: [.init(.flexible(), spacing: 10), .init(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Array(question.optionSources.enumerated()), id: \.offset) { index, source in
                Button {
                    withAnimation(stepAnimation) {
                        session.select(index, progress: progress)
                    }
                } label: {
                    MockupOption(
                        entry: ContentStore.shared.entry(index: source),
                        title: question.options[index],
                        state: state(for: index, question: question),
                        revealed: session.isAnswered
                    )
                }
                .buttonStyle(.plain)
                .disabled(session.isAnswered)
                .leeoShake(trigger: session.selection, when: session.selection == index && index != question.answerIndex)
            }
        }
    }

    private func state(for index: Int, question: Question) -> OptionRow.State {
        guard let selection = session.selection else { return .idle }
        if index == question.answerIndex { return .correct }
        if index == selection { return .wrong }
        return .dimmed
    }

    private func explanation(_ question: Question) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            let isCorrect = session.selection == question.answerIndex

            HStack(spacing: 8) {
                Image(systemName: isCorrect ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(isCorrect ? .hgGreen : .hgRed)
                Text(isCorrect ? "정답" : "오답")
                    .font(.callout.weight(.bold))
                    .foregroundStyle(isCorrect ? .hgGreen : .hgRed)
                Spacer()
            }

            MarkdownText(raw: question.explanation, font: .subheadline, color: .hgText)

            HStack(spacing: 6) {
                Image(systemName: "book.closed")
                    .font(.caption)
                Text("\(question.sourceIndex) \(question.sourceTitle)")
                    .font(.footnote)
            }
            .foregroundStyle(.hgDim)

            if let lab = question.lab {
                Button {
                    onClose()
                    presentedLab = lab
                } label: {
                    Label("\(lab.title)에서 직접 확인하기", systemImage: "hammer.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.hgAccent.opacity(0.14), in: .rect(cornerRadius: 11))
                        .foregroundStyle(.hgAccent)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color.hgCard, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.hgLine, lineWidth: 1))
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
    }

    private var nextButton: some View {
        Button {
            withAnimation(stepAnimation) { session.advance() }
        } label: {
            Text(session.index == session.questions.count - 1 ? "결과 보기" : "다음 문제")
                .font(.callout.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(.hgBrand, in: .rect(cornerRadius: 14))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .padding(18)
        .hgBarBackground()
    }
}

/// 그림으로 고르는 보기 - 문서의 프리뷰가 그대로 선택지가 된다.
private struct MockupOption: View {
    let entry: Entry?
    let title: String
    let state: OptionRow.State
    let revealed: Bool

    /// 설정 ▸ 손쉬운 사용 ▸ '색상 없이 구별'. 정답·오답이 테두리 색으로만 갈리지 않게 표시를 얹는다.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private var tint: Color {
        switch state {
        case .correct: .hgGreen
        case .wrong:   .hgRed
        default:       .hgLine
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            if let entry {
                MockupView(nodes: entry.mockup, scale: 0.66)
                    .frame(width: MockupStyle.phoneSize.width * 0.66)
            }

            // 이름을 먼저 읽으면 그림을 보지 않게 되므로 채점 후에만 밝힌다.
            Text(revealed ? title : (entry?.index ?? ""))
                .font(.system(.caption, design: revealed ? .default : .hgMono, weight: revealed ? .semibold : .regular))
                .foregroundStyle(revealed ? Color.hgText : Color.hgDim)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(10)
        .background(
            (state == .correct ? Color.hgGreen.opacity(0.1)
             : state == .wrong ? Color.hgRed.opacity(0.1)
             : Color.hgCard),
            in: .rect(cornerRadius: 14)
        )
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(tint.opacity(0.55), lineWidth: differentiateWithoutColor && state != .idle && state != .dimmed ? 2.5 : 1))
        .overlay(alignment: .topTrailing) {
            if differentiateWithoutColor, let mark {
                Image(systemName: mark)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white, tint)
                    .padding(6)
                    .accessibilityHidden(true)
            }
        }
        .opacity(state == .dimmed ? 0.5 : 1)
        // 그림을 눈으로 볼 수 없으면 고를 길이 없다. VoiceOver 에는 처음부터 이름으로 보기를 준다.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(state.spoken ?? "")
    }

    /// 색 대신 모양으로 말하는 표시 - 정답은 체크, 내가 고른 오답은 엑스.
    private var mark: String? {
        switch state {
        case .correct: "checkmark.circle.fill"
        case .wrong:   "xmark.circle.fill"
        default:       nil
        }
    }
}

struct OptionRow: View {
    enum State {
        case idle, correct, wrong, dimmed

        /// VoiceOver 가 보기 뒤에 읽는 채점 결과.
        var spoken: String? {
            switch self {
            case .correct: String(localized: "정답")
            case .wrong:   String(localized: "오답")
            default:       nil
            }
        }
    }

    let text: String
    let state: State

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: symbol)
                .font(.callout)
                .foregroundStyle(tint)
                .padding(.top, 1)

            MarkdownText(raw: text, font: .callout, color: state == .dimmed ? .hgDim : .hgText)

            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: .rect(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(tint.opacity(borderOpacity), lineWidth: 1))
        .opacity(state == .dimmed ? 0.55 : 1)
        // 채점 결과가 색과 아이콘으로만 보이지 않게 말로도 붙인다.
        .accessibilityValue(state.spoken ?? "")
    }

    private var symbol: String {
        switch state {
        case .idle:    "circle"
        case .correct: "checkmark.circle.fill"
        case .wrong:   "xmark.circle.fill"
        case .dimmed:  "circle"
        }
    }

    private var tint: Color {
        switch state {
        case .idle:    .hgDim
        case .correct: .hgGreen
        case .wrong:   .hgRed
        case .dimmed:  .hgLine
        }
    }

    private var background: Color {
        switch state {
        case .correct: Color.hgGreen.opacity(0.1)
        case .wrong:   Color.hgRed.opacity(0.1)
        default:       Color.hgCard
        }
    }

    private var borderOpacity: Double {
        switch state {
        case .idle, .dimmed: 0.5
        default:             0.4
        }
    }
}
