import TuckCore
import SwiftUI

struct PanelView: View {
    @Bindable var model: PanelModel
    @FocusState private var fieldFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            field
            Theme.line.frame(height: 1)
            if model.needsAccess { AccessNotice() }
            if let problem = model.store.problem { notice(problem) }
            list
            footer
        }
        .frame(width: PanelController.size.width, height: PanelController.size.height)
        .background(Theme.ground)
        .foregroundStyle(Theme.text)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.line))
        .onChange(of: model.openCount, initial: true) { fieldFocused = true }
    }

    private var field: some View {
        TextField(
            "", text: $model.query,
            prompt: Text(model.editing == nil ? "Search, or write a note" : "Edit item").foregroundStyle(Theme.muted),
            axis: .vertical
        )
        .textFieldStyle(.plain)
        .font(.system(size: 18))
        .lineLimit(1...6)
        .focused($fieldFocused)
        .environment(\.layoutDirection, TextDirection.isRightToLeft(model.query) ? .rightToLeft : .leftToRight)
        .padding(.horizontal, 20)
        .padding(.vertical, 17)
    }

    private var list: some View {
        let shown = model.shown
        let highlighted = Set(model.highlighted.map(\.id))
        return ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(shown) { item in
                        Row(item: item, isHighlighted: highlighted.contains(item.id)) { model.toggleDone([item]) }
                            .onTapGesture(count: 2) { model.highlight(item.id); model.pasteHighlighted() }
                            .simultaneousGesture(TapGesture().onEnded { model.highlight(item.id) })
                    }
                }
                .padding(10)
                .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: shown.map(\.id))
            }
            .overlay { if shown.isEmpty { empty } }
            .onChange(of: model.cursor) { _, cursor in
                if let cursor { scroll.scrollTo(cursor) }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            if !model.query.isEmpty {
                Text("No matches").font(.system(size: 15, weight: .medium))
                Text("Press Return to save this as a note.").foregroundStyle(Theme.muted)
            } else if model.shelf == .done {
                Text("Nothing done yet").font(.system(size: 15, weight: .medium))
            } else {
                Text("Nothing tucked away yet").font(.system(size: 15, weight: .medium))
                Text("Select text in any app and tap left Shift twice.").foregroundStyle(Theme.muted)
            }
        }
        .font(.system(size: 13))
    }

    private func notice(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(Theme.raised)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            shelfButton("Open", .open)
            shelfButton("Done", .done)
            Spacer()
            ForEach(hints, id: \.key) { hint in
                HStack(spacing: 5) {
                    Text(hint.key).foregroundStyle(Theme.text)
                    Text(hint.label)
                }
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 20)
        .frame(height: 40)
        .overlay(alignment: .top) { Theme.line.frame(height: 1) }
    }

    private func shelfButton(_ title: String, _ shelf: PanelModel.Shelf) -> some View {
        Button { model.show(shelf) } label: {
            Text("\(title) \(model.count(shelf))")
                .fontWeight(model.shelf == shelf ? .semibold : .regular)
                .foregroundStyle(model.shelf == shelf ? Theme.text : Theme.muted)
                .monospacedDigit()
        }
        .buttonStyle(.plain)
    }

    private var hints: [(key: String, label: String)] {
        if model.editing != nil { return [("↩", "Save"), ("esc", "Cancel")] }
        if !model.highlighted.isEmpty {
            return [("↩", "Paste"), ("⌘C", "Copy"), ("⌘D", model.shelf == .open ? "Done" : "Reopen"), ("⌘E", "Edit"), ("⌘⌫", "Delete")]
        }
        if !model.query.isEmpty { return [("↩", "Save note"), ("↓", "Pick a match")] }
        return [("↓", "Pick an item"), ("⇥", "Switch list")]
    }
}

private struct Row: View {
    let item: Item
    let isHighlighted: Bool
    let toggle: () -> Void

    var body: some View {
        let isRTL = TextDirection.isRightToLeft(item.text)
        HStack(alignment: .firstTextBaseline, spacing: 11) {
            Button(action: toggle) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(item.isDone ? Theme.thread : Theme.muted)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isDone ? "Reopen" : "Mark done")

            VStack(alignment: .leading, spacing: 4) {
                // Long captures are cut for display only; copying always uses the full text.
                Text(item.text.prefix(1500))
                    .font(.system(size: 14))
                    .lineSpacing(2)
                    .lineLimit(isHighlighted ? 10 : 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
                Text(origin)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isHighlighted ? Theme.raised : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .modifier(Stitch(radius: 10, isOn: isHighlighted))
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }

    private var origin: String {
        let age = Date.now.timeIntervalSince(item.savedAt) < 60
            ? "just now" : item.savedAt.formatted(.relative(presentation: .named))
        return [item.source?.app ?? "Note", item.source?.title, age].compactMap(\.self).joined(separator: "  ·  ")
    }
}

private struct AccessNotice: View {
    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Turn on Accessibility for Tuck").font(.system(size: 13.5, weight: .semibold))
                Text("It needs this to notice the double Shift, read the text you selected and paste it back.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Open Settings") {
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .background(Theme.raised)
        .overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
    }
}
