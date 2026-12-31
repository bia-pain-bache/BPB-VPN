package com.bpb

import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.util.Log

/**
 * On / off / toggle for the VPN without opening the app, from the launcher shortcuts
 * (long-press the app icon) and the home screen widget. Same idea as the v2rayNG shortcuts.
 *
 *  - [ACTION_START]  connect with the last used config
 *  - [ACTION_STOP]   disconnect
 *  - [ACTION_TOGGLE] connect if off, disconnect if on or connecting
 *
 * Starting needs the VPN permission and a saved config, both granted from the app the first
 * time. When one is missing, the app is opened instead.
 */
object VpnControl {
    private const val TAG = "BpbControl"
    const val ACTION_START = "com.bpb.action.START"
    const val ACTION_STOP = "com.bpb.action.STOP"
    const val ACTION_TOGGLE = "com.bpb.action.TOGGLE"

    fun handle(context: Context, action: String?) {
        when (action) {
            ACTION_START -> connect(context)
            ACTION_STOP -> BpbVpnService.stop(context)
            ACTION_TOGGLE -> when (CoreManager.state) {
                CoreManager.State.DISCONNECTED -> connect(context)
                CoreManager.State.CONNECTED, CoreManager.State.CONNECTING -> BpbVpnService.stop(context)
                CoreManager.State.DISCONNECTING -> Unit
            }
        }
    }

    private fun connect(context: Context) {
        if (CoreManager.state != CoreManager.State.DISCONNECTED) return
        if (VpnService.prepare(context) != null || !ConfigStore.hasConfig(context)) {
            context.startActivity(
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            return
        }
        try {
            BpbVpnService.start(context)
        } catch (e: Exception) {
            Log.w(TAG, "Could not start the VPN service", e)
        }
    }
}
