package ru.zvonok.zvonok

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONObject
import kotlin.math.roundToInt

/**
 * Домашний виджет «Звонок»: золотая карточка со следующей парой,
 * блоком «сейчас» и точками учебной недели.
 *
 * Данные приходят из Flutter через home_widget в SharedPreferences
 * `HomeWidgetPreferences`, ключ `payload` — JSON, который собирает
 * lib/services/widget_service.dart.
 */
class ScheduleWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { widgetId ->
            appWidgetManager.updateAppWidget(widgetId, buildViews(context))
        }
    }

    companion object {
        private const val PREFS = "HomeWidgetPreferences"
        private const val KEY = "payload"
        private const val DEFAULT_ACCENT = "#D49A35"

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, ScheduleWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            val views = buildViews(context)
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.schedule_widget)
            val payload = readPayload(context)

            views.setImageViewBitmap(
                R.id.widget_bg,
                backgroundBitmap(context, payload?.optString("accent") ?: DEFAULT_ACCENT),
            )

            if (payload == null) {
                views.setTextViewText(R.id.widget_header, "ЗВОНОК")
                views.setTextViewText(R.id.widget_when, "")
                views.setTextViewText(R.id.widget_subject, "Открой приложение")
                views.setTextViewText(R.id.widget_meta, "Расписание появится здесь")
                views.setTextViewText(R.id.widget_now_label, "СЕЙЧАС")
                views.setTextViewText(R.id.widget_now, "—")
                views.setTextViewText(R.id.widget_chip, "")
                bindDots(views, BooleanArray(7), -1)
                bindClick(context, views)
                return views
            }

            views.setTextViewText(
                R.id.widget_header,
                payload.optString("header", "СЛЕДУЮЩАЯ ПАРА"),
            )

            val whenLine = buildString {
                val day = payload.optString("day")
                if (day.isNotEmpty()) append(day)
                val start = payload.optString("timeStart")
                if (start.isNotEmpty() && start != "—") {
                    if (isNotEmpty()) append(" · ")
                    append(start)
                }
            }
            views.setTextViewText(R.id.widget_when, whenLine)
            views.setTextViewText(
                R.id.widget_subject,
                payload.optString("subject", "Пар нет"),
            )
            views.setTextViewText(R.id.widget_meta, payload.optString("meta", ""))

            val size = payload.optInt("textSize", 1)
            val subjectSize = when (size) {
                0 -> 16f
                2 -> 21f
                else -> 18.5f
            }
            views.setTextViewTextSize(
                R.id.widget_subject,
                TypedValue.COMPLEX_UNIT_SP,
                subjectSize,
            )

            views.setTextViewText(
                R.id.widget_now_label,
                if (payload.optBoolean("nowIsLesson", false)) "СЕЙЧАС ИДЁТ" else "СЕЙЧАС",
            )
            views.setTextViewText(
                R.id.widget_now,
                payload.optString("nowTitle", "Свободное время"),
            )
            views.setTextViewText(
                R.id.widget_chip,
                payload.optString("chip", ""),
            )

            val dots = BooleanArray(7)
            val rawDots = payload.optJSONArray("dots")
            if (rawDots != null) {
                for (index in 0 until minOf(7, rawDots.length())) {
                    dots[index] = rawDots.optBoolean(index, false)
                }
            }
            bindDots(views, dots, payload.optInt("todayIndex", -1))

            if (!payload.optBoolean("showDate", true)) {
                views.setViewVisibility(R.id.widget_when, android.view.View.GONE)
            }
            if (!payload.optBoolean("showDots", true)) {
                views.setViewVisibility(R.id.widget_dots, android.view.View.GONE)
            }
            if (!payload.optBoolean("showNowNext", true)) {
                views.setViewVisibility(R.id.widget_now_panel, android.view.View.GONE)
            }

            bindClick(context, views)
            return views
        }

        private fun bindDots(views: RemoteViews, dots: BooleanArray, today: Int) {
            val ids = intArrayOf(
                R.id.widget_dot_1,
                R.id.widget_dot_2,
                R.id.widget_dot_3,
                R.id.widget_dot_4,
                R.id.widget_dot_5,
                R.id.widget_dot_6,
                R.id.widget_dot_7,
            )
            ids.forEachIndexed { index, id ->
                val active = dots.getOrElse(index) { false }
                val alpha = when {
                    index == today -> 235
                    active -> 150
                    else -> 55
                }
                views.setTextColor(id, Color.argb(alpha, 58, 36, 8))
                views.setTextViewTextSize(
                    id,
                    TypedValue.COMPLEX_UNIT_SP,
                    if (index == today) 11f else 9f,
                )
            }
        }

        private fun bindClick(context: Context, views: RemoteViews) {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
        }

        private fun readPayload(context: Context): JSONObject? {
            return try {
                val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                val raw = prefs.getString(KEY, null) ?: return null
                JSONObject(raw)
            } catch (error: Exception) {
                null
            }
        }

        /** Рисует золотой градиент со скруглёнными углами под размер виджета. */
        private fun backgroundBitmap(context: Context, accentHex: String): Bitmap {
            val accent = parseColor(accentHex)
            val width = 720
            val height = 340
            val radius = 56f
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val rect = RectF(0f, 0f, width.toFloat(), height.toFloat())

            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val light = blend(accent, Color.WHITE, 0.34f)
            val deep = blend(accent, Color.BLACK, 0.18f)
            paint.shader = LinearGradient(
                0f,
                0f,
                width.toFloat(),
                height.toFloat(),
                intArrayOf(light, accent, deep),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawRoundRect(rect, radius, radius, paint)

            // Мягкий блик сверху-слева.
            val shine = Paint(Paint.ANTI_ALIAS_FLAG)
            shine.shader = LinearGradient(
                0f,
                0f,
                0f,
                height * 0.55f,
                Color.argb(70, 255, 255, 255),
                Color.TRANSPARENT,
                Shader.TileMode.CLAMP,
            )
            canvas.drawRoundRect(rect, radius, radius, shine)
            return bitmap
        }

        private fun parseColor(raw: String): Int {
            return try {
                Color.parseColor(if (raw.startsWith("#")) raw else "#$raw")
            } catch (error: Exception) {
                Color.parseColor(DEFAULT_ACCENT)
            }
        }

        private fun blend(base: Int, overlay: Int, amount: Float): Int {
            val inverse = 1f - amount
            return Color.rgb(
                (Color.red(base) * inverse + Color.red(overlay) * amount).roundToInt(),
                (Color.green(base) * inverse + Color.green(overlay) * amount).roundToInt(),
                (Color.blue(base) * inverse + Color.blue(overlay) * amount).roundToInt(),
            )
        }
    }
}
