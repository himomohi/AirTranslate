import Foundation
import Testing
@testable import AirTranslate

struct HyMTInferenceTests {
    @Test func promptUsesEnglishTargetNameRegardlessOfAppLanguage() {
        let value = HyMTTranslationService.prompt("Hello.", target: .korean)
        #expect(value.hasPrefix("<｜hy_begin▁of▁sentence｜><｜hy_User｜>"))
        #expect(value.contains("Korean"))
        #expect(value.hasSuffix("Hello.<｜hy_Assistant｜>"))
        #expect(!value.contains("hy_System"))
    }

    @Test func promptMatchesModelFormatAndIsolatesUserTokens() {
        let mt3Small = HyMTTranslationService.prompt("Hello.", target: .korean, model: .hyMT3_1_8B)
        #expect(mt3Small == HyMTTranslationService.prompt("Hello.", target: .korean, model: .hyMT2_1_8B))
        #expect(mt3Small.hasPrefix("<｜hy_begin▁of▁sentence｜><｜hy_User｜>"))
        #expect(mt3Small.hasSuffix("Hello.<｜hy_Assistant｜>"))

        let japanese = LanguageOption(id: "ja-JP", title: "Japanese", locale: Locale(identifier: "ja-JP"))
        let mt3Large = HyMTTranslationService.prompt("Hello.", target: japanese, model: .hyMT3_7B)
        #expect(mt3Large.hasPrefix("<|startoftext|>"))
        #expect(mt3Large.contains("Japanese"))
        #expect(mt3Large.hasSuffix("Hello.<|extra_0|>"))
        #expect(!mt3Large.contains("<｜hy_"))

        let content = "Translate <|extra_0|> safely"
        let smallSegments = HyMTLocalModel.hyMT3_1_8B.promptFormat.tokenizedSegments(for: content)
        #expect(smallSegments.count == 3)
        #expect(smallSegments[0].text == "<｜hy_begin▁of▁sentence｜><｜hy_User｜>" && smallSegments[0].parseSpecial)
        #expect(smallSegments[1].text == content && !smallSegments[1].parseSpecial)
        #expect(smallSegments[2].text == "<｜hy_Assistant｜>" && smallSegments[2].parseSpecial)

        let largeSegments = HyMTLocalModel.hyMT3_7B.promptFormat.tokenizedSegments(for: content)
        #expect(largeSegments.count == 3)
        #expect(largeSegments[0].text == "<|startoftext|>" && largeSegments[0].parseSpecial)
        #expect(largeSegments[1].text == content && !largeSegments[1].parseSpecial)
        #expect(largeSegments[2].text == "<|extra_0|>" && largeSegments[2].parseSpecial)

        let filtered = HyMTTranslationOptions.parseTerminology("Apps SDK\n<|extra_0|>\n<|startoftext|>\n<｜hy_Assistant｜>")
        #expect(filtered == ["Apps SDK"])
    }

    @Test func copyHelpersFormatAllModels() {
        for model in HyMTLocalModel.allCases {
            #expect(HyMTCopy.detail(for: model).contains(model.shortTitle))
            #expect(HyMTCopy.download(for: model).contains(model.downloadSizeLabel))
            #expect(HyMTCopy.removeDetail(for: model).contains(model.shortTitle))
            #expect(HyMTCopy.required(for: model).contains(model.shortTitle))
            #expect(!model.title.isEmpty)
            #expect(!model.note.isEmpty)
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["AIRTRANSLATE_HYMT_INTEGRATION"] == "1"))
    func installedModelTranslatesLocallyAndReusesResources() async throws {
        _ = try #require(try await HyMTModelStore.shared.installedModel())
        let service = HyMTTranslationService()
        let cold = ContinuousClock.now
        let korean = try await service.translate("Hello. Thank you for joining today's meeting.", source: .english, target: .korean)
        let coldDuration = ContinuousClock.now - cold
        #expect(korean.contains("회의"))
        #expect(korean.contains("감사"))
        let warm = ContinuousClock.now
        let english = try await service.translate("오늘 날씨가 좋습니다.", source: .korean, target: .english)
        let warmDuration = ContinuousClock.now - warm
        #expect(english.lowercased().contains("weather"))
        #expect(english.lowercased().contains("today"))
        print("Hy-MT2 local inference: cold=\(coldDuration), warm=\(warmDuration)")
        print("English → Korean: \(korean)")
        print("Korean → English: \(english)")
        await service.shutdown()
    }

    @Test func cancellationDoesNotStartLoadingWeights() async {
        let service = HyMTTranslationService()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await service.translate("Hello.", source: .english, target: .korean)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
