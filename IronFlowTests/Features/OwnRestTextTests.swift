import Foundation
import Testing
import UIKit
@testable import IronFlow

/// What the screens say about the rest of one set and about the groups.
struct OwnRestTextTests {
    private let sets = [UUID(), UUID(), UUID()]

    private func rest(of index: Int, seconds: Int?, exercise: Int = 120) throws -> OwnRest {
        try #require(OwnRest(of: sets[index], in: sets, seconds: seconds, exerciseSeconds: exercise))
    }

    @Test("The set type sheet says before which set the rest is, and that after the last one it leads to the next exercise")
    func explanation() throws {
        #expect(try rest(of: 0, seconds: nil).explanation == "O tempo antes da série 2")
        #expect(try rest(of: 1, seconds: 180).explanation == "O tempo antes da série 3")
        #expect(try rest(of: 2, seconds: nil).explanation == "Depois da última série, o descanso leva ao próximo exercício")
        #expect(OwnRest(of: UUID(), in: sets, seconds: nil, exerciseSeconds: 90) == nil)
    }

    @Test("The value is the exercise's rest or the set's own", arguments: [
        (nil, 120, "Padrão · 2:00"),
        (nil, 0, "Padrão · sem timer"),
        (180, 120, "3:00"),
        (0, 120, "Sem timer")
    ] as [(Int?, Int, String)])
    func value(seconds: Int?, exercise: Int, text: String) throws {
        #expect(try rest(of: 1, seconds: seconds, exercise: exercise).valueText == text)
    }

    @Test("The notice and the line below the set say the set's own rest")
    func noticeAndLine() {
        #expect(OwnRest.notice(number: 2, seconds: nil) == "Série 2: descanso padrão")
        #expect(OwnRest.notice(number: 2, seconds: 180) == "Série 2: descanso 3:00")
        #expect(OwnRest.notice(number: 3, seconds: 0) == "Série 3: sem timer depois dela")
        #expect(OwnRest.tagText(180) == "Descanso 3:00")
        #expect(OwnRest.tagText(0) == "Sem timer depois desta série")
    }

    @Test("The notice of a group names its exercises without the equipment")
    func joinedNotice() throws {
        let group = UUID()
        let entries = [UUID(), UUID()].map { ExerciseGroups.Entry(groupID: group, placeID: $0) }
        let position = try #require(ExerciseGroups.positions(in: entries)[0])
        #expect(position.joinedNotice(names: ["Supino Reto (Barra)", "Supino Inclinado (Halteres)"]) == "BI-SET: Supino Reto + Supino Inclinado")
    }

    @Test("The notice of a note says what happened to it")
    @MainActor
    func noteNotice() {
        #expect(ExerciseNoteSheet.notice(before: nil, after: "Banco no furo 4") == "Nota salva")
        #expect(ExerciseNoteSheet.notice(before: "Banco no furo 4", after: "Banco no furo 5") == "Nota salva")
        #expect(ExerciseNoteSheet.notice(before: "Banco no furo 4", after: nil) == "Nota apagada")
        #expect(ExerciseNoteSheet.notice(before: nil, after: nil) == "Nada salvo")
    }

    @Test("The symbols of the exercise's menu exist", arguments: ["note.text", "link", "personalhotspot.slash"])
    func symbols(name: String) {
        #expect(UIImage(systemName: name) != nil)
    }
}
