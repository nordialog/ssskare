import Foundation

/// Lesing og skriving av datoer i import- og backupformatet.
public enum Dato {

    /// Skriver ISO 8601 i UTC med millisekunder, f.eks. "2026-12-05T14:10:13.123Z".
    /// Tiden rundes ned til hele millisekunder, så lesing + skriving gir samme tekst.
    public static func iso(_ dato: Date) -> String {
        let ms = (dato.timeIntervalSince1970 * 1000).rounded(.down)
        let sekunder = Int64((ms / 1000).rounded(.down))
        let rest = Int(ms - Double(sekunder) * 1000)
        var kal = Calendar(identifier: .gregorian)
        kal.timeZone = TimeZone(identifier: "UTC")!
        let k = kal.dateComponents([.year, .month, .day, .hour, .minute, .second],
                                   from: Date(timeIntervalSince1970: TimeInterval(sekunder)))
        func to(_ n: Int?) -> String { let v = n ?? 0; return v < 10 ? "0\(v)" : "\(v)" }
        let msTekst = rest < 10 ? "00\(rest)" : (rest < 100 ? "0\(rest)" : "\(rest)")
        return "\(k.year ?? 0)-\(to(k.month))-\(to(k.day))T\(to(k.hour)):\(to(k.minute)):\(to(k.second)).\(msTekst)Z"
    }

    /// Tolker datoer slik de kan komme fra ChatGPT eller en backup:
    /// - "2024-05-17" (bare dato: satt til kl. 12 lokal tid, så dagen ikke flytter seg)
    /// - "2024-05-17T08:30", "2024-05-17 08:30:15" (lokal tid)
    /// - "2024-05-17T08:30:15Z", "...+02:00", med eller uten brøkdeler av sekunder
    /// Returnerer nil hvis teksten ikke er en gyldig dato.
    public static func tolk(_ tekst: String, tidssone: TimeZone = .current) -> (dato: Date, harKlokkeslett: Bool)? {
        let t = Array(tekst.trimmingCharacters(in: .whitespaces).utf8)
        var i = 0

        func tall(_ antall: Int) -> Int? {
            guard i + antall <= t.count else { return nil }
            var v = 0
            for b in t[i..<i + antall] {
                guard (48...57).contains(b) else { return nil }
                v = v * 10 + Int(b - 48)
            }
            i += antall
            return v
        }
        func tegn(_ c: Character) -> Bool {
            guard i < t.count, t[i] == c.asciiValue else { return false }
            i += 1
            return true
        }

        guard let år = tall(4), tegn("-"), let mnd = tall(2), tegn("-"), let dag = tall(2) else { return nil }
        var k = DateComponents(year: år, month: mnd, day: dag)
        var sone = tidssone
        var harKlokkeslett = false

        if i == t.count {
            k.hour = 12; k.minute = 0; k.second = 0
        } else {
            guard tegn("T") || tegn("t") || tegn(" ") else { return nil }
            guard let time = tall(2), tegn(":"), let minutt = tall(2) else { return nil }
            k.hour = time; k.minute = minutt; k.second = 0
            harKlokkeslett = true
            if tegn(":") {
                guard let sek = tall(2) else { return nil }
                k.second = sek
                if tegn(".") || tegn(",") {
                    let start = i
                    while i < t.count, (48...57).contains(t[i]) { i += 1 }
                    guard i > start else { return nil }
                    let brøk = Double("0." + String(decoding: t[start..<i], as: UTF8.self)) ?? 0
                    k.nanosecond = Int((brøk * 1_000_000_000).rounded())
                }
            }
            if tegn("Z") || tegn("z") {
                sone = TimeZone(identifier: "UTC")!
            } else if i < t.count, t[i] == UInt8(ascii: "+") || t[i] == UInt8(ascii: "-") {
                let fortegn = t[i] == UInt8(ascii: "-") ? -1 : 1
                i += 1
                guard let th = tall(2) else { return nil }
                _ = tegn(":")
                let tm = tall(2) ?? 0
                guard let s = TimeZone(secondsFromGMT: fortegn * (th * 3600 + tm * 60)) else { return nil }
                sone = s
            }
            guard i == t.count else { return nil }
        }

        var kal = Calendar(identifier: .gregorian)
        kal.timeZone = sone
        guard let dato = kal.date(from: k) else { return nil }
        // Avvis datoer som 2024-02-31 (Calendar ville flyttet dem til mars).
        let sjekk = kal.dateComponents([.year, .month, .day], from: dato)
        guard sjekk.year == år, sjekk.month == mnd, sjekk.day == dag else { return nil }
        return (dato, harKlokkeslett)
    }
}
