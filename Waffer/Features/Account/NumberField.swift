//
//  NumberField.swift
//  Waffer
//
//  AUTH (#156): a number field that shows its digits while you type on an iPad set to Arabic.
//  There, iPadOS 27 leaves any SwiftUI `TextField` blank for as long as it's being edited and holds
//  only digits. Abbas Naser found the cause, and that a UIKit field which is always left to right
//  shows them. Any other field that holds only digits can use this too.
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI
import UIKit

struct NumberField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    /// `@FocusState` doesn't reach a UIKit field, so the field reports its focus here. Set it to
    /// `true` to open the keyboard.
    @Binding var isFocused: Bool
    var contentType: UITextContentType?
    /// What VoiceOver calls the field.
    let name: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        field.keyboardType = .numberPad
        field.semanticContentAttribute = .forceLeftToRight   // the fix, together with `.left`
        field.textAlignment = .left
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.textColor = .label
        field.tintColor = UIColor(WafferTheme.red)   // the cursor, as in the fields around it
        // As wide as the row allows, and only as high as the text.
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.required, for: .vertical)
        field.setContentCompressionResistancePriority(.required, for: .vertical)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        field.placeholder = placeholder
        field.textContentType = contentType
        field.isEnabled = context.environment.isEnabled
        field.accessibilityLabel = name
        if isFocused, !field.isFirstResponder {
            // After this update, so the field that has the keyboard can let go of it first.
            DispatchQueue.main.async { field.becomeFirstResponder() }
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: NumberField

        init(_ parent: NumberField) { self.parent = parent }

        @objc func textChanged(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldDidBeginEditing(_ field: UITextField) {
            if !parent.isFocused { parent.isFocused = true }
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            if parent.isFocused { parent.isFocused = false }
        }

        /// An iPad's number keyboard has a Return key. It closes the keyboard, as in the other fields.
        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return false
        }
    }
}
