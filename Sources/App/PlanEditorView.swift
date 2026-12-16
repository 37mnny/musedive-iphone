#if !LAB_PAD
import SwiftUI

struct PlanEditorView: View {
    @ObservedObject var session: PilotSession
    @Binding var route: [HomeRoute]
    @State private var planText = PlanText.render(PilotSession.batteryPlan)
    @State private var planProblem: String?

    var body: some View {
        Form {
            Group {
                Section {
                    TextEditor(text: $planText)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 110, maxHeight: 320)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    if let planProblem { Text(planProblem).font(.caption).foregroundStyle(Theme.caution) }
                    Button("この手順を実行") { runTypedPlan() }.buttonStyle(InstrumentKey(fill: Theme.hero))
                } header: { Text("01  plan").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil) }
            }.listRowBackground(Theme.surface)
        }
        .disabled(session.phase != .idle && session.phase != .ready)
        .tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .navigationTitle("手順を書いて試す")
    }

    private func runTypedPlan() {
        do {
            let plan = try PlanText.parse(planText)
            let refused = SafetyPolicy(allowTyping: session.allowTyping).violations(in: plan)
            if let first = refused.first {
                planProblem = "手順 \(first.step + 1) は実行しません（\(first.rule.explanation)）"
                return
            }
            planProblem = nil
            route = []
            session.runLocally(plan)
        } catch let error as PlanText.ParseError {
            planProblem = (error.line > 0 ? "\(error.line) 行目: " : "") + error.reason.explanation
        } catch {
            planProblem = "手順を読み取れません"
        }
    }
}

extension SafetyPolicy.Rule {
    var explanation: String {
        switch self {
        case .emptyPlan: "手順がありません"
        case .forbiddenLabel: "指定の文字は押しません"
        case .typingNotAllowed: "文字入力が許可されていません"
        }
    }
}

extension PlanText.Reason {
    var explanation: String {
        switch self {
        case .empty: "手順がありません"
        case .missingHeader: "最初の行は ADVPILOT 1 にしてください"
        case .unsupportedVersion: "対応していない版です"
        case .missingEnd: "最後の行は END にしてください"
        case .textAfterEnd: "END の後に行があります"
        case .unknownVerb: "使えない命令です"
        case .missingArgument: "命令の後ろに対象が必要です"
        case .unexpectedArgument: "この命令に対象は付けられません"
        case .tooManySteps: "手順が多すぎます（16 まで）"
        case .labelLength: "文字は 1〜40 文字にしてください"
        case .tooManyAlternatives: "言い換えは 4 つまでです"
        case .badNumber: "秒数は 0.2〜5 にしてください"
        case .notTypeable: "キーボードで打てない文字が含まれています"
        }
    }
}
#endif
