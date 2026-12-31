import Foundation
import Testing
@testable import AirTranslate

@Suite("Model license catalog")
struct ModelLicenseCatalogTests {
    @Test func coversEveryBundledLocalAndCloudCategory() {
        let entries = ModelLicenseCatalog.entries
        let ids = Set(entries.map(\.id))

        for required in [
            "airtranslate",
            "llama-cpp",
            "fluidaudio",
            "eg2-transcribe",
            "hymt",
            "cohere",
            "koasr",
            "embeddinggemma2",
            "apple-frameworks",
            "microsoft-mai",
            "openai",
            "gemini",
            "meta",
            "nari",
            "xai",
            "qwencloud",
            "soniox",
            "mistral",
            "typesafe-jev",
        ] {
            #expect(ids.contains(required), "Missing license entry: \(required)")
        }
    }

    @Test func maiExplicitlyDistinguishesCommercialAPIFromMAILabs() throws {
        let mai = try #require(ModelLicenseCatalog.entries.first { $0.id == "microsoft-mai" })
        #expect(mai.category == .cloudAPIProviders)
        #expect(mai.licenseBadge.contains("Proprietary"))
        #expect(mai.licenseBadge.contains("BYOK"))
        #expect(mai.summary.contains("MAI Labs"))
        #expect(mai.models.contains("MAI-Transcribe-2"))
        #expect(!mai.models.contains("MAI-Transcribe-2.5"))
        #expect(!mai.models.contains("MAI-Transcribe-2-Streaming"))
        #expect(mai.models.contains("MAI-Voice-2.1"))
    }

    @Test func embeddingGemmaIncludesGemmaProhibitedUsePolicy() throws {
        let eg2 = try #require(ModelLicenseCatalog.entries.first { $0.id == "embeddinggemma2" })
        #expect(eg2.urlString.contains("prohibited_use_policy"))
        #expect(eg2.summary.contains("Gemma"))
    }

    @Test func qwenEntryListsQwenAudio4Series() throws {
        let qwen = try #require(ModelLicenseCatalog.entries.first { $0.id == "qwencloud" })
        #expect(qwen.models.contains("qwen-audio-4"))
    }
}
