package com.plant.common

import android.content.Intent
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WateringNotificationIntentTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    @Test
    fun notificationCanStartTheSameTaskAsTheLauncher() {
        val launcher = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .setClass(context, MainActivity::class.java)
        val intent = wateringNotificationIntent(
            context,
            mapOf("type" to "watering_reminder", "plantId" to "7"),
        )

        // 런처와 같은 진입점인지 검사한다. 실제 작업 재사용과 카드 수는 실기기에서 확인한다.
        assertTrue("알림과 앱 아이콘의 진입점이 다릅니다", launcher.filterEquals(intent))
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_CLEAR_TOP != 0)
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_SINGLE_TOP != 0)
        val splitOrClearTask = Intent.FLAG_ACTIVITY_MULTIPLE_TASK or
            Intent.FLAG_ACTIVITY_NEW_DOCUMENT or Intent.FLAG_ACTIVITY_CLEAR_TASK
        assertEquals(0, intent.flags and splitOrClearTask)
    }

    @Test
    fun notificationsKeepTheirOwnDestination() {
        val first = wateringNotificationIntent(
            context,
            mapOf("type" to "watering_reminder", "plantId" to "7", "placeCode" to "garden"),
        )
        val second = wateringNotificationIntent(
            context,
            mapOf("type" to "watering_reminder", "plantId" to "8"),
        )

        assertEquals("watering_reminder", first.getStringExtra("type"))
        assertEquals("7", first.getStringExtra("plantId"))
        assertEquals("garden", first.getStringExtra("placeCode"))
        assertEquals("watering_reminder", second.getStringExtra("type"))
        assertEquals("8", second.getStringExtra("plantId"))
        assertNull(second.getStringExtra("placeCode"))
    }
}
