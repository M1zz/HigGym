import SwiftUI
import LeeoKit

struct QuizResultView: View {
    let session: QuizSession
    let onClose: () -> Void
    @State private var presentedLab: LabID?
    @Environment(ProgressStore.self) private var progress
    @ObservedObject private var pro = HigGymPro.shared

    private var score: Double {
        session.results.isEmpty ? 0 : Double(session.correctCount) / Double(session.results.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                scoreCard
                    .leeoStagger(0)   // 컷의 호흡: 점수 → 다시 볼 항목 → 마치기
                // 한 판을 막 끝낸 자리. 이미 Pro 인 사람에게만 드물게 응원을 부탁한다(안 산 사람은 페이월이 맞는 길).
                if pro.hasPro, let tipJar = pro.tipJar {
                    LeeoTipAskSlot<HigGymSpec>(tipJar: tipJar,
                                               reached: HigGymTipMoments.reached(answered: progress.answeredCount))
                }
                if !wrongResults.isEmpty {
                    weakSpots
                        .leeoStagger(1)
                }
                Button {
                    onClose()
                } label: {
                    Text("마치기")
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.hgBrand, in: .rect(cornerRadius: 14))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .leeoStagger(2)
            }
            .padding(18)
        }
        .fullScreenCover(item: $presentedLab) { lab in labDestination(lab).arabicLayout() }
    }

    private var wrongResults: [(question: Question, correct: Bool)] {
        session.results.filter { !$0.correct }
    }

    private var scoreCard: some View {
        VStack(spacing: 10) {
            Text("\(session.correctCount) / \(session.results.count)")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(score >= 0.7 ? .hgGreen : .hgAmber)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.hgMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.hgCard, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.hgLine, lineWidth: 1))
    }

    private var message: String {
        switch score {
        case 1:         String(localized: "전부 맞혔습니다. 다른 유형으로 넘어가 보세요.")
        case 0.7...:    String(localized: "기준이 잡혀 있습니다. 틀린 항목만 실습으로 확인해보세요.")
        case 0.4..<0.7: String(localized: "판단은 서지만 근거가 흔들립니다. 아래 항목의 본문을 다시 보세요.")
        default:        String(localized: "괜찮습니다, 원칙 7개부터 다시 훑는 것을 권합니다.")
        }
    }

    private var weakSpots: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(String(localized: "다시 볼 항목"), accent: .hgRed)

            ForEach(wrongResults, id: \.question.id) { result in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Pill(text: result.question.sourceIndex, color: .hgRed)
                        Text(result.question.sourceTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.hgText)
                        Spacer()
                    }
                    MarkdownText(
                        raw: result.question.explanation,
                        font: .footnote,
                        color: .hgMuted
                    )
                    if let lab = result.question.lab {
                        Button {
                            onClose()
                            presentedLab = lab
                        } label: {
                            Label(lab.title, systemImage: "hammer.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.hgAccent)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.hgCard, in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hgLine, lineWidth: 1))
            }
        }
    }
}

// MARK: - 응원 부탁의 순간

/// 이 앱이 그 사람에게 도움이 됐다는 숫자: 지금까지 푼 문제 수(`ProgressStore.answeredCount`).
enum HigGymTipMoments {
    /// 큰 것부터.
    static let answered = [500, 200, 50]

    static func reached(answered count: Int) -> [LeeoTipMoment] {
        answered.filter { count >= $0 }.map { threshold in
            LeeoTipMoment(id: "answered.\(threshold)",
                          message: String(localized: "지금까지 문제 \(count)개를 풀었어요",
                                          comment: "Tip ask card: total quiz questions answered so far"))
        }
    }
}
