package com.sevanest.worker.sevanest_worker_app

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class MainActivityNativeTest {

    private lateinit var activity: Activity
    private lateinit var handler: NativeLocationChannelHandler
    private lateinit var locationManager: LocationManager

    private class RecordingResult : MethodChannel.Result {
        var successCount = 0
        var errorCount = 0
        var notImplementedCount = 0
        var lastSuccess: Any? = null
        var lastErrorCode: String? = null
        var lastErrorMessage: String? = null

        override fun success(result: Any?) {
            successCount++
            lastSuccess = result
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            errorCount++
            lastErrorCode = errorCode
            lastErrorMessage = errorMessage
        }

        override fun notImplemented() {
            notImplementedCount++
        }
    }

    @Before
    fun setUp() {
        activity = Robolectric.buildActivity(Activity::class.java).create().get()
        handler = NativeLocationChannelHandler(activity)
        locationManager = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    }

    @Test
    fun nat001_isLocationServiceEnabledTrueWhenGpsOrNetworkOn() {
        val shadowLm = Shadows.shadowOf(locationManager)
        shadowLm.setProviderEnabled(LocationManager.GPS_PROVIDER, true)
        shadowLm.setProviderEnabled(LocationManager.NETWORK_PROVIDER, false)

        val gpsResult = RecordingResult()
        handler.onMethodCall(MethodCall("isLocationServiceEnabled", null), gpsResult)
        assertEquals(true, gpsResult.lastSuccess)

        shadowLm.setProviderEnabled(LocationManager.GPS_PROVIDER, false)
        shadowLm.setProviderEnabled(LocationManager.NETWORK_PROVIDER, true)
        val netResult = RecordingResult()
        handler.onMethodCall(MethodCall("isLocationServiceEnabled", null), netResult)
        assertEquals(true, netResult.lastSuccess)
    }

    @Test
    fun nat002_checkPermissionFalseWhenDenied() {
        Shadows.shadowOf(RuntimeEnvironment.getApplication()).denyPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION
        )
        val result = RecordingResult()
        handler.onMethodCall(MethodCall("checkPermission", null), result)
        assertEquals(false, result.lastSuccess)
    }

    @Test
    fun nat003_getCurrentPositionReturnsPermissionDeniedWithoutPermission() {
        Shadows.shadowOf(RuntimeEnvironment.getApplication()).denyPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION
        )
        val result = RecordingResult()
        handler.onMethodCall(MethodCall("getCurrentPosition", null), result)
        assertEquals("PERMISSION_DENIED", result.lastErrorCode)
        assertEquals(0, result.successCount)
    }

    @Test
    fun nat004_getCurrentPositionReturnsServiceDisabledWhenProvidersOff() {
        Shadows.shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION
        )
        val shadowLm = Shadows.shadowOf(locationManager)
        shadowLm.setProviderEnabled(LocationManager.GPS_PROVIDER, false)
        shadowLm.setProviderEnabled(LocationManager.NETWORK_PROVIDER, false)

        val result = RecordingResult()
        handler.onMethodCall(MethodCall("getCurrentPosition", null), result)
        assertEquals("SERVICE_DISABLED", result.lastErrorCode)
        assertEquals(0, result.successCount)
    }

    @Test
    fun nat005_getCurrentPositionReturnsUnavailableWhenNoLastKnownLocation() {
        Shadows.shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION
        )
        val shadowLm = Shadows.shadowOf(locationManager)
        shadowLm.setProviderEnabled(LocationManager.GPS_PROVIDER, true)
        shadowLm.setLastKnownLocation(LocationManager.GPS_PROVIDER, null)
        shadowLm.setLastKnownLocation(LocationManager.NETWORK_PROVIDER, null)

        val result = RecordingResult()
        handler.onMethodCall(MethodCall("getCurrentPosition", null), result)
        assertEquals("UNAVAILABLE", result.lastErrorCode)

        val loc = Location(LocationManager.GPS_PROVIDER).apply {
            latitude = 17.4483
            longitude = 78.3915
        }
        shadowLm.setLastKnownLocation(LocationManager.GPS_PROVIDER, loc)
        val okResult = RecordingResult()
        handler.onMethodCall(MethodCall("getCurrentPosition", null), okResult)
        @Suppress("UNCHECKED_CAST")
        val coords = okResult.lastSuccess as? Map<String, Double>
        assertNotNull(coords)
        assertEquals(17.4483, coords!!["latitude"]!!, 0.0001)
    }

    @Test
    fun nat006_pendingPermissionResultCompletedOnceOnCallback() {
        Shadows.shadowOf(RuntimeEnvironment.getApplication()).denyPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION
        )
        val result = RecordingResult()
        handler.onMethodCall(MethodCall("requestPermission", null), result)
        assertEquals(0, result.successCount)

        handler.onRequestPermissionsResult(
            NativeLocationChannelHandler.PERMISSION_REQUEST_CODE,
            intArrayOf(PackageManager.PERMISSION_GRANTED)
        )
        assertEquals(1, result.successCount)
        assertEquals(true, result.lastSuccess)
        assertNull(handler.pendingPermissionResult)

        // Second callback must not complete the same result twice
        handler.onRequestPermissionsResult(
            NativeLocationChannelHandler.PERMISSION_REQUEST_CODE,
            intArrayOf(PackageManager.PERMISSION_DENIED)
        )
        assertEquals(1, result.successCount)
        assertTrue(result.lastSuccess as Boolean)
    }

    @Test
    fun nat007_unknownChannelMethodReturnsNotImplemented() {
        val result = RecordingResult()
        handler.onMethodCall(MethodCall("nonExistentMethod", null), result)
        assertEquals(1, result.notImplementedCount)
        assertEquals(0, result.successCount)
        assertEquals(0, result.errorCount)
    }

    @Test
    fun nat008_notificationChannelCreatedOnApi26Plus() {
        val nm = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        NotificationChannelHelper.createNotificationChannel(activity)
        val channel = nm.getNotificationChannel(NotificationChannelHelper.CHANNEL_ID)
        assertNotNull(channel)
        assertEquals("SevaNest Notifications", channel.name.toString())
        assertEquals(NotificationManager.IMPORTANCE_HIGH, channel.importance)
        assertFalse(channel.id.isBlank())
    }
}
