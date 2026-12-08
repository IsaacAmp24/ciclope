package com.mividauniversitaria.mi_vida_universitaria

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

/**
 * Widget "Tu día": la clase de ahora o la siguiente, las tareas de la semana y
 * (desde 4 columnas de ancho) la próxima evaluación.
 *
 * Lee el JSON que deja la app (lib/domain/widget_snapshot.dart). La app además
 * pide redibujarlo al empezar y terminar cada clase y a medianoche
 * (HomeWidget.scheduleWidgetUpdates), así que no hace falta abrirla.
 */
class MiVidaWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    val snapshot = widgetData.getString("snapshot", null)
    for (id in appWidgetIds) {
      val wide = appWidgetManager.getAppWidgetOptions(id)
          .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) >= 250
      appWidgetManager.updateAppWidget(id, render(context, snapshot, wide))
    }
  }

  override fun onAppWidgetOptionsChanged(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetId: Int,
      newOptions: Bundle,
  ) {
    super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
    onUpdate(context, appWidgetManager, intArrayOf(appWidgetId))
  }

  private fun render(context: Context, raw: String?, wide: Boolean): RemoteViews {
    val views = RemoteViews(context.packageName, R.layout.mi_vida_widget)
    views.setOnClickPendingIntent(
        R.id.widget_root,
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
    )
    val accent = ContextCompat.getColor(context, R.color.widget_accent)
    val alert = ContextCompat.getColor(context, R.color.widget_alert)
    val secondary = ContextCompat.getColor(context, R.color.widget_secondary)

    val state = raw?.let { runCatching { DayState(JSONObject(it), Date()) }.getOrNull() }
    if (state == null || !state.ready) {
      views.setTextViewText(R.id.class_label, "Mi vida U")
      views.setTextColor(R.id.class_label, accent)
      views.setTextViewText(R.id.class_title, "Abre la app")
      views.setTextViewText(R.id.class_detail, "para empezar.")
      views.setInt(R.id.class_bar, "setColorFilter", accent)
      views.setViewVisibility(R.id.class_later, View.GONE)
      views.setTextViewText(R.id.tasks, "")
      views.setViewVisibility(R.id.divider, View.GONE)
      views.setViewVisibility(R.id.eval_column, View.GONE)
      return views
    }

    // Clase
    val shown = state.current ?: state.next
    if (shown == null) {
      views.setTextViewText(R.id.class_label, "Clases")
      views.setTextColor(R.id.class_label, secondary)
      views.setTextViewText(R.id.class_title, "Sin clases esta semana")
      views.setTextViewText(R.id.class_detail, "")
      views.setInt(R.id.class_bar, "setColorFilter", secondary)
    } else {
      val label = if (state.current != null) "Ahora" else dayLabel(shown.start, state.now)
      val detail =
          if (state.current != null) "hasta ${time(shown.end)}" else time(shown.start)
      views.setTextViewText(R.id.class_label, label)
      views.setTextColor(R.id.class_label, shown.color)
      views.setTextViewText(R.id.class_title, shown.title)
      views.setTextViewText(
          R.id.class_detail, if (shown.place.isEmpty()) detail else "$detail · ${shown.place}")
      views.setInt(R.id.class_bar, "setColorFilter", shown.color)
    }
    val later = state.later
    if (wide && later != null) {
      views.setTextViewText(R.id.class_later, "Después: ${later.title} · ${time(later.start)}")
      views.setViewVisibility(R.id.class_later, View.VISIBLE)
    } else {
      views.setViewVisibility(R.id.class_later, View.GONE)
    }

    // Tareas
    views.setTextViewText(R.id.tasks, state.tasksText())
    views.setTextColor(R.id.tasks, if (state.overdue > 0) alert else secondary)

    // Evaluación
    views.setViewVisibility(R.id.divider, if (wide) View.VISIBLE else View.GONE)
    views.setViewVisibility(R.id.eval_column, if (wide) View.VISIBLE else View.GONE)
    val eval = state.eval
    if (eval == null) {
      views.setTextViewText(R.id.eval_countdown, "")
      views.setTextViewText(R.id.eval_title, "Nada en los próximos 30 días")
      views.setTextViewText(R.id.eval_detail, "")
    } else {
      views.setTextViewText(
          R.id.eval_countdown,
          when (state.evalDays) {
            0 -> "Hoy"
            1 -> "Mañana"
            else -> "En ${state.evalDays} días"
          },
      )
      views.setTextColor(R.id.eval_countdown, if (state.evalDays <= 3) alert else accent)
      views.setTextViewText(R.id.eval_title, eval.title)
      views.setTextViewText(
          R.id.eval_detail,
          listOf(eval.course, if (eval.allDay) "" else time(eval.at))
              .filter { it.isNotEmpty() }
              .joinToString(" · "),
      )
    }
    return views
  }
}

private val locale = Locale("es", "PE")

private fun time(d: Date) = SimpleDateFormat("h:mm a", locale).format(d)

private fun startOfDay(d: Date): Calendar =
    Calendar.getInstance().apply {
      time = d
      set(Calendar.HOUR_OF_DAY, 0)
      set(Calendar.MINUTE, 0)
      set(Calendar.SECOND, 0)
      set(Calendar.MILLISECOND, 0)
    }

/** Días de calendario entre dos fechas (no múltiplos de 24 h, por el horario de verano). */
private fun daysBetween(from: Date, to: Date): Int {
  val a = startOfDay(from)
  val b = startOfDay(to)
  var days = 0
  while (a.before(b)) {
    a.add(Calendar.DAY_OF_YEAR, 1)
    days++
  }
  return days
}

private fun dayLabel(d: Date, now: Date): String =
    when (daysBetween(now, d)) {
      0 -> "Siguiente"
      1 -> "Mañana"
      else -> SimpleDateFormat("EEEE", locale).format(d).replaceFirstChar { it.uppercase(locale) }
    }

private class Klass(o: JSONObject) {
  val title: String = o.optString("title")
  val start = Date(o.optLong("start"))
  val end = Date(o.optLong("end"))
  val place: String = o.optString("place")
  val color: Int = o.optLong("color").toInt()
}

private class Eval(o: JSONObject) {
  val title: String = o.optString("title")
  val course: String = o.optString("course")
  val at = Date(o.optLong("at"))
  val allDay = o.optBoolean("allDay")
}

/** Lo que se ve en un momento dado. Igual que DayState en el widget de iOS. */
private class DayState(o: JSONObject, val now: Date) {
  val ready = o.optBoolean("ready")
  private val classes = o.optJSONArray("classes").objects().map(::Klass)
  val current = classes.firstOrNull { !it.start.after(now) && now.before(it.end) }
  val next = classes.firstOrNull { it.start.after(now) }
  val later: Klass?
  val eval: Eval?
  val evalDays: Int
  val pending: Int
  val overdue: Int

  init {
    val shown = current ?: next
    later =
        shown?.let { s ->
          classes.firstOrNull { !it.start.before(s.end) && daysBetween(s.start, it.start) == 0 }
        }
    val today = startOfDay(now).time
    eval = o.optJSONArray("evals").objects().map(::Eval).firstOrNull { !startOfDay(it.at).time.before(today) }
    evalDays = eval?.let { daysBetween(now, it.at) } ?: 0
    // Igual que "Tareas pendientes" en Hoy: vencidas y lo que vence en 7 días.
    val limit = startOfDay(now).apply { add(Calendar.DAY_OF_YEAR, 8) }.time
    val dues = o.optJSONArray("tasks").objects().map { Date(it.optLong("due")) }
    pending = dues.count { it.before(limit) }
    overdue = dues.count { it.before(now) }
  }

  fun tasksText(): String {
    if (overdue > 0) {
      val o = if (overdue == 1) "1 vencida" else "$overdue vencidas"
      if (pending > overdue) return "$pending tareas · $o"
      return if (overdue == 1) "1 tarea vencida" else "$overdue tareas vencidas"
    }
    return when (pending) {
      0 -> "Sin tareas esta semana"
      1 -> "1 tarea esta semana"
      else -> "$pending tareas esta semana"
    }
  }
}

private fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).map { getJSONObject(it) }
