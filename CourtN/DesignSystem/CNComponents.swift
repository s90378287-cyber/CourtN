import SwiftUI
import UIKit

struct CNCard<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: CNSpace.m) {
            if let title {
                Text(title).font(CNFont.extra(15, .headline)).foregroundStyle(CNColor.text)
            }
            content
        }
        .padding(CNSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CNColor.card, in: RoundedRectangle(cornerRadius: CNRadius.card))
        .overlay(RoundedRectangle(cornerRadius: CNRadius.card).strokeBorder(CNColor.border, lineWidth: 1))
    }
}

/// 딥 파인 히어로 카드. 오늘 모임과 정산이 같은 모양 · 같은 높이를 쓴다. 장식 없이 글자만 넣는다.
struct CNHero<Top: View, Info: View>: View {
    let title: String
    var titleIdentifier = ""
    @ViewBuilder var top: Top
    @ViewBuilder var info: Info

    var body: some View {
        VStack(alignment: .leading, spacing: CNSpace.xs) {
            HStack(spacing: CNSpace.s) { top }
                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
            Text(title)
                .font(CNFont.black(28).monospacedDigit())
                .foregroundStyle(CNColor.onCourt)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier(titleIdentifier)
            info
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minHeight: 15)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, CNSpace.m)
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
        .background(CNColor.court, in: RoundedRectangle(cornerRadius: CNRadius.hero))
    }
}

/// 히어로 위 작은 배지
struct CNHeroBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(CNFont.extra(11, .caption2))
            .foregroundStyle(CNColor.court)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(CNColor.sage, in: Capsule())
    }
}

/// 이름이 통째로 들어간 원. 글자 크기는 세 글자 이름에 맞춰 고정하고, 두 글자여도 키우지 않는다.
struct CNAvatar: View {
    let name: String
    /// 명단에서의 순서. 여섯 톤을 차례로 쓴다
    let index: Int
    var diameter: CGFloat = 40

    var body: some View {
        Text(name)
            .font(.system(size: diameter * 0.30, weight: .semibold))
            .foregroundStyle(CNColor.onAvatar)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 2)
            .frame(width: diameter, height: diameter)
            .background(CNColor.avatars[index % CNColor.avatars.count], in: Circle())
    }
}

/// 딥 파인 알약
struct CNPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var height: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CNFont.extra(15))
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(isEnabled ? CNColor.onCourt : CNColor.subtext)
            .background(isEnabled ? CNColor.court : CNColor.field, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// 민트 알약
struct CNSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CNFont.semi(14, .subheadline))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(isEnabled ? CNColor.court : CNColor.subtext)
            .background(CNColor.field, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// 작은 정보 칩 (성별 · 실력 · 게스트 …)
///
/// 선택: 딥 파인(게스트만 클레이)을 꽉 채우고 앞에 ✓. 미선택: 흰 바탕에 테두리. 색을 구별하기 어려워도 모양으로 알 수 있다.
/// 선택 여부는 칩을 감싼 버튼 · 메뉴에 `cnSelected` 로도 알려 준다 (VoiceOver).
struct CNChip: View {
    enum Kind {
        case plain
        /// 켜고 끄는 칩: 빈 네모 → 체크된 네모
        case checkbox
        /// 누르면 목록이 열리는 칩: 오른쪽에 화살표
        case menu
    }

    let text: String
    var icon: String?
    var isOn = false
    var color = CNColor.court
    var kind = Kind.plain
    /// 아직 값을 정하지 않았으면 점선 테두리
    var isEmpty = false
    /// 값은 있지만 켜고 끄는 것이 아닌 칩(한 경기 시간): 흰 바탕에 딥 파인 테두리와 글자
    var isOutlined = false
    /// 시트 안에서는 36
    var height: CGFloat = 32

    var body: some View {
        HStack(spacing: 3) {
            if kind == .checkbox {
                symbol(isOn ? "checkmark.square.fill" : "square", .footnote)
            } else if isOn, !isOutlined {
                symbol("checkmark", .caption2.weight(.heavy))
            }
            if let icon { symbol(icon, .caption2) }
            Text(text).lineLimit(1).minimumScaleFactor(0.75)
            if kind == .menu { symbol("chevron.down", .system(size: 8, weight: .bold)) }
        }
        .font(CNFont.semi(13, .footnote))
        .foregroundStyle(isOutlined ? CNColor.court : (isOn ? CNColor.onCourt : CNColor.subtext))
        .padding(.horizontal, 9)
        .frame(minHeight: height)
        .background(isOn && !isOutlined ? color : CNColor.surface, in: shape)
        .overlay {
            if isOutlined {
                shape.strokeBorder(CNColor.court, lineWidth: 1)
            } else if !isOn {
                // 점선은 연한 테두리 색으로는 보이지 않아 조금 진하게 긋는다
                shape.strokeBorder(
                    isEmpty ? CNColor.subtext.opacity(0.6) : CNColor.border,
                    style: StrokeStyle(lineWidth: 1, dash: isEmpty ? [3, 2] : [])
                )
            }
        }
        .contentShape(Rectangle())
        // 아이콘 · 빈틈을 짚어도 칩으로 알아듣게 전체를 요소 하나로 묶는다
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: CNRadius.chip) }

    private func symbol(_ name: String, _ font: Font) -> some View {
        Image(systemName: name).font(font)
    }
}

/// 자리가 모자라면 다음 줄로 넘기는 칩 줄
struct CNFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? result.size.width, height: result.size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            maxX = max(maxX, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (frames, CGSize(width: maxX, height: y + rowHeight))
    }
}

/// 하나만 고르는 칩 줄
struct CNChoiceRow<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var identifier = ""

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.label)
                        .font(CNFont.semi(14, .subheadline))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(isOn ? CNColor.onCourt : CNColor.text)
                        .background(isOn ? CNColor.court : CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.chip))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityIdentifier("\(identifier).\(option.label)")
            }
        }
    }
}

struct CNRow<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: CNSpace.m) {
            Text(title).font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
            Spacer(minLength: CNSpace.s)
            content
        }
        .frame(minHeight: 40)
    }
}

/// "80,000 원" 숫자 입력 칸
struct CNWonField: View {
    @Binding var value: Int
    var identifier = ""
    var unit = "원"
    var width: CGFloat = 130

    var body: some View {
        HStack(spacing: CNSpace.xs) {
            TextField("0", text: Binding(
                get: { value == 0 ? "" : Formats.number(value) },
                set: { value = min(99_999_999, Int($0.filter(\.isNumber)) ?? 0) }
            ))
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .font(CNFont.semi(15, .body).monospacedDigit())
            .foregroundStyle(CNColor.text)
            .accessibilityIdentifier(identifier)
            Text(unit).font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
        }
        .padding(.horizontal, CNSpace.m)
        .frame(width: width, height: 40)
        .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
    }
}

struct CNStepper: View {
    let label: String
    let canDecrease: Bool
    let canIncrease: Bool
    var identifier = ""
    /// 흰 바탕에 딥 파인 테두리
    var isOutlined = false
    let change: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            button("minus", enabled: canDecrease, step: -1)
            Text(label)
                .font(CNFont.semi(14, .subheadline).monospacedDigit())
                .foregroundStyle(isOutlined ? CNColor.court : CNColor.text)
                .frame(minWidth: 74)
                .accessibilityIdentifier("\(identifier).value")
            button("plus", enabled: canIncrease, step: 1)
        }
        .background(isOutlined ? CNColor.surface : CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.chip))
        .overlay { if isOutlined { RoundedRectangle(cornerRadius: CNRadius.chip).strokeBorder(CNColor.court, lineWidth: 1) } }
    }

    private func button(_ symbol: String, enabled: Bool, step: Int) -> some View {
        Button { change(step) } label: {
            Image(systemName: symbol)
                .font(CNFont.extra(14, .subheadline))
                .frame(width: 44, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? CNColor.court : CNColor.subtext.opacity(0.4))
        .disabled(!enabled)
        .accessibilityLabel(step > 0 ? "늘리기" : "줄이기")
        .accessibilityIdentifier("\(identifier).\(symbol)")
    }
}

struct CNEmptyState: View {
    let icon: String
    let title: String
    let message: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: CNSpace.m) {
            Image(systemName: icon).font(.system(size: 40)).foregroundStyle(CNColor.court)
            Text(title).font(CNFont.extra(18, .title3)).foregroundStyle(CNColor.text)
            Text(message).font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext).multilineTextAlignment(.center)
            Button(buttonTitle, action: action)
                .buttonStyle(CNPrimaryButtonStyle())
                .padding(.top, CNSpace.s)
        }
        .padding(CNSpace.xl)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

struct ToastView: View {
    @Environment(CourtStore.self) private var store

    var body: some View {
        ZStack {
            if let toast = store.toast {
                Text(toast.text)
                    .font(CNFont.semi(14, .subheadline))
                    .foregroundStyle(CNColor.onCourt)
                    .padding(.horizontal, CNSpace.l)
                    .padding(.vertical, CNSpace.m)
                    .background(CNColor.court, in: Capsule())
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                    .padding(.bottom, 76)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityIdentifier("toast")
            }
        }
        .animation(.snappy, value: store.toast)
        .allowsHitTesting(false)
    }
}

struct StoreAlert: ViewModifier {
    @Environment(CourtStore.self) private var store
    let isActive: Bool

    func body(content: Content) -> some View {
        content.alert("알려드려요", isPresented: Binding(
            get: { isActive && store.alertMessage != nil }, set: { if !$0 { store.alertMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(store.alertMessage ?? "")
        }
    }
}

extension View {
    /// 선택된 칩임을 VoiceOver 에 알린다
    func cnSelected(_ isOn: Bool) -> some View { accessibilityAddTraits(isOn ? .isSelected : []) }

    func storeAlert(isActive: Bool = true) -> some View { modifier(StoreAlert(isActive: isActive)) }

    /// 시트 아래에 붙는 큰 버튼 자리. 스크롤한 내용이 버튼과 겹쳐 보이지 않게 바탕을 깐다.
    func cnBottomBar() -> some View {
        padding(.horizontal, CNSpace.l).padding(.vertical, CNSpace.s).background(CNColor.paper)
    }

    /// 시트 안 목록 · 입력 양식의 바탕을 종이색으로
    func cnForm() -> some View { scrollContentBackground(.hidden).background(CNColor.paper.ignoresSafeArea()) }

    /// 스크롤 화면 공통 바탕: 배경색, 스크롤하면 키보드 내리기, 키보드 위 [완료]
    func cnScreen() -> some View {
        scrollDismissesKeyboard(.interactively)
            .background(CNColor.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("완료") { hideKeyboard() }.fontWeight(.semibold)
                }
            }
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
