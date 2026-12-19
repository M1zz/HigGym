import SwiftUI
import WidgetKit

@main
struct HigGymWidgets: WidgetBundle {
    var body: some Widget { NextLessonWidget() }
}

/// 오늘의 레슨 한 칸: 다음에 할 레슨과 어디까지 왔는지. 누르면 그 레슨이 열린다. 무료.
struct NextLessonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: LessonSnapshot.widgetKind, provider: Provider()) { entry in
            NextLessonView(lesson: entry.lesson)
                .containerBackground(.background, for: .widget)
                .widgetURL(LessonSnapshot.url)
        }
        .configurationDisplayName("다음 레슨")
        .description("다음에 할 레슨을 알려 줍니다. 하다 만 레슨이 있으면 그 레슨입니다.")
        .supportedFamilies(Self.families)
    }

    private static var families: [WidgetFamily] {
        #if targetEnvironment(macCatalyst)
        [.systemSmall, .systemMedium]
        #else
        [.systemSmall, .systemMedium, .accessoryRectangular]
        #endif
    }
}

struct LessonEntry: TimelineEntry {
    let date: Date
    let lesson: LessonSnapshot?
}

/// 앱이 새로 쓸 때만 바뀌므로 스스로 다시 그릴 때를 정하지 않는다.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> LessonEntry { LessonEntry(date: .now, lesson: nil) }

    func getSnapshot(in context: Context, completion: @escaping (LessonEntry) -> Void) {
        completion(LessonEntry(date: .now, lesson: .load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LessonEntry>) -> Void) {
        completion(Timeline(entries: [LessonEntry(date: .now, lesson: .load())], policy: .never))
    }
}

private struct NextLessonView: View {
    let lesson: LessonSnapshot?
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 1) {
                heading
                title.font(.headline).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                heading.foregroundStyle(Color.accentColor)
                title.font(.headline).minimumScaleFactor(0.8)
                if family == .systemMedium, let subtitle = lesson?.subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if let lesson {
                    Gauge(value: Double(lesson.done), in: 0...Double(max(lesson.total, 1))) {
                        EmptyView()
                    } currentValueLabel: {
                        Text(verbatim: "\(lesson.done)/\(lesson.total)")
                    }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(.accentColor)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private var heading: some View {
        Label("다음 레슨", systemImage: "graduationcap.fill")
            .font(.caption.weight(.bold))
            .lineLimit(1)
    }

    /// 앱을 아직 열지 않았으면 이어서 하기, 다 마쳤으면 마쳤다고 말한다.
    private var title: Text {
        guard let lesson else { return Text("이어서 학습하기") }
        guard let title = lesson.title else { return Text("레슨 \(lesson.total)편을 모두 마쳤어요.") }
        return Text(verbatim: "\(lesson.number). \(title)")
    }
}
