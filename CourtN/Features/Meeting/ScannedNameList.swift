import SwiftUI

/// 사진에서 읽은 이름 한 줄
struct ScannedName: Identifiable {
    let id = UUID()
    /// 읽은 순서 (아바타 색)
    let index: Int
    var name: String
    var isSelected = true

    /// 담을 이름: 고른 줄만, 빈 이름과 겹치는 이름은 뺀다
    static func picked(_ rows: [ScannedName]) -> [String] {
        ScreenshotNameExtractor.uniqueNames(rows.filter(\.isSelected).map(\.name))
    }
}

/// 사진에서 읽은 이름을 고르고 고치는 단계. 처음에는 모두 골라 두어 안 오는 사람만 빼면 된다.
struct ScannedNameList: View {
    @Binding var rows: [ScannedName]
    let apply: ([String]) -> Void

    var body: some View {
        let picked = ScannedName.picked(rows)
        let allSelected = rows.allSatisfy(\.isSelected)
        ScrollView {
            CNCard {
                HStack {
                    Text("\(rows.count)명 읽음 · \(picked.count)명 선택됨")
                        .font(CNFont.extra(15, .headline).monospacedDigit())
                        .foregroundStyle(CNColor.text)
                        .accessibilityIdentifier("ocr.summary")
                    Spacer()
                    Button(allSelected ? "전체 해제" : "전체 선택") {
                        for i in rows.indices { rows[i].isSelected = !allSelected }
                    }
                    .font(CNFont.semi(14, .subheadline))
                    .foregroundStyle(CNColor.teal)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("ocr.selectAll")
                }
                Text("안 오는 사람은 체크를 풀고, 잘못 읽은 이름은 눌러서 고쳐 주세요.")
                    .font(CNFont.semi(13, .footnote))
                    .foregroundStyle(CNColor.subtext)
                if picked.count < rows.filter(\.isSelected).count {
                    Text("비어 있거나 같은 이름은 빼고 담아요.")
                        .font(CNFont.semi(13, .footnote))
                        .foregroundStyle(CNColor.clay)
                }
                ForEach($rows) { $row in
                    ScannedNameRow(row: $row) { rows.removeAll { $0.id == row.id } }
                }
            }
            .padding(CNSpace.l)
        }
        .cnScreen()
        .safeAreaInset(edge: .bottom) {
            Button("선택한 \(picked.count)명 담기") {
                hideKeyboard()
                apply(picked)
            }
            .buttonStyle(CNPrimaryButtonStyle())
            .disabled(picked.isEmpty)
            .accessibilityIdentifier("ocr.apply")
            .cnBottomBar()
        }
    }
}

private struct ScannedNameRow: View {
    @Binding var row: ScannedName
    let delete: () -> Void

    var body: some View {
        HStack(spacing: CNSpace.s) {
            Button { row.isSelected.toggle() } label: {
                Image(systemName: row.isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20))
                    .foregroundStyle(row.isSelected ? CNColor.court : CNColor.subtext)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .cnSelected(row.isSelected)
            .accessibilityLabel("\(row.name) 선택")
            .accessibilityIdentifier("ocr.check.\(row.index)")
            CNAvatar(name: row.name, index: row.index, diameter: 36)
                .accessibilityHidden(true)
            TextField("이름", text: $row.name)
                .font(CNFont.semi(15, .body))
                .foregroundStyle(row.isSelected ? CNColor.text : CNColor.subtext)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .padding(.horizontal, CNSpace.m)
                .frame(minHeight: 40)
                .background(CNColor.surface, in: RoundedRectangle(cornerRadius: CNRadius.field))
                .overlay(RoundedRectangle(cornerRadius: CNRadius.field).strokeBorder(CNColor.border, lineWidth: 1))
                .accessibilityIdentifier("ocr.name.\(row.index)")
            Button(action: delete) {
                Image(systemName: "xmark")
                    .font(CNFont.semi(13, .footnote))
                    .foregroundStyle(CNColor.subtext)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(row.name) 지우기")
            .accessibilityIdentifier("ocr.delete.\(row.index)")
        }
    }
}
