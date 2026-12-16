package com.follow.clash.common

import android.content.ComponentName

object Components {
    // The application id and the prefix of the method channels shared with Dart
    // (lib/common/constant.dart packageName).
    const val PACKAGE_NAME = "com.follow.clash.xf"

    // The app module's namespace; its components live under this class prefix.
    private const val CLASS_PREFIX = "com.follow.clash"

    val mainActivity =
        ComponentName(GlobalState.packageName, "$CLASS_PREFIX.MainActivity")

    val quickActionActivity =
        ComponentName(GlobalState.packageName, "$CLASS_PREFIX.QuickActionActivity")

    val serviceBroadcastReceiver =
        ComponentName(GlobalState.packageName, "$CLASS_PREFIX.ServiceBroadcastReceiver")

    val bootRestoreReceiver =
        ComponentName(GlobalState.packageName, "$CLASS_PREFIX.BootRestoreReceiver")
}
