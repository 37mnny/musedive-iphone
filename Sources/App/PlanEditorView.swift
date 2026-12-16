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
                    Button("Run these steps") { runTypedPlan() }.buttonStyle(InstrumentKey(fill: Theme.hero))
                } header: { Text(verbatim: "01  plan").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil) }
            }.listRowBackground(Theme.surface)
        }
        .disabled(session.phase != .idle && session.phase != .ready)
        .tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .navigationTitle("Write and try steps")
    }

    private func runTypedPlan() {
        do {
            let plan = try PlanText.parse(planText)
            let refused = SafetyPolicy(allowTyping: session.allowTyping).violations(in: plan)
            if let first = refused.first {
                planProblem = String(localized: "Step \(first.step + 1) is not run (\(first.rule.explanation))")
                return
            }
            planProblem = nil
            route = []
            session.runLocally(plan)
        } catch let error as PlanText.ParseError {
            planProblem = error.line > 0 ? String(localized: "Line \(error.line): \(error.reason.explanation)") : error.reason.explanation
        } catch {
            planProblem = String(localized: "Cannot read the steps")
        }
    }
}

extension SafetyPolicy.Rule {
    var explanation: String {
        switch self {
        case .emptyPlan: String(localized: "There are no steps")
        case .forbiddenLabel: String(localized: "That text is never pressed")
        case .typingNotAllowed: String(localized: "Typing is not allowed")
        }
    }
}

extension PlanText.Reason {
    var explanation: String {
        switch self {
        case .empty: String(localized: "There are no steps")
        case .missingHeader: String(localized: "The first line must be ADVPILOT 1")
        case .unsupportedVersion: String(localized: "This version is not supported")
        case .missingEnd: String(localized: "The last line must be END")
        case .textAfterEnd: String(localized: "There are lines after END")
        case .unknownVerb: String(localized: "Unknown command")
        case .missingArgument: String(localized: "The command needs a target after it")
        case .unexpectedArgument: String(localized: "This command takes no target")
        case .tooManySteps: String(localized: "Too many steps (16 at most)")
        case .labelLength: String(localized: "Text must be 1 to 40 characters")
        case .tooManyAlternatives: String(localized: "4 alternatives at most")
        case .badNumber: String(localized: "Seconds must be between 0.2 and 5")
        case .notTypeable: String(localized: "It contains characters the keyboard cannot type")
        }
    }
}
#endif
