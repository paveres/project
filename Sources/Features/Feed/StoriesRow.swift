import SwiftUI

struct StoriesRow: View {
    let stories: [Story]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(stories) { story in
                    StoryCapsule(story: story)
                }
                AddStoryCapsule()
            }
            .padding(.horizontal, Theme.screenPadding)
        }
        .scrollIndicators(.hidden)
    }
}

private struct StoryCapsule: View {
    let story: Story

    var body: some View {
        Button {
            // TODO: просмотр истории
        } label: {
            Color.clear
                .frame(width: Theme.storyWidth, height: Theme.storyHeight)
                .overlay {
                    Image(story.cover)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(Capsule())
                .overlay(alignment: .bottom) {
                    Text("\(story.count)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 18, height: 18)
                        .background(Color(uiColor: .systemBackground), in: Circle())
                        .padding(.bottom, 4)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("История \(story.user.username)")
    }
}

private struct AddStoryCapsule: View {
    var body: some View {
        Button {
            // TODO: добавить историю
        } label: {
            Capsule()
                .fill(Color(uiColor: .tertiarySystemFill))
                .frame(width: Theme.storyWidth, height: Theme.storyHeight)
                .overlay {
                    Image("Icons/tab-create")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .foregroundStyle(.tertiary)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Добавить историю")
    }
}
