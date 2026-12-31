import SwiftUI

/// The result sits between the last verse and the actions at the bottom of the screen.
struct SessionCompletePanel: View {
    @ObservedObject var vm: TestSessionViewModel
    let studyMode: StudyMode
    var isBookReview = false
    let compact: Bool
    let onRetry: () -> Void
    let onDone: () -> Void

    private var result: some View {
        VStack(spacing: 6) {
            Label(isBookReview ? "Review complete" : vm.kind == .pack ? "Practice complete" : "Quiz complete", systemImage: "checkmark.circle.fill")
                .font(compact ? .headline : .title3.bold())
                .foregroundStyle(AppColour.ink, AppColour.good)

            if studyMode == .submit {
                let mistakes = -vm.sessionScore
                let score = mistakes == 0 ? "No mistakes" : mistakes == 1 ? "1 mistake" : "\(mistakes) mistakes"
                Text(vm.verses.count == 1 ? score : "\(vm.perfectCount) of \(vm.verses.count) correct · \(score.lowercased())")
                    .foregroundStyle(AppColour.grey)
            } else if vm.verses.count > 1 {
                Text("\(vm.verses.count) verses done")
                    .foregroundStyle(AppColour.grey)
            }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        let again = isBookReview ? "Review again" : vm.kind == .pack ? "Practise again" : "Quiz again"
        VStack(spacing: 8) {
            result
                .frame(maxHeight: compact ? nil : .infinity, alignment: .bottom)
                .padding(.bottom, compact ? 0 : 12)
            if compact {
                HStack(spacing: 12) {
                    Button(again, action: onRetry).buttonStyle(QuietButtonStyle())
                    done
                }
            } else {
                done
                Button(again, action: onRetry)
                    .buttonStyle(QuietButtonStyle())
            }
        }
        .transition(.opacity)
    }

    private var done: some View {
        Button(action: onDone) {
            Text("Done")
        }
        .buttonStyle(InkButtonStyle())
        .keyboardShortcut(.defaultAction)
    }
}
