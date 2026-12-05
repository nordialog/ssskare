import SwiftUI
import UIKit
import SsskareKit

/// Skrivefeltet. UITextView i stedet for TextEditor fordi vi må kunne skru av
/// smarte anførselstegn og bindestreker: tegnene Linda skriver skal lagres som de er.
/// Font, farge og linjeavstand kommer fra `Typografi`.
struct DiktTekstFelt: UIViewRepresentable {
    @Binding var tekst: String
    /// Plan: «uten automatisk stor forbokstav og uten smart tegnsetting (kan skrus på)»
    var smartTegnsetting = false
    var fokuserVedStart = true

    func makeUIView(context: Context) -> UITextView {
        let felt = UITextView()
        felt.delegate = context.coordinator
        felt.backgroundColor = .clear
        felt.tintColor = UIColor(named: "AccentColor") // markøren
        felt.autocapitalizationType = .none
        felt.smartQuotesType = smartTegnsetting ? .yes : .no
        felt.smartDashesType = smartTegnsetting ? .yes : .no
        felt.smartInsertDeleteType = smartTegnsetting ? .yes : .no
        felt.adjustsFontForContentSizeCategory = true
        felt.textContainerInset = UIEdgeInsets(top: 32, left: 24, bottom: 32, right: 24)
        felt.alwaysBounceVertical = true
        felt.keyboardDismissMode = .interactive
        felt.attributedText = NSAttributedString(string: tekst, attributes: Typografi.skriveAttributter)
        felt.typingAttributes = Typografi.skriveAttributter
        if fokuserVedStart {
            Task { @MainActor in felt.becomeFirstResponder() }
        }
        return felt
    }

    func updateUIView(_ felt: UITextView, context: Context) {
        if !Tekst.erTegnForTegnLik(felt.text, tekst) {
            felt.attributedText = NSAttributedString(string: tekst, attributes: Typografi.skriveAttributter)
            felt.typingAttributes = Typografi.skriveAttributter
        }
    }

    func makeCoordinator() -> Koordinator { Koordinator(tekst: $tekst) }

    @MainActor
    final class Koordinator: NSObject, UITextViewDelegate {
        var tekst: Binding<String>
        init(tekst: Binding<String>) { self.tekst = tekst }

        func textViewDidChange(_ felt: UITextView) {
            tekst.wrappedValue = felt.text
            // Når alt er slettet, glemmer UITextView fonten; sett den på nytt.
            if felt.text.isEmpty { felt.typingAttributes = Typografi.skriveAttributter }
        }
    }
}
