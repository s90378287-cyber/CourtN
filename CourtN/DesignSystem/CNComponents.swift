import SwiftUI
import UIKit

struct CNCard<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: CNSpace.m) {
            if let title {
                Text(title).font(.headline).foregroundStyle(CNColor.text)
            }
            content
        }
        .padding(CNSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CNColor.card, in: RoundedRectangle(cornerRadius: CNRadius.card))
        .overlay(RoundedRectangle(cornerRadius: CNRadius.card).strokeBorder(CNColor.border, lineWidth: 1))
    }
}

struct CNPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(isEnabled ? CNColor.onBall : CNColor.subtext)
            .background(isEnabled ? CNColor.ball : CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct CNSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(isEnabled ? CNColor.accent : CNColor.subtext)
            .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// 작은 정보 칩 (성별 · 실력 · 게스트 …)
struct CNChip: View {
    let text: String
    var icon: String?
    var isOn = false
    var color = CNColor.accent

    var body: some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).font(.caption2) }
            Text(text).lineLimit(1)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(isOn ? color : CNColor.subtext)
        .padding(.horizontal, 10)
        .frame(minHeight: 32)
        .background(isOn ? color.opacity(0.14) : CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.chip))
        .contentShape(Rectangle())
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
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(isOn ? Color.white : CNColor.text)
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
            Text(title).font(.subheadline).foregroundStyle(CNColor.subtext)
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
            .font(.body.weight(.semibold).monospacedDigit())
            .foregroundStyle(CNColor.text)
            .accessibilityIdentifier(identifier)
            Text(unit).font(.subheadline).foregroundStyle(CNColor.subtext)
        }
        .padding(.horizontal, CNSpace.m)
        .frame(width: width, height: 40)
        .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.chip))
    }
}

struct CNStepper: View {
    let label: String
    let canDecrease: Bool
    let canIncrease: Bool
    var identifier = ""
    let change: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            button("minus", enabled: canDecrease, step: -1)
            Text(label)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(CNColor.text)
                .frame(minWidth: 74)
                .accessibilityIdentifier("\(identifier).value")
            button("plus", enabled: canIncrease, step: 1)
        }
        .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.chip))
    }

    private func button(_ symbol: String, enabled: Bool, step: Int) -> some View {
        Button { change(step) } label: {
            Image(systemName: symbol)
                .font(.subheadline.weight(.bold))
                .frame(width: 44, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? CNColor.accent : CNColor.subtext.opacity(0.4))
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
            Image(systemName: icon).font(.system(size: 40)).foregroundStyle(CNColor.accent)
            Text(title).font(.title3.bold()).foregroundStyle(CNColor.text)
            Text(message).font(.subheadline).foregroundStyle(CNColor.subtext).multilineTextAlignment(.center)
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
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, CNSpace.l)
                    .padding(.vertical, CNSpace.m)
                    .background(CNColor.court, in: Capsule())
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                    .padding(.bottom, 70)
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
    func storeAlert(isActive: Bool = true) -> some View { modifier(StoreAlert(isActive: isActive)) }

    /// 탭 화면 공통 바탕: 배경색, 스크롤하면 키보드 내리기, 키보드 위 [완료]
    func cnScreen() -> some View {
        scrollDismissesKeyboard(.interactively)
            .background(CNColor.background.ignoresSafeArea())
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
