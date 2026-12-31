import AppKit
import SwiftUI

struct ModelLicensesSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ModelLicenseCatalog.sectionTitle)
                        .font(.title3.weight(.semibold))
                    Text(ModelLicenseCatalog.overviewText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button(ModelLicenseCatalog.closeTitle) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("closeModelLicensesSheetButton")
            }
            .padding(20)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(ModelLicenseCategory.allCases) { category in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(category.title)
                                .font(AirTranslateDesign.Typography.sectionLabel)
                                .tracking(0.6)
                                .textCase(.uppercase)
                                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)

                            VStack(spacing: 0) {
                                let items = ModelLicenseCatalog.entries.filter { $0.category == category }
                                ForEach(Array(items.enumerated()), id: \.element.id) { index, entry in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                                            Text(entry.name)
                                                .font(.callout.weight(.semibold))
                                            Spacer(minLength: 8)
                                            Text(entry.licenseBadge)
                                                .font(.caption2.weight(.medium))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(AirTranslateDesign.Palette.raised, in: Capsule())
                                                .foregroundStyle(AirTranslateDesign.Palette.textSecondary)
                                        }
                                        Text(entry.models)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Text(entry.summary)
                                            .font(.caption)
                                            .foregroundStyle(.primary.opacity(0.88))
                                            .fixedSize(horizontal: false, vertical: true)
                                        if let url = URL(string: entry.urlString) {
                                            Link(entry.urlString, destination: url)
                                                .font(.caption2)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    if index < items.count - 1 {
                                        Divider()
                                            .padding(.horizontal, 14)
                                    }
                                }
                            }
                            .airRaisedSurface()
                        }
                    }
                }
                .padding(20)
            }

            Divider()

            HStack {
                Link(ModelLicenseCatalog.openGitHubNoticesTitle, destination: ModelLicenseCatalog.githubThirdPartyNoticesURL)
                    .font(.caption.weight(.medium))
                Spacer()
                Link("LICENSE", destination: ModelLicenseCatalog.githubLicenseURL)
                    .font(.caption)
                Link("NOTICE", destination: ModelLicenseCatalog.githubNoticeURL)
                    .font(.caption)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(minWidth: 640, idealWidth: 720, minHeight: 520, idealHeight: 620)
        .accessibilityIdentifier("modelLicensesSheet")
    }
}
