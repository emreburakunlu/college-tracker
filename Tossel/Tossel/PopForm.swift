//
//  PopForm.swift
//  Tossel
//
//  Pop building blocks for form sheets (entry, semester, course): the sheet
//  scaffold with Cancel / title / Save, a labelled card section, a bold
//  text-field style and a chip picker. Replaces the stock iOS `Form`.
//

import SwiftUI

// MARK: - Sheet scaffold

/// Paper-coloured sheet: Cancel pill, centred title, Save pill, then a
/// scrolling stack of `PopFormSection`s.
struct PopSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    var saveTitle = "Save"
    var canSave = true
    var onCancel: (() -> Void)? = nil
    let onSave: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { (onCancel ?? { dismiss() })() } label: {
                    PopOutlinePill(title: "Cancel")
                }
                .buttonStyle(.plain)

                Text(title)
                    .font(PopFont.make(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)

                Button(action: onSave) {
                    Text(saveTitle)
                        .font(PopFont.make(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Theme.tangerine))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    content()
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.paper.ignoresSafeArea())
        .tint(Theme.grape)
        .popKeyboardDone()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }
}

// MARK: - Section

/// "SCORE" label over a white bordered card; optional footnote below.
/// `fill` tints the card (e.g. lemon for notes).
struct PopFormSection<Content: View, Header: View>: View {
    var footer: String? = nil
    var footerColor: Color = Theme.muted
    var fill: Color = Theme.white
    @ViewBuilder var content: () -> Content
    @ViewBuilder var header: () -> Header

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header()
            PopCard(fill: fill) {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(16)
            }
            if let footer {
                Text(footer)
                    .font(PopTextStyle.meta.font)
                    .foregroundStyle(footerColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

extension PopFormSection where Header == PopSectionLabel {
    init(_ title: String, footer: String? = nil, footerColor: Color = Theme.muted,
         fill: Color = Theme.white, @ViewBuilder content: @escaping () -> Content) {
        self.footer = footer
        self.footerColor = footerColor
        self.fill = fill
        self.content = content
        self.header = { PopSectionLabel(title: title) }
    }
}

extension PopFormSection where Header == EmptyView {
    init(footer: String? = nil, footerColor: Color = Theme.muted,
         fill: Color = Theme.white, @ViewBuilder content: @escaping () -> Content) {
        self.footer = footer
        self.footerColor = footerColor
        self.fill = fill
        self.content = content
        self.header = { EmptyView() }
    }
}

// MARK: - Rows and fields

/// Hairline between rows inside a form card.
struct PopRowDivider: View {
    var body: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1)
    }
}

extension View {
    /// Bold ink text for fields inside a form card.
    func popFieldText() -> some View {
        self
            .font(PopFont.make(size: 17, weight: .bold))
            .foregroundStyle(Theme.ink)
            .tint(Theme.grape)
    }

    /// Chip-coloured rounded field behind a text field.
    func popFieldBox() -> some View {
        self
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.chip))
    }
}

/// Row label on the left, trailing control on the right.
struct PopFormRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PopFont.make(size: 16, weight: .heavy)).foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle).font(PopTextStyle.caption.font).foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 44)
    }
}

/// A row of selectable chips ("Studying", "Weighted") — replaces pickers.
struct PopChipPicker<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String
    var systemImage: ((Value) -> String)? = nil

    var body: some View {
        row
    }

    private var row: some View {
        WrapLayout(spacing: 8) {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    PopChip(title: title(option),
                            systemImage: systemImage?(option),
                            isSelected: option == selection)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
    }
}

/// Full-width button row inside a card ("+ Add Quiz").
struct PopAddRow: View {
    let title: String
    var systemImage = "plus.circle.fill"
    var color: Color = Theme.grape
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(PopFont.make(size: 15, weight: .heavy))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Top bar for sheets that aren't forms

/// Cancel/Close pill on the left, optional centred title, optional trailing
/// action. Used by the profile, assistant and import sheets in place of the
/// stock navigation bar.
struct PopSheetBar: View {
    var title: String? = nil
    var leadingTitle: String? = nil
    var leadingAction: (() -> Void)? = nil
    var trailingTitle: String? = nil
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let leadingTitle, let leadingAction {
                Button(action: leadingAction) { PopOutlinePill(title: leadingTitle) }
                    .buttonStyle(.plain)
            }
            if let title {
                Text(title)
                    .font(PopFont.make(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Spacer(minLength: 0)
            }
            if let trailingTitle, let trailingAction {
                Button(action: trailingAction) {
                    Text(trailingTitle)
                        .font(PopFont.make(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Theme.tangerine))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .background(Theme.paper)
    }
}

// MARK: - Date chip

/// Date shown as a chip with one fixed format ("22 Oct 2026"); tapping it opens a calendar
/// popup. `openOnAppear` shows the calendar as soon as the chip appears (right after "Add date").
struct PopDateChip: View {
    @Binding var date: Date
    var small = false
    var openOnAppear = false
    @State private var showingPicker = false

    var body: some View {
        Button { showingPicker = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.system(size: small ? 11 : 13, weight: .heavy))
                Text(date.formatted(.dateTime.day().month(.abbreviated).year()))
                    .font(PopFont.make(size: small ? 13 : 15, weight: .heavy))
                    .monospacedDigit()
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .frame(height: small ? 30 : 36)
            .background(Capsule().fill(Theme.chip))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showingPicker) {
            DatePicker("", selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(Theme.grape)
                .padding(12)
                .frame(width: 330)
                .presentationCompactAdaptation(.popover)
        }
        .onAppear {
            guard openOnAppear else { return }
            // Let the row finish laying out first, or the popup anchors to nothing.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { showingPicker = true }
        }
        .accessibilityLabel("Date, \(date.formatted(date: .long, time: .omitted))")
    }
}

// MARK: - Keyboard

extension View {
    /// A "Done" button above the keyboard. The decimal pad has no return key,
    /// so without this the keyboard can't be dismissed.
    func popKeyboardDone() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                    to: nil, from: nil, for: nil)
                }
                .font(PopFont.make(size: 16, weight: .heavy))
                .foregroundStyle(Theme.grape)
            }
        }
    }
}


// MARK: - Caret at the end

/// When a text field gets focus, the caret goes to the end of its text, wherever it was tapped
/// (tapping the left of "84" shouldn't put it before the 8). Once editing, taps move the caret
/// as usual — this only runs when focus begins.
enum CaretAtEnd {
    private static var installed = false

    static func install() {
        guard !installed else { return }
        installed = true
        NotificationCenter.default.addObserver(forName: UITextField.textDidBeginEditingNotification,
                                               object: nil, queue: .main) { note in
            guard let field = note.object as? UITextField else { return }
            // After the tap that started editing has placed its own caret.
            DispatchQueue.main.async {
                field.selectedTextRange = field.textRange(from: field.endOfDocument, to: field.endOfDocument)
            }
        }
    }
}


// MARK: - Wrapping layout

/// Lays children out left to right and starts a new line when one doesn't fit.
struct WrapLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (origins, CGSize(width: maxX, height: y + lineHeight))
    }
}
