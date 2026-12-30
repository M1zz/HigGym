import SwiftUI
import StoreKit
import LeeoKit

/// 설정 - 학습 화면 오른쪽 위 톱니바퀴에서 연다.
///
/// 이 앱은 바꿀 설정이 거의 없다. 그래서 여기는 **말을 거는 곳**이다:
/// 앱 안에서 의견 보내기 · 리뷰 남기기 · 메일과 인스타그램 문의 · 사용법 다시 보기.
struct SettingsView: View {
    @State private var showsOnboarding = false
    @State private var showsWhatsNew = false
    @State private var showsPaywall = false
    @State private var managesSubscription = false
    @ObservedObject private var pro = HigGymPro.shared

    var body: some View {
        List {
            planSection

            // 정한 요일 · 시각에 다음 레슨 알림, 무료 (→ ComebackReminder.swift)
            Section {
                ComebackReminderRows(title: "레슨 알림")
            }

            Section {
                Button {
                    showsOnboarding = true
                } label: {
                    Label("사용법 다시 보기", systemImage: "questionmark.circle")
                }
                Button {
                    showsWhatsNew = true
                } label: {
                    Label("새로운 기능", systemImage: "sparkles")
                }
            } header: {
                Text("앱 사용")
            }

            Section {
                // 의견 보내기(앱 안 피드백) · 받은 답장 · 리뷰 남기기 · 개인정보처리방침 · 지원 페이지 · 버전
                LeeoSupportSection<HigGymSpec>(showFamily: false)
                LeeoShareAppLink<HigGymSpec>()
                // 앞으로 만들 기능, 원본은 App/HigGymRoadmap.swift
                NavigationLink(LeeoRoadmapText.entry) { RoadmapScreen() }
                Link(destination: HigGymSpec.instagramURL) {
                    Label("인스타그램에서 소식 보기", systemImage: "camera")
                }
            } header: {
                Text("지원")
            }

            Section {
                // 같은 개발자가 만든 다른 앱 - 이 앱 자신은 목록에서 빠진다(appStoreID 대조).
                LeeoFamilySettingsRow<HigGymSpec>()
            }

        }
        // 피사계 심도: 새로운 기능 · 요금제 시트가 뜬 동안 설정 목록이 뒤로 물러난다
        .leeoDepth(showsWhatsNew || showsPaywall)
        .navigationTitle("설정")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showsOnboarding) { Group {
            HigGymOnboardingView { _ in showsOnboarding = false }
                .coverConfined()
        }.arabicLayout() }
        .sheet(isPresented: $showsWhatsNew) { Group {
            WhatsNewView { showsWhatsNew = false }
        }.arabicLayout() }
        .sheet(isPresented: $showsPaywall) { Group {
            HigGymPaywallView()
        }.arabicLayout() }
        .manageSubscriptionsSheet(isPresented: $managesSubscription)
    }

    /// 요금제 · 응원 · 선물을 맨 위 한 칸에. 복원은 칸 끝에 (결제 화면 밖에서도 찾을 수 있어야 한다, 심사 요건).
    private var planSection: some View {
        Section {
            proRows
            // 개발자 응원하기 - 팁 상품이 App Store 에서 와야 줄이 선다.
            if let tipJar = pro.tipJar {
                LeeoTipJarLink<HigGymSpec>(tipJar: tipJar)
            }
            // Pro 선물 보내기 · 받은 코드 넣기
            if let gift = pro.gift, let last = pro.gifts.last {
                GiftRows(gift: gift, last: last, gifts: pro.gifts, isPro: pro.hasPro)
            }
            if !pro.hasPro { restoreRow }
        } header: {
            Text(LeeoTipText.planSection)
        }
    }

    /// Pro 상태 한 줄(쓰는 중이면 구독 관리, 아니면 결제 화면으로 가는 줄).
    @ViewBuilder
    private var proRows: some View {
        if pro.hasPro {
            // 산 사람은 눌러서 내 회원 카드로 들어간다
            LeeoPlanLink<HigGymSpec>(.higGymPro) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pro 사용 중")
                            .foregroundStyle(.hgText)
                        Text(pro.isGrandfathered
                             ? "처음부터 함께해 주셔서 모든 기능을 평생 그대로 씁니다."
                             : pro.isSubscriber
                                ? "구독으로 모든 레슨과 자료가 열려 있습니다."
                                : "모든 레슨과 자료가 열려 있습니다.")
                            .font(.footnote)
                            .foregroundStyle(.hgMuted)
                    }
                } icon: {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.hgGreen)
                }
            } plans: {
                HigGymPaywallView()
            }
            if pro.isSubscriber {
                Button {
                    managesSubscription = true
                } label: {
                    Label("구독 관리", systemImage: "creditcard")
                }
            }
        } else {
            Button {
                showsPaywall = true
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pro로 모두 열기")
                            .foregroundStyle(.hgText)
                        Text("레슨 \(Lesson.all.count)편, 실수 \(MistakeStore.shared.mistakes.count)편, 실습실, 퀴즈 전부. 주간 · 월간 구독 또는 평생 이용권.")
                            .font(.footnote)
                            .foregroundStyle(.hgMuted)
                    }
                } icon: {
                    Image(systemName: "lock.open.fill").foregroundStyle(.hgAccent2)
                }
            }
        }
    }

    private var restoreRow: some View {
        Button {
            Task { await pro.store.restore() }
        } label: {
            HStack {
                Label("구매 복원", systemImage: "arrow.clockwise")
                if pro.store.isRestoring {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(pro.store.isRestoring)
    }
}

// MARK: - 선물

/// 요금제 칸 안의 **선물** 줄(응원 아래). Pro 를 다른 사람에게 보내고(보내는 사람은 소모성 선물 상품을 산다),
/// 받은 코드는 여기서 넣는다. 받는 사람은 평생 이용권을 산 것과 같아진다(`HigGymSpec.monetization`).
///
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 상품을 만들기 전에 이 빌드가 나가도
///    눌러도 안 되는 줄은 보이지 않는다. 단, 이미 결제했거나 주고받은 선물이 있는 사람에게는 늘 보인다 -
///    상품을 못 불러온 날에도 코드를 다시 보거나 문의까지 갈 길이 있어야 한다.
/// ⚠️ 문구는 LeeoKit 카탈로그에 있다(`LeeoGiftText`) - 24개 언어가 이미 들어 있다.
/// 보내는 선물은 평생과 1개월을 한 화면에서 고른다(`LeeoGiftPickerView`).
/// ⚠️ 엔진(`LeeoGiftStore`)은 따로 관찰한다. 상품은 앱이 뜬 뒤에 오는데 `HigGymPro` 는 그 변화를 알리지 않는다.
///    첫 선물과 마지막 선물을 지켜본다. 상품은 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
private struct GiftRows: View {
    @ObservedObject var gift: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    let isPro: Bool
    @State private var showsSupport = false

    /// 보낼 수 있는 선물 - 판매가 열렸거나 보낸 · 보내는 중인 선물이 있는 것. 1개월이 먼저, 평생이 끝(처음 골라 둔 줄).
    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
            .sorted { ($0.config.term == .lifetime ? 1 : 0) < ($1.config.term == .lifetime ? 1 : 0) }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                // 선물이 안 되면 결제 번호·코드를 붙여 문의하게 한다 - 막힌 사람을 놓치지 않게.
                LeeoGiftPickerView<HigGymSpec>(gifts: senders, showsRedeemLink: false,
                                               onContactSupport: { showsSupport = true })
                    .sheet(isPresented: $showsSupport) { supportSheet }
            } label: {
                Label(LeeoGiftText.sendEntry, systemImage: "gift.fill")
            }
        }
        // 받기는 선물 줄이 설 때만. 이미 Pro 인 사람은 받을 것이 없다 - 받은 적이 있으면 그 기록을 볼 수 있게만 남긴다.
        if (!senders.isEmpty || gift.redeemed != nil) && (!isPro || gift.redeemed != nil) {
            NavigationLink {
                LeeoGiftRedeemView<HigGymSpec>(gift: gift,
                                               onContactSupport: { showsSupport = true })
                    .sheet(isPresented: $showsSupport) { supportSheet }
            } label: {
                Label(LeeoGiftText.redeemEntry, systemImage: "giftcard")
            }
        }
    }

    /// 선물 문의. 요금제 칸 안의 줄들이라 시트는 들어간 화면(보내기 · 받기)에 단다.
    private var supportSheet: some View {
        Group {
            NavigationStack {
                LeeoFeedbackView<HigGymSpec>(initialType: .bug, extraInfo: gifts.flatMap(\.supportLines),
                                             initialCategory: .purchase)
            }
        }.arabicLayout()
    }
}
