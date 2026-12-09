import SwiftUI
import WidgetKit

// Lee el JSON que deja la app (lib/domain/widget_snapshot.dart) en el App Group
// y arma una línea de tiempo con un cambio en cada inicio y fin de clase, así
// el widget pasa de "Siguiente" a "Ahora" sin que se abra la app.

private let appGroup = "group.io.github.isaacamp24.ciclope"

struct Snapshot: Decodable {
  struct Klass: Decodable {
    let title: String
    let start: Double
    let end: Double
    let place: String
    let color: Int64
    var startDate: Date { Date(timeIntervalSince1970: start / 1000) }
    var endDate: Date { Date(timeIntervalSince1970: end / 1000) }
    var tint: Color { argb(color) }
  }

  /// Los colores del tema que eligió en la app, para claro y oscuro.
  struct Theme: Decodable {
    struct Shades: Decodable {
      let bg, text, secondary, accent, alert, line: Int64
    }
    let light: Shades
    let dark: Shades
  }

  struct Eval: Decodable {
    let title: String
    let course: String
    let kind: String
    let at: Double
    let allDay: Bool
    var date: Date { Date(timeIntervalSince1970: at / 1000) }
  }

  struct Pending: Decodable {
    let title: String
    let due: Double
    var date: Date { Date(timeIntervalSince1970: due / 1000) }
  }

  let ready: Bool
  let classes: [Klass]?
  let evals: [Eval]?
  let tasks: [Pending]?
  let theme: Theme?

  static func load() -> Snapshot? {
    guard let raw = UserDefaults(suiteName: appGroup)?.string(forKey: "snapshot"),
      let data = raw.data(using: .utf8)
    else { return nil }
    return try? JSONDecoder().decode(Snapshot.self, from: data)
  }
}

func argb(_ v: Int64) -> Color {
  Color(
    red: Double((v >> 16) & 0xFF) / 255,
    green: Double((v >> 8) & 0xFF) / 255,
    blue: Double(v & 0xFF) / 255
  )
}

/// Los colores con que se pinta el widget. Sin tema (la app aún no lo guardó)
/// usa los del sistema con el verde de Bosque.
struct WidgetPalette {
  let bg, text, secondary, accent, alert, line: Color

  init(_ theme: Snapshot.Theme?, dark: Bool) {
    guard let t = theme else {
      bg = Color(UIColor.systemBackground)
      text = .primary
      secondary = .secondary
      accent = dark ? argb(0xC6DE6E) : argb(0x2E4532)
      alert = .red
      line = Color(UIColor.separator)
      return
    }
    let s = dark ? t.dark : t.light
    bg = argb(s.bg)
    text = argb(s.text)
    secondary = argb(s.secondary)
    accent = argb(s.accent)
    alert = argb(s.alert)
    line = argb(s.line)
  }
}

/// Lo que se ve en un momento dado.
struct DayState {
  var ready = false
  var current: Snapshot.Klass?
  var next: Snapshot.Klass?
  /// La que viene después de la que se muestra, si es el mismo día.
  var later: Snapshot.Klass?
  var eval: Snapshot.Eval?
  var evalDays = 0
  var pending = 0
  var overdue = 0

  init(_ s: Snapshot?, at date: Date) {
    guard let s, s.ready else { return }
    ready = true
    let classes = s.classes ?? []
    current = classes.first { $0.startDate <= date && date < $0.endDate }
    next = classes.first { $0.startDate > date }
    let shown = current ?? next
    if let shown {
      later = classes.first {
        $0.startDate >= shown.endDate && Calendar.current.isDate($0.startDate, inSameDayAs: shown.startDate)
      }
    }

    let cal = Calendar.current
    let today = cal.startOfDay(for: date)
    if let e = (s.evals ?? []).first(where: { cal.startOfDay(for: $0.date) >= today }) {
      eval = e
      evalDays = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: e.date)).day ?? 0
    }
    // Igual que "Tareas pendientes" en Hoy: vencidas y lo que vence en 7 días.
    let limit = cal.date(byAdding: .day, value: 8, to: today)!
    let tasks = s.tasks ?? []
    pending = tasks.filter { $0.date < limit }.count
    overdue = tasks.filter { $0.date < date }.count
  }

  static var sample: DayState {
    let now = Date()
    let sample = Snapshot(
      ready: true,
      classes: [
        .init(
          title: "Estadística", start: (now.timeIntervalSince1970 + 1500) * 1000,
          end: (now.timeIntervalSince1970 + 6900) * 1000, place: "A-204", color: 0xFF3B_82C4)
      ],
      evals: [
        .init(
          title: "Examen parcial", course: "Derecho Civil", kind: "Examen",
          at: (now.timeIntervalSince1970 + 3 * 86400) * 1000, allDay: false)
      ],
      tasks: [.init(title: "Informe", due: (now.timeIntervalSince1970 + 86400) * 1000)],
      theme: nil
    )
    return DayState(sample, at: now)
  }
}

struct Entry: TimelineEntry {
  let date: Date
  let state: DayState
  var theme: Snapshot.Theme? = nil
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry {
    Entry(date: Date(), state: .sample)
  }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    let snapshot = Snapshot.load()
    let state = DayState(snapshot, at: Date())
    // En la galería de widgets mostramos un ejemplo si la app aún está vacía.
    completion(
      Entry(
        date: Date(), state: context.isPreview && !state.ready ? .sample : state,
        theme: snapshot?.theme))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let snapshot = Snapshot.load()
    let now = Date()
    let cal = Calendar.current
    let horizon = now.addingTimeInterval(24 * 3600)
    var dates: Set<Date> = [now]
    for c in snapshot?.classes ?? [] {
      for t in [c.startDate, c.endDate] where t > now && t < horizon {
        dates.insert(t)
      }
    }
    // A medianoche cambian los días que faltan y las tareas de la semana.
    dates.insert(cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))!)
    let entries = dates.sorted().map { Entry(date: $0, state: DayState(snapshot, at: $0), theme: snapshot?.theme) }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

// MARK: - Vistas

private let timeFormat: DateFormatter = {
  let f = DateFormatter()
  f.locale = Locale(identifier: "es_PE")
  f.dateFormat = "h:mm a"
  return f
}()

private let weekdayFormat: DateFormatter = {
  let f = DateFormatter()
  f.locale = Locale(identifier: "es_PE")
  f.dateFormat = "EEEE"
  return f
}()

private func time(_ d: Date) -> String { timeFormat.string(from: d) }

private func dayLabel(_ d: Date, from now: Date) -> String {
  let cal = Calendar.current
  if cal.isDate(d, inSameDayAs: now) { return "Siguiente" }
  if let tomorrow = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(d, inSameDayAs: tomorrow) {
    return "Mañana"
  }
  return weekdayFormat.string(from: d).capitalized
}

struct ClassBlock: View {
  let state: DayState
  let date: Date
  let p: WidgetPalette

  var body: some View {
    if !state.ready {
      VStack(alignment: .leading, spacing: 4) {
        Image(systemName: "graduationcap").font(.title2).foregroundColor(p.accent)
        Text("CicloPE").font(.headline)
        Text("Abre la app para empezar.").font(.caption).foregroundColor(p.secondary)
      }
    } else if let c = state.current {
      row(label: "Ahora", klass: c, detail: "hasta \(time(c.endDate))")
    } else if let n = state.next {
      row(label: dayLabel(n.startDate, from: date), klass: n, detail: time(n.startDate))
    } else {
      VStack(alignment: .leading, spacing: 2) {
        Text("CLASES").font(.caption2.weight(.semibold)).foregroundColor(p.secondary)
        Text("Sin clases esta semana").font(.subheadline.weight(.semibold))
      }
    }
  }

  private func row(label: String, klass: Snapshot.Klass, detail: String) -> some View {
    HStack(alignment: .top, spacing: 8) {
      RoundedRectangle(cornerRadius: 2).fill(klass.tint).frame(width: 4)
      VStack(alignment: .leading, spacing: 2) {
        Text(label.uppercased()).font(.caption2.weight(.semibold)).foregroundColor(klass.tint)
        Text(klass.title).font(.headline).lineLimit(2).minimumScaleFactor(0.85)
        Text(klass.place.isEmpty ? detail : "\(detail) · \(klass.place)")
          .font(.caption).foregroundColor(p.secondary).lineLimit(1)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

struct TasksLine: View {
  let state: DayState
  let p: WidgetPalette

  var body: some View {
    if state.ready {
      HStack(spacing: 4) {
        Image(systemName: state.overdue > 0 ? "exclamationmark.circle" : "checklist")
        Text(text).lineLimit(1).minimumScaleFactor(0.8)
      }
      .font(.caption)
      .foregroundColor(state.overdue > 0 ? p.alert : p.secondary)
    }
  }

  private var text: String {
    if state.overdue > 0 {
      let overdue = state.overdue == 1 ? "1 vencida" : "\(state.overdue) vencidas"
      if state.pending > state.overdue { return "\(state.pending) tareas · \(overdue)" }
      return state.overdue == 1 ? "1 tarea vencida" : "\(state.overdue) tareas vencidas"
    }
    switch state.pending {
    case 0: return "Sin tareas esta semana"
    case 1: return "1 tarea esta semana"
    default: return "\(state.pending) tareas esta semana"
    }
  }
}

struct EvalBlock: View {
  let state: DayState
  let p: WidgetPalette

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("PRÓXIMA EVALUACIÓN").font(.caption2.weight(.semibold)).foregroundColor(p.secondary)
      if let e = state.eval {
        Text(countdown).font(.title3.weight(.bold))
          .foregroundColor(state.evalDays <= 3 ? p.alert : p.accent)
        Text(e.title).font(.subheadline.weight(.semibold)).lineLimit(2)
        let detail = [e.course, e.allDay ? "" : time(e.date)].filter { !$0.isEmpty }
        if !detail.isEmpty {
          Text(detail.joined(separator: " · ")).font(.caption).foregroundColor(p.secondary).lineLimit(1)
        }
      } else {
        Text("Nada en los próximos 30 días").font(.subheadline).foregroundColor(p.secondary)
      }
    }
  }

  private var countdown: String {
    switch state.evalDays {
    case 0: return "Hoy"
    case 1: return "Mañana"
    default: return "En \(state.evalDays) días"
    }
  }
}

struct WidgetView: View {
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var scheme
  let entry: Entry

  private var p: WidgetPalette { WidgetPalette(entry.theme, dark: scheme == .dark) }

  var body: some View {
    content.foregroundColor(p.text).widgetBackground(p.bg)
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .systemMedium:
      HStack(alignment: .top, spacing: 14) {
        VStack(alignment: .leading, spacing: 6) {
          ClassBlock(state: entry.state, date: entry.date, p: p)
          if let l = entry.state.later {
            Text("Después: \(l.title) · \(time(l.startDate))")
              .font(.caption).foregroundColor(p.secondary).lineLimit(2)
          }
          Spacer(minLength: 0)
          TasksLine(state: entry.state, p: p)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if entry.state.ready {
          Rectangle().fill(p.line).frame(width: 1)
          EvalBlock(state: entry.state, p: p).frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    default:
      VStack(alignment: .leading, spacing: 6) {
        ClassBlock(state: entry.state, date: entry.date, p: p)
        Spacer(minLength: 0)
        TasksLine(state: entry.state, p: p)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

extension View {
  @ViewBuilder func widgetBackground(_ color: Color) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { color }
    } else {
      padding().background(color)
    }
  }
}

@main
struct MiVidaWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "MiVidaWidget", provider: Provider()) { entry in
      WidgetView(entry: entry)
    }
    .configurationDisplayName("Tu día")
    .description("Tu clase de ahora o la siguiente, tus tareas y la próxima evaluación.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
