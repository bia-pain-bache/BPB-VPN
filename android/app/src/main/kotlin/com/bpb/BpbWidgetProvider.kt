package com.bpb

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Shader
import android.widget.RemoteViews

/**
 * 1x1 widget that mirrors the app's large power button:
 * disconnected = primaryContainer, connected = green, busy = primary with a progress ring.
 */
class BpbWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        manager.updateAppWidget(appWidgetIds, buildViews(context))
    }

    companion object {
        private const val CONNECTED_GREEN = 0xFF1FA463.toInt()

        fun updateAll(context: Context) {
            if (!context.packageManager.hasSystemFeature(android.content.pm.PackageManager.FEATURE_APP_WIDGETS)) return
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, BpbWidgetProvider::class.java))
            if (ids.isEmpty()) return
            manager.updateAppWidget(ids, buildViews(context))
        }

        private fun buildViews(context: Context): RemoteViews {
            val state = CoreManager.state
            val theme = context.getSharedPreferences("bpb_widget_theme", Context.MODE_PRIVATE)
            val primary = theme.getInt("primary", 0xFF2F6BFF.toInt())
            val onPrimary = theme.getInt("onPrimary", 0xFFFFFFFF.toInt())
            val primaryContainer = theme.getInt("primaryContainer", 0xFFDCE2FF.toInt())
            val onPrimaryContainer = theme.getInt("onPrimaryContainer", 0xFF001849.toInt())

            val connected = state == CoreManager.State.CONNECTED
            val busy = state == CoreManager.State.CONNECTING ||
                state == CoreManager.State.DISCONNECTING

            // Keep the exact state palette used by StatusCard._PowerButton.
            val fill = when (state) {
                CoreManager.State.CONNECTED -> CONNECTED_GREEN
                CoreManager.State.DISCONNECTED -> primaryContainer
                else -> primary
            }
            val iconColor = when (state) {
                CoreManager.State.CONNECTED -> android.graphics.Color.WHITE
                CoreManager.State.DISCONNECTED -> onPrimaryContainer
                else -> onPrimary
            }

            val views = RemoteViews(context.packageName, R.layout.widget_bpb)
            views.setImageViewBitmap(R.id.widget_bg_fill, makeButtonBitmap(context, fill))
            views.setImageViewBitmap(
                R.id.widget_power,
                makePowerBitmap(context, iconColor, !connected && !busy)
            )
            views.setViewVisibility(
                R.id.widget_busy_ring,
                if (busy) android.view.View.VISIBLE else android.view.View.GONE
            )
            // Launcher labels are white; do not use onSurface (which is dark in dark mode).
            views.setTextColor(R.id.widget_label, android.graphics.Color.WHITE)
            views.setContentDescription(
                R.id.widget_root,
                when (state) {
                    CoreManager.State.CONNECTED -> "BPB, connected. Tap to disconnect."
                    CoreManager.State.CONNECTING -> "BPB, connecting. Tap to cancel."
                    CoreManager.State.DISCONNECTING -> "BPB, disconnecting."
                    CoreManager.State.DISCONNECTED -> "BPB, disconnected. Tap to connect."
                }
            )
            views.setOnClickPendingIntent(R.id.widget_root, clickIntent(context))
            return views
        }

        /** Recreates the app's soft top-left highlight and coloured drop glow. */
        private fun makeButtonBitmap(context: Context, color: Int): Bitmap {
            val density = context.resources.displayMetrics.density
            val size = (64 * density).toInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val center = size / 2f
            val radius = 27 * density

            val shadow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                setShadowLayer(8 * density, 0f, 4 * density, 0x50000000)
            }
            canvas.drawCircle(center, center, radius, shadow)

            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = android.graphics.LinearGradient(
                    center - radius, center - radius,
                    center + radius, center + radius,
                    blend(color, android.graphics.Color.WHITE, 0.18f),
                    color,
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawCircle(center, center, radius, fill)
            return bitmap
        }

        private fun makePowerBitmap(context: Context, iconColor: Int, off: Boolean): Bitmap {
            val size = (32 * context.resources.displayMetrics.density + 0.5f).toInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            if (off) canvas.rotate(180f, size / 2f, size / 2f)
            context.getDrawable(R.drawable.ic_power)?.mutate()?.apply {
                setBounds(0, 0, size, size)
                setTint(iconColor)
                draw(canvas)
            }
            return bitmap
        }

        private fun blend(from: Int, to: Int, amount: Float): Int {
            val inverse = 1f - amount
            val a = (android.graphics.Color.alpha(from) * inverse + android.graphics.Color.alpha(to) * amount).toInt()
            val r = (android.graphics.Color.red(from) * inverse + android.graphics.Color.red(to) * amount).toInt()
            val g = (android.graphics.Color.green(from) * inverse + android.graphics.Color.green(to) * amount).toInt()
            val b = (android.graphics.Color.blue(from) * inverse + android.graphics.Color.blue(to) * amount).toInt()
            return android.graphics.Color.argb(a, r, g, b)
        }

        private fun clickIntent(context: Context): PendingIntent = PendingIntent.getActivity(
            context, 0,
            Intent(context, VpnControlActivity::class.java)
                .setAction(VpnControl.ACTION_TOGGLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }
}
