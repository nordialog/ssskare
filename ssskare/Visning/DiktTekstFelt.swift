import SwiftUI
import UIKit
import SsskareKit

/// Skrivefeltet. UITextView i stedet for TextEditor fordi vi må kunne skru av
/// smarte anførselstegn og bindestreker: tegnene Linda skriver skal lagres som de er.
struct DiktTekstFelt: UIViewRepresentable {
    @Binding var tekst: String
    /// Plan: «uten automatisk stor forbokstav og uten smart tegnsetting (kan skrus på)»
    var smartTegnsetting = false
    var fokuserVedStart = true

    func makeUIView(context: Context) -> UITextView {
        let felt = UITextView()
        felt.delegate = context.coordinator
        felt.backgroundColor = .clear
        felt.textColor = UIColor(named: "Blekk") ?? .label
        felt.tintColor = UIColor(named: "AccentColor") // markøren
        felt.autocapitalizationType = .none
        felt.smartQuotesType = smartTegnsetting ? .yes : .no
        felt.smartDashesType = smartTegnsetting ? .yes : .no
        felt.smartInsertDeleteType = smartTegnsetting ? .yes : .no
        felt.font = Self.diktFont
        felt.adjustsFontForContentSizeCategory = true
        felt.textContainerInset = UIEdgeInsets(top: 32, left: 24, bottom: 32, right: 24)
        felt.alwaysBounceVertical = true
        felt.keyboardDismissMode = .interactive
        felt.text = tekst
        if fokuserVedStart {
            Task { @MainActor in felt.becomeFirstResponder() }
        }
        return felt
    }

    func updateUIView(_ felt: UITextView, context: Context) {
        if !Tekst.erTegnForTegnLik(felt.text, tekst) {
            felt.text = tekst
        }
    }

    func makeCoordinator() -> Koordinator { Koordinator(tekst: $tekst) }

    @MainActor
    final class Koordinator: NSObject, UITextViewDelegate {
        var tekst: Binding<String>
        init(tekst: Binding<String>) { self.tekst = tekst }

        func textViewDidChange(_ felt: UITextView) {
            tekst.wrappedValue = felt.text
        }
    }

    /// Serif for diktene (New York), skalerer med Dynamisk tekst.
    static var diktFont: UIFont {
        let basis = UIFont.preferredFont(forTextStyle: .body)
        let serif = basis.fontDescriptor.withDesign(.serif) ?? basis.fontDescriptor
        return UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont(descriptor: serif, size: 21))
    }
}
