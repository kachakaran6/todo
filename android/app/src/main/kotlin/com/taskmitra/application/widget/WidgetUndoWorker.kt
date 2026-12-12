package com.taskmitra.application.widget

import android.content.Context
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

class WidgetUndoWorker(
    appContext: Context,
    params: WorkerParameters
) : Worker(appContext, params) {

    override fun doWork(): Result {
        WidgetUndoStore.pruneExpired(applicationContext)
        WidgetSyncBridge.refreshAllWidgets(applicationContext)
        return Result.success()
    }

    companion object {
        private const val WORK_NAME = "taskmitra_widget_undo_prune"

        fun schedule(context: Context) {
            val req = OneTimeWorkRequestBuilder<WidgetUndoWorker>()
                .setInitialDelay(WidgetUndoStore.UNDO_WINDOW_MS + 150L, TimeUnit.MILLISECONDS)
                .build()
            WorkManager.getInstance(context.applicationContext)
                .enqueueUniqueWork(WORK_NAME, ExistingWorkPolicy.REPLACE, req)
        }
    }
}
