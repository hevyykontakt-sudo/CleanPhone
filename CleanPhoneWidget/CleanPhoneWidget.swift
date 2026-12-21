import WidgetKit
import SwiftUI

struct CleanPhoneWidgetEntry: TimelineEntry {
    let date: Date
    let usedBytes: Int64
    let availableBytes: Int64
    let totalBytes: Int64

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedBytes) / Double(totalBytes)))
    }

    var usedPercent: Int {
        Int((usedFraction * 100).rounded())
    }

    static func currentSnapshot() -> CleanPhoneWidgetEntry {
        let fileURL = URL(fileURLWithPath: NSHomeDirectory() as String)
        var total: Int64 = 0
        var available: Int64 = 0
        if let values = try? fileURL.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]) {
            total = Int64(values.volumeTotalCapacity ?? 0)
            if let important = values.volumeAvailableCapacityForImportantUsage {
                available = important
            } else {
                available = Int64(values.volumeAvailableCapacity ?? 0)
            }
        }
        let used = max(0, total - available)
        return CleanPhoneWidgetEntry(
            date: Date(),
            usedBytes: used,
            availableBytes: available,
            totalBytes: total
        )
    }

    static func formatGB(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

struct CleanPhoneWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> CleanPhoneWidgetEntry {
        CleanPhoneWidgetEntry(
            date: Date(),
            usedBytes: 84_000_000_000,
            availableBytes: 44_000_000_000,
            totalBytes: 128_000_000_000
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (CleanPhoneWidgetEntry) -> Void) {
        completion(CleanPhoneWidgetEntry.currentSnapshot())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CleanPhoneWidgetEntry>) -> Void) {
        let entry = CleanPhoneWidgetEntry.currentSnapshot()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct CleanPhoneWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CleanPhoneWidgetEntry

    var body: some View {
        Group {
            if family == .systemMedium {
                mediumLayout
            } else {
                smallLayout
            }
        }
        .modifier(WidgetBackgroundModifier())
    }

    private var smallLayout: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "sparkles")
                    .font(.caption.bold())
                    .foregroundStyle(.cyan)
                Text("CleanPhone")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                Spacer()
            }

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.2), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: entry.usedFraction)
                    .stroke(
                        LinearGradient(colors: [.cyan, .white], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 9, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 1) {
                    Text("\(entry.usedPercent)%")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("zajęte")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .frame(width: 72, height: 72)

            Text("Wolne: \(CleanPhoneWidgetEntry.formatGB(entry.availableBytes))")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.95))
        }
        .padding(12)
    }

    private var mediumLayout: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.2), lineWidth: 11)
                Circle()
                    .trim(from: 0, to: entry.usedFraction)
                    .stroke(
                        LinearGradient(colors: [.cyan, .white], startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 11, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 2) {
                    Text("\(entry.usedPercent)%")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("pamięci")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.cyan)
                    Text("CleanPhone")
                        .font(.headline)
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Wolne: \(CleanPhoneWidgetEntry.formatGB(entry.availableBytes))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Użyte: \(CleanPhoneWidgetEntry.formatGB(entry.usedBytes)) / \(CleanPhoneWidgetEntry.formatGB(entry.totalBytes))")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }

                Text("Dotknij, aby zoptymalizować")
                    .font(.caption2)
                    .foregroundStyle(.cyan)
            }
            Spacer()
        }
        .padding(16)
    }
}

private struct WidgetBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        let gradient = LinearGradient(
            colors: [Color(red: 0.04, green: 0.22, blue: 0.85), Color(red: 0.02, green: 0.52, blue: 0.88)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(gradient, for: .widget)
        } else {
            content.background(gradient)
        }
    }
}

@main
struct CleanPhoneWidget: Widget {
    let kind: String = "CleanPhoneWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CleanPhoneWidgetProvider()) { entry in
            CleanPhoneWidgetView(entry: entry)
        }
        .configurationDisplayName("Pamięć iPhone'a")
        .description("Podgląd zajętości i wolnego miejsca na iPhonie prosto z ekranu głównego.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
