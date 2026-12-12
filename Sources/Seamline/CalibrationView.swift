import SwiftUI
import SeamGeometry

struct CalibrationView: View {
    @ObservedObject var model: Calibration

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Align your displays").font(.title2.bold())
                Spacer()
                Button { model.reset() } label: {
                    Label("Auto-align", systemImage: "wand.and.stars")
                }
                .help("Use detected panel widths, center both rows and clear point adjustments")
            }
            Text("Drag the blue row until the blue lines line up with the orange ones. Move your pointer between the screens to test the alignment.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            DisplayDiagram(model: model)
            HStack {
                Toggle("Show guides", isOn: $model.guides)
                Spacer()
                HStack(spacing: 8) {
                    Button { model.changeCount(by: -1) } label: { Image(systemName: "minus") }
                        .disabled(model.draft.count <= SeamGeometry.Alignment.counts.lowerBound)
                        .accessibilityLabel("Remove newest guide")
                        .help("Remove the most recently added guide")
                    Text("\(model.draft.count) pairs").monospacedDigit().frame(minWidth: 48)
                    Button { model.changeCount(by: 1) } label: { Image(systemName: "plus") }
                        .disabled(model.draft.count >= SeamGeometry.Alignment.counts.upperBound)
                        .accessibilityLabel("Add guide")
                        .help("Add a guide in a wide gap without changing the current alignment")
                }
                Spacer()
                Label(model.isLive ? "Live preview" : "Preview paused",
                      systemImage: model.isLive ? "circle.fill" : "pause.circle")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Text("Move blue guides").font(.headline)
                Spacer()
                Button("Reset") { model.moveGuide(to: 0) }
                    .disabled(model.value == 0)
                    .help("Reset just the selected adjustment")
            }
            guidePicker
            HStack(spacing: 12) {
                nudge(-1)
                Slider(value: Binding(get: { model.value }, set: { model.moveGuide(to: $0) }),
                       in: model.range)
                    .accessibilityLabel("Horizontal guide adjustment")
                nudge(1)
            }
            Text(model.selected == nil
                 ? "Move all guides together, or choose a number to fine-tune one pair."
                 : "Align this blue line with its orange partner. Nearby crossings blend automatically.")
                .font(.callout).foregroundStyle(.secondary)
                .frame(height: 34, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Label(model.draft.isAutomatic ? "Automatic" : "Custom alignment",
                      systemImage: "display.2").foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { model.close() }.keyboardShortcut(.cancelAction)
                Button("Save") { model.close(save: true) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24).padding(.bottom, 22).padding(.top, 32)
        .frame(width: 530)
    }

    @ViewBuilder private var guidePicker: some View {
        if model.draft.count < 10 {
            Picker("Adjust", selection: $model.selected) {
                Text("All").tag(nil as Int?)
                ForEach(0..<model.draft.count, id: \.self) { i in Text("\(i + 1)").tag(Optional(i)) }
            }
            .pickerStyle(.segmented).labelsHidden()
        } else {
            HStack(spacing: 8) {
                Button("All") { model.selected = nil }
                    .buttonStyle(.borderedProminent)
                    .tint(model.selected == nil ? .accentColor : .secondary)
                ScrollViewReader { reader in
                    ScrollView(.horizontal) {
                        HStack(spacing: 4) {
                            ForEach(0..<model.draft.count, id: \.self) { i in
                                Button { model.selected = i } label: {
                                    Text("\(i + 1)").monospacedDigit().frame(minWidth: 16)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(model.selected == i ? .accentColor : .secondary)
                                .id(i)
                            }
                        }
                    }
                    .onChange(of: model.selected) { _, index in
                        reader.scrollTo(index ?? 0, anchor: .center)
                    }
                }
            }.frame(height: 26)
        }
    }

    private func nudge(_ direction: CGFloat) -> some View {
        Button {
            model.moveGuide(to: model.value + direction * 0.5)
        } label: {
            Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
                .frame(width: 14, height: 15)
        }
        .accessibilityLabel(direction < 0 ? "Nudge guides left" : "Nudge guides right")
        .keyboardShortcut(direction < 0 ? .leftArrow : .rightArrow, modifiers: [])
    }
}

private struct DisplayDiagram: View {
    @ObservedObject var model: Calibration
    @State private var dragStart: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let base = model.base
            let range = model.draft.range(at: nil, in: base)
            let extent = max(abs(range.lowerBound), abs(range.upperBound))
            let scale = (proxy.size.width - 24) / max(base.upperWidth, base.lowerWidth + 2 * extent)
            let center = proxy.size.width / 2
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.045))
                Path { path in
                    path.move(to: CGPoint(x: center, y: 6))
                    path.addLine(to: CGPoint(x: center, y: proxy.size.height - 6))
                }.stroke(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                row(base.upper, scale: scale, lower: false)
                    .position(x: center, y: 45)
                row(base.lower, scale: scale, lower: true)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { drag in
                            let origin = dragStart ?? model.draft.shift
                            dragStart = origin
                            let offset = origin + drag.translation.width / scale
                            model.moveRow(to: abs(offset) < 3 ? 0 : offset)
                        }
                        .onEnded { _ in dragStart = nil })
                    .position(x: center + model.draft.shift * scale, y: 122)
            }
        }
        .frame(height: 168)
    }

    private func row(_ panels: [Panel], scale: CGFloat, lower: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(panels.indices, id: \.self) { i in
                let panel = panels[i]
                let diagonal = panel.widthMM * hypot(1, panel.frame.height / panel.frame.width) / 25.4
                let width = panel.widthMM * scale
                let tint = lower ? Color.blue : Color.secondary
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tint.opacity(lower ? 0.15 : 0.08))
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(tint.opacity(lower ? 0.85 : 0.5), lineWidth: lower ? 1.5 : 1)
                    VStack(spacing: 4) {
                        Text("\(Int(diagonal.rounded()))″").font(.headline)
                        if lower {
                            Image(systemName: "arrow.left.and.right").foregroundStyle(.blue)
                        }
                    }
                }
                .frame(width: max(1, width - 5), height: lower ? 68 : 58)
                .padding(.horizontal, 2.5)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lower ? "Draggable lower row" : "Upper row")
        .accessibilityValue("\(panels.count) displays")
    }
}
