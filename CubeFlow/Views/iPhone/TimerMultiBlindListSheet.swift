#if os(iOS)
import SwiftUI

struct TimerMultiBlindListSheet: View {
    struct Batch: Identifiable {
        let id = UUID()
        let scrambles: [String]

        init?(_ scrambles: [String]) {
            guard EventAttemptClock.multiBlindCounts.contains(scrambles.count),
                  scrambles.allSatisfy({ !$0.isEmpty }) else { return nil }
            self.scrambles = scrambles
        }
    }

    let batch: Batch
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CompatibleNavigationContainer {
            ScrollView {
                AttemptScrambleList(scrambles: batch.scrambles, showsHeading: false)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .navigationTitle(currentAppLocalizedString("timer.mblind.sheet_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(currentAppLocalizedString("common.done")) { dismiss() }
                }
            }
        }
        .compatibleLargeSheet()
    }
}
#endif
