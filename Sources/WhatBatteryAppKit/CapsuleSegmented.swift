import SwiftUI

/// The WhatX segmented control: a soft capsule track with the selected option
/// raised on a white pill. Replaces `.pickerStyle(.segmented)`, whose square
/// system control looked heavier than the rest of the window.
///
/// Built from buttons, so each option is its own VoiceOver element and
/// announces whether it is selected.
public struct CapsuleSegmented<Value: Hashable>: View {
    private let label: String
    @Binding private var selection: Value
    private let options: [(value: Value, title: String)]
    @Namespace private var pill

    public init(_ label: String, selection: Binding<Value>, options: [(value: Value, title: String)]) {
        self.label = label
        self._selection = selection
        self.options = options
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .scaledFont(token: .detail, weight: .medium)
                        .lineLimit(1)
                        .foregroundStyle(isOn ? Theme.text : Theme.text2)
                        .padding(.horizontal, 12)
                        .frame(height: 22)
                        .background {
                            if isOn {
                                Capsule()
                                    .fill(Theme.segmentSelection)
                                    .shadow(color: .black.opacity(0.12), radius: 1.5, y: 1)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.fill, in: .capsule)
        .animation(.snappy(duration: 0.2), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}
