import SwiftUI
import WidgetKit

// Must match WidgetSync.appGroupId in lib/services/widget_sync.dart and the
// App Group capability on both the Runner and MileageWidget targets.
private let appGroupId = "group.com.techknights.tankful"

// The `homeWidget` query item is how the home_widget plugin recognises taps.
private let refuelURL = URL(string: "tankful://refuel?homeWidget")!

// MARK: - Data

struct MileageEntry: TimelineEntry {
  let date: Date
  let hasData: Bool
  let value: String
  let unit: String
  /// "better", "worse", "even" or "none".
  let trend: String
  let trendText: String
  let average: String
  let best: String
  let lastFill: Date?
  let lastFillFallback: String
  let vehicle: String
  /// "car", "bike", "scooter" or "truck".
  let vehicleType: String
  /// 0...1, where 1 is the personal best.
  let gauge: Double
  let gaugeAverage: Double

  static let sample = MileageEntry(
    date: .now, hasData: true, value: "15.2", unit: "km/L", trend: "better",
    trendText: "6% better than avg", average: "Avg 14.9", best: "Best 16.8",
    lastFill: .now.addingTimeInterval(-3 * 86_400), lastFillFallback: "",
    vehicle: "My car", vehicleType: "car", gauge: 0.9, gaugeAverage: 0.82)

  /// Reads what the Flutter app saved with HomeWidget.saveWidgetData.
  static func load(now: Date = .now) -> MileageEntry {
    let d = UserDefaults(suiteName: appGroupId)
    let ms = Double(d?.string(forKey: "tf_last_ms") ?? "")
    return MileageEntry(
      date: now,
      hasData: d?.bool(forKey: "tf_has_data") ?? false,
      value: d?.string(forKey: "tf_value") ?? "--",
      unit: d?.string(forKey: "tf_unit") ?? "",
      trend: d?.string(forKey: "tf_trend") ?? "none",
      trendText: d?.string(forKey: "tf_trend_text") ?? "Tap to log a fill-up",
      average: d?.string(forKey: "tf_avg") ?? "Avg --",
      best: d?.string(forKey: "tf_best") ?? "Best --",
      lastFill: ms.map { Date(timeIntervalSince1970: $0 / 1000) },
      lastFillFallback: d?.string(forKey: "tf_last") ?? "No fill-ups yet",
      vehicle: d?.string(forKey: "tf_vehicle") ?? "My car",
      vehicleType: d?.string(forKey: "tf_vehicle_type") ?? "car",
      gauge: Double(d?.integer(forKey: "tf_gauge") ?? 0) / 100,
      gaugeAverage: Double(d?.integer(forKey: "tf_gauge_avg") ?? 0) / 100)
  }

  /// "Last fill: 3 days ago"; recomputed at each midnight refresh.
  var lastFillText: String {
    guard let lastFill else { return lastFillFallback }
    let cal = Calendar.current
    let days = cal.dateComponents(
      [.day], from: cal.startOfDay(for: lastFill), to: cal.startOfDay(for: date)
    ).day ?? 0
    let when: String
    switch days {
    case ..<1: when = "today"
    case 1: when = "yesterday"
    case 2..<7: when = "\(days) days ago"
    default: when = lastFill.formatted(.dateTime.month(.abbreviated).day())
    }
    return "Last fill: \(when)"
  }
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> MileageEntry { .sample }

  func getSnapshot(in context: Context, completion: @escaping (MileageEntry) -> Void) {
    // The widget gallery shows sample data until the user has real numbers.
    let entry = MileageEntry.load()
    completion(context.isPreview && !entry.hasData ? .sample : entry)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MileageEntry>) -> Void) {
    // The app reloads the widget whenever data changes; this refresh only
    // keeps "today" / "yesterday" correct.
    let tomorrow = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400))
    completion(Timeline(entries: [.load()], policy: .after(tomorrow)))
  }
}

// MARK: - Style

private enum Night {
  static let volt = Color(red: 0.843, green: 1.0, blue: 0.235)
  static let ember = Color(red: 1.0, green: 0.478, blue: 0.271)
  static let aqua = Color(red: 0.271, green: 0.851, blue: 1.0)
  static let muted = Color(red: 0.596, green: 0.631, blue: 0.702)
  static let track = Color.white.opacity(0.10)
  static let top = Color(red: 0.102, green: 0.125, blue: 0.188)
  static let bottom = Color(red: 0.055, green: 0.067, blue: 0.090)
}

private extension MileageEntry {
  var trendColor: Color {
    switch trend {
    case "better": Night.volt
    case "worse": Night.ember
    default: Night.muted
    }
  }

  var vehicleSymbol: String {
    switch vehicleType {
    case "bike", "scooter": "scooter"
    case "truck": "truck.box.fill"
    default: "car.fill"
    }
  }

  var trendSymbol: String? {
    switch trend {
    case "better": "arrow.up.right"
    case "worse": "arrow.down.right"
    default: nil
    }
  }
}

// MARK: - Views

/// 270° instrument gauge, drawn natively so it stays crisp at every size.
struct GaugeRing: View {
  let entry: MileageEntry
  var lineWidth: CGFloat = 9
  var valueSize: CGFloat = 30

  private let sweep = 0.75  // 270° of the circle

  var body: some View {
    ZStack {
      Circle()
        .trim(from: 0, to: sweep)
        .stroke(Night.track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        .rotationEffect(.degrees(135))

      Circle()
        .trim(from: 0, to: sweep * min(max(entry.gauge, 0), 1))
        .stroke(
          AngularGradient(
            colors: [Night.aqua, Night.volt],
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(270)),
          style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        )
        .rotationEffect(.degrees(135))
        .widgetAccentable()

      if entry.hasData && entry.gaugeAverage > 0 {
        // Average marker: a small notch just inside the track. Angles are
        // clockwise from 12 o'clock; the arc starts at 225° (bottom-left).
        GeometryReader { geo in
          let radius = min(geo.size.width, geo.size.height) / 2
          Capsule()
            .fill(.white.opacity(0.85))
            .frame(width: 3, height: lineWidth * 0.9)
            .offset(y: -(radius - lineWidth * 1.7))
            .rotationEffect(.degrees(225 + 270 * entry.gaugeAverage))
            .frame(width: geo.size.width, height: geo.size.height)
        }
      }

      VStack(spacing: 0) {
        Text(entry.value)
          .font(.system(size: valueSize, weight: .bold, design: .rounded))
          .monospacedDigit()
          .minimumScaleFactor(0.6)
          .lineLimit(1)
          .foregroundStyle(.white)
          .contentTransition(.numericText())
        Text(entry.unit)
          .font(.system(size: valueSize * 0.36, weight: .semibold, design: .rounded))
          .foregroundStyle(Night.volt)
          .widgetAccentable()
      }
      .padding(lineWidth * 1.6)
    }
    .padding(lineWidth / 2)
  }
}

struct TrendLabel: View {
  let entry: MileageEntry
  var size: CGFloat = 11

  var body: some View {
    HStack(spacing: 3) {
      if let symbol = entry.trendSymbol {
        Image(systemName: symbol).font(.system(size: size, weight: .bold))
      }
      Text(entry.trendText)
        .font(.system(size: size, weight: .semibold, design: .rounded))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
    .foregroundStyle(entry.trendColor)
  }
}

struct SmallView: View {
  let entry: MileageEntry

  var body: some View {
    VStack(spacing: 2) {
      Text(entry.vehicle.uppercased())
        .font(.system(size: 10, weight: .semibold))
        .tracking(1.4)
        .lineLimit(1)
        .foregroundStyle(Night.muted)
      GaugeRing(entry: entry)
      TrendLabel(entry: entry)
    }
  }
}

struct MediumView: View {
  let entry: MileageEntry

  var body: some View {
    HStack(spacing: 14) {
      GaugeRing(entry: entry, lineWidth: 10, valueSize: 32)
        .frame(maxWidth: 130)
      VStack(alignment: .leading, spacing: 3) {
        Label(entry.vehicle.uppercased(), systemImage: entry.vehicleSymbol)
          .font(.system(size: 10, weight: .semibold))
          .tracking(1.2)
          .foregroundStyle(Night.muted)
          .lineLimit(1)
        TrendLabel(entry: entry, size: 13)
        Text("\(entry.average)  ·  \(entry.best)")
          .font(.system(size: 12, weight: .medium, design: .rounded))
          .monospacedDigit()
          .foregroundStyle(.white)
          .lineLimit(1)
        Text(entry.lastFillText)
          .font(.system(size: 11))
          .foregroundStyle(Night.muted)
          .lineLimit(1)
        Spacer(minLength: 4)
        Label("Log fuel", systemImage: "fuelpump.fill")
          .font(.system(size: 12, weight: .bold, design: .rounded))
          .foregroundStyle(Color(red: 0.08, green: 0.10, blue: 0))
          .padding(.horizontal, 12)
          .padding(.vertical, 6)
          .background(Capsule().fill(Night.volt))
          .widgetAccentable()
      }
      Spacer(minLength: 0)
    }
  }
}

struct MileageWidgetView: View {
  let entry: MileageEntry
  @Environment(\.widgetFamily) private var family

  var body: some View {
    switch family {
    case .systemMedium:
      MediumView(entry: entry)
    case .accessoryCircular:
      Gauge(value: entry.gauge) {
        Image(systemName: entry.vehicleSymbol)
      } currentValueLabel: {
        Text(entry.value).monospacedDigit()
      }
      .gaugeStyle(.accessoryCircular)
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 1) {
        Label("\(entry.value) \(entry.unit)", systemImage: "fuelpump.fill")
          .font(.headline)
          .widgetAccentable()
        Text(entry.trendText).font(.caption)
        Text(entry.lastFillText).font(.caption2).foregroundStyle(.secondary)
      }
    case .accessoryInline:
      Label("\(entry.value) \(entry.unit)", systemImage: "fuelpump.fill")
    default:
      SmallView(entry: entry)
    }
  }
}

// MARK: - Widget

struct MileageWidget: Widget {
  // Must match WidgetSync.iOSKind in lib/services/widget_sync.dart.
  let kind = "MileageWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      MileageWidgetView(entry: entry)
        .widgetURL(refuelURL)
        .containerBackground(for: .widget) {
          // Removed automatically in tinted, clear (Liquid Glass) and
          // Lock Screen modes, where the system draws its own material.
          LinearGradient(colors: [Night.top, Night.bottom], startPoint: .top, endPoint: .bottom)
        }
    }
    .configurationDisplayName("Tankful mileage")
    .description("Your latest mileage at a glance. Tap to log a fill-up.")
    .supportedFamilies([
      .systemSmall, .systemMedium,
      .accessoryCircular, .accessoryRectangular, .accessoryInline,
    ])
  }
}

@main
struct TankfulWidgets: WidgetBundle {
  var body: some Widget {
    MileageWidget()
  }
}

#Preview("Small", as: .systemSmall) {
  MileageWidget()
} timeline: {
  MileageEntry.sample
}

#Preview("Medium", as: .systemMedium) {
  MileageWidget()
} timeline: {
  MileageEntry.sample
}
