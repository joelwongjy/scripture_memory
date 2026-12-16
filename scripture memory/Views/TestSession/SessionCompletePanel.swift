import SwiftUI

/// The result sits between the last verse and the actions at the bottom of the screen.
struct SessionCompletePanel: View {
    @ObservedObject var vm: TestSessionViewModel
    let studyMode: StudyMode
    let compact: Bool
    let onRetry: () -> Void
    let onDone: () -> Void

    private var result: some View {
        VStack(spacing: 6) {
            Label(vm.kind == .pack ? "Practice complete" : "Quiz complete", systemImage: "checkmark.circle.fill")
                .font(compact ? .headline : .title3.bold())
                .foregroundStyle(Color.primary, Color.green)

            if studyMode == .submit {
                let mistakes = -vm.sessionScore
                let score = mistakes == 0 ? "No mistakes" : mistakes == 1 ? "1 mistake" : "\(mistakes) mistakes"
                Text(vm.verses.count == 1 ? score : "\(score) · \(vm.perfectCount) of \(vm.verses.count) perfect")
                    .foregroundStyle(.secondary)
            } else if vm.verses.count > 1 {
                Text("\(vm.verses.count) verses reviewed")
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        let again = vm.kind == .pack ? "Practice Again" : "Try Again"
        VStack(spacing: 8) {
            result
                .frame(maxHeight: compact ? nil : .infinity, alignment: .bottom)
                .padding(.bottom, compact ? 0 : 12)
            if compact {
                HStack(spacing: 12) {
                    Button(again, action: onRetry).frame(maxWidth: .infinity, minHeight: 44)
                    done
                }
            } else {
                done
                Button(again, action: onRetry)
                    .font(.headline)
                    .frame(minHeight: 44)
            }
        }
        .transition(.opacity)
    }

    private var done: some View {
        Button(action: onDone) {
            Text("Done").font(.headline).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }
}
