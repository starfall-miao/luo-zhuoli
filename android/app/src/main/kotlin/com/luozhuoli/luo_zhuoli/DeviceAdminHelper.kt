package com.luozhuoli.luo_zhuoli

import android.app.admin.DeviceAdminReceiver
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.Toast

/** Device-admin receiver declared in AndroidManifest.xml + res/xml/device_admin.xml. */
class LuoDeviceAdminReceiver : DeviceAdminReceiver() {

    override fun onEnabled(context: Context, intent: Intent) {
        toast(context, "落·卓理 设备管理员已启用")
    }

    override fun onDisabled(context: Context, intent: Intent) {
        toast(context, "落·卓理 设备管理员已停用")
    }

    override fun onPasswordChanged(context: Context, intent: Intent) {
        // no-op
    }

    private fun toast(context: Context, message: String) {
        try {
            Toast.makeText(context, message, Toast.LENGTH_SHORT).show()
        } catch (_: Throwable) {
        }
    }
}

/** Convenience wrapper around [DevicePolicyManager] – never throws. */
object DeviceAdminHelper {

    @JvmStatic
    fun componentName(context: Context): ComponentName =
        ComponentName(context, LuoDeviceAdminReceiver::class.java)

    @JvmStatic
    fun isAdminActive(context: Context): Boolean = try {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
        dpm?.isAdminActive(componentName(context)) == true
    } catch (t: Throwable) {
        false
    }

    /** Builds the intent that shows the system "activate device administrator" dialog. */
    @JvmStatic
    fun requestIntent(context: Context, explanation: String): Intent {
        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN)
        intent.putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, componentName(context))
        intent.putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, explanation)
        return intent
    }

    @JvmStatic
    fun removeAdmin(context: Context): Boolean = try {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            ?: return false
        if (!dpm.isAdminActive(componentName(context))) return true
        dpm.removeActiveAdmin(componentName(context))
        true
    } catch (t: Throwable) {
        false
    }

    @JvmStatic
    fun lockNow(context: Context): Boolean = try {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            ?: return false
        if (!dpm.isAdminActive(componentName(context))) return false
        dpm.lockNow()
        true
    } catch (t: Throwable) {
        false
    }

    /**
     * Wipes the device. Since Android 14 a plain device admin is no longer allowed to
     * call [DevicePolicyManager.wipeData] – the failure is reported as `false`.
     */
    @JvmStatic
    fun wipeData(context: Context, reason: String): Boolean = try {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            ?: return false
        if (!dpm.isAdminActive(componentName(context))) return false
        dpm.wipeData(0)
        true
    } catch (t: Throwable) {
        false
    }

    /** Minimum password length policy. Returns the applied value, or -1 on failure. */
    @JvmStatic
    fun setPasswordMinimumLength(context: Context, length: Int): Int = try {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            ?: return -1
        if (!dpm.isAdminActive(componentName(context))) return -1
        dpm.setPasswordMinimumLength(componentName(context), length.coerceIn(0, 16))
        dpm.passwordMinimumLength  // read-back so callers know the effective value
    } catch (t: Throwable) {
        -1
    }

    @JvmStatic
    fun resetPassword(context: Context, password: String): Boolean = try {
        val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            ?: return false
        if (!dpm.isAdminActive(componentName(context))) return false
        dpm.resetPassword(password, 0)
        true
    } catch (t: Throwable) {
        false
    }
}
