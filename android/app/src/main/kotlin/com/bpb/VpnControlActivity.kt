package com.bpb

import android.app.Activity
import android.os.Bundle

/**
 * Target of the launcher shortcuts (long-press the app icon) and of the widget. It has no UI: it
 * runs the action and closes. Going through an activity lets Android start the VPN service and
 * open the app when set-up is missing, since the user has just tapped something.
 */
class VpnControlActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        VpnControl.handle(this, intent?.action)
        finish()
    }
}
