import SwiftUI
import LeeoKit

/// 68개 항목 브라우저 - 앱의 기본 화면.
/// 각 항목은 문서와 똑같은 목업으로 먼저 보여주고, 설명은 그 그림에 붙는다.
struct EntriesHomeView: View {
    /// 자료 탭에서 전체 화면으로 열릴 때의 출구. 탭 안에 있을 때는 nil.
    var onClose: (() -> Void)?

    @Environment(Router.self) private var router
    private let store = ContentStore.shared

    @State private var query = ""

    private var visibleChapters: [ChapterInfo] {
        store.chapters.filter { chapter in
            query.isEmpty || !entries(in: chapter.number).isEmpty
        }
    }

    private func entries(in chapter: Int) -> [Entry] {
        let all = store.entries(chapter: chapter)
        guard !query.isEmpty else { return all }
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.summary.localizedCaseInsensitiveContains(query)
                || $0.when.localizedCaseInsensitiveContains(query)
                || $0.index.contains(query)
        }
    }

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.entryPath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22, pinnedViews: [.sectionHeaders]) {

                    ForEach(visibleChapters) { chapter in
                        Section {
                            ForEach(sections(in: chapter.number), id: \.self) { section in
                                sectionBlock(section, chapter: chapter.number)
                            }
                        } header: {
                            ChapterHeader(chapter: chapter)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .background(Color.hgBackground)
            .navigationTitle("항목")
            .toolbar {
                if let onClose {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("닫기", systemImage: "xmark", action: onClose)
                    }
                }
            }
            .searchable(text: $query, prompt: "항목·상황 검색")
            .navigationDestination(for: Entry.self) { EntryDestination(entry: $0) }
            .navigationDestination(for: Mistake.self) { MistakeDetailView(mistake: $0) }
            .navigationDestination(for: MistakeStoryRoute.self) { MistakeStoryView(mistake: $0.mistake) }
            .task {
                if let index = DebugLaunch.entryIndex, let entry = store.entry(index: index) {
                    router.entryPath = NavigationPath([entry])
                }
            }
        }
    }

    private func sections(in chapter: Int) -> [String] {
        var seen: [String] = []
        for entry in entries(in: chapter) where !seen.contains(entry.section) {
            seen.append(entry.section)
        }
        return seen
    }

    @ViewBuilder
    private func sectionBlock(_ section: String, chapter: Int) -> some View {
        let items = entries(in: chapter).filter { $0.section == section }

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(section)
                    .font(.system(.footnote, design: .hgMono, weight: .bold))
                    .foregroundStyle(.hgAccent)
                Text(items.first?.sectionTitle ?? "")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.hgText)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(items) { entry in
                        NavigationLink(value: entry) {
                            EntryThumbnail(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .leeoPeekItem()
                    }
                }
                .padding(.vertical, 2)
                .scrollTargetLayout()
            }
            // 화면 밖 암시: 가장자리에 걸친 다음 목업이 옅게 보이고 카드마다 멈춘다 (여백은 그대로 0)
            .leeoPeek(0)
        }
    }
}

private struct ChapterHeader: View {
    let chapter: ChapterInfo

    var body: some View {
        HStack(spacing: 10) {
            Text("\(chapter.number)")
                .font(.system(.subheadline, design: .hgMono, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.hgBrand, in: .rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 1) {
                Text(chapter.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.hgText)
                Text(chapter.subtitle)
                    .font(.caption)
                    .foregroundStyle(.hgDim)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.vertical, 8)
        .background(Color.hgBackground)
    }
}

/// 목록에서도 목업이 먼저 보인다 - 제목보다 그림이 항목을 구분해준다.
private struct EntryThumbnail: View {
    let entry: Entry
    @Environment(\.dynamicTypeSize) private var typeSize

    /// 이름 칸. 큰 글씨에서는 그림보다 넓게 - 그림 폭에 맞추면 낱말이 끊기고 잘린다.
    private var titleWidth: CGFloat {
        typeSize.isAccessibilitySize ? 220 : MockupStyle.phoneSize.width * 0.62
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MockupView(nodes: entry.mockup, scale: 0.62)
                .frame(width: MockupStyle.phoneSize.width * 0.62, alignment: .top)
                .clipped()

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.index)
                    .font(.system(.caption, design: .hgMono))
                    .foregroundStyle(.hgDim)
                Text(entry.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.hgText)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.leading)
            }
            .frame(width: titleWidth, alignment: .leading)
        }
    }
}
