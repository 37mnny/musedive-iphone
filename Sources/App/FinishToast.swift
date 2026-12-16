#if !LAB_PAD
import SwiftUI

struct FinishToast: View {
    let ok: Bool
    var reply: String?

    var body: some View {
        let text = FinishNotice.text(ok: ok, reply: reply)
        HStack(spacing: Theme.Space.m) {
            // Muse's words may say it stopped even though the last command worked, so no green or red here.
            LED(color: FinishNotice.message(reply) != nil ? Theme.hero : ok ? Theme.signal : Theme.stop)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(text.title).font(Theme.Typography.homePhase)
                Text(text.body).font(Theme.mono)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.paper)
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .padding(.horizontal, Theme.Space.side)
        .padding(.top, Theme.Space.s)
        .accessibilityElement(children: .combine)
    }
}
#endif
