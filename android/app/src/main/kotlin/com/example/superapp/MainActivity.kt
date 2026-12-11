package com.example.superapp

import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "app.bb20linkfinder/browser"
    private val UPI_CHANNEL = "app.superapp/upi"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Native CRED / UPI Payment Intent Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPI_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "launchCredPay" -> {
                    val uriString = call.argument<String>("uri")
                    if (uriString != null) {
                        try {
                            val uri = Uri.parse(uriString)
                            // Direct targeted intent to CRED pay
                            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                                setPackage("com.cred.app")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            val packageManager = context.packageManager
                            val resolvedActivities = packageManager.queryIntentActivities(intent, 0)

                            if (resolvedActivities.isNotEmpty()) {
                                startActivity(intent)
                                result.success(true)
                            } else {
                                // Fallback to generic UPI chooser if CRED is not installed
                                val genericIntent = Intent(Intent.ACTION_VIEW, uri).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                val chooser = Intent.createChooser(genericIntent, "Pay with UPI").apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(chooser)
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            result.error("LAUNCH_ERROR", e.localizedMessage, null)
                        }
                    } else {
                        result.error("INVALID_URI", "UPI URI was null", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "downloadWithManager" -> {
                    val url = call.argument<String>("url")
                    val title = call.argument<String>("title") ?: "Bigg Boss Episode"
                    val description = call.argument<String>("description") ?: "Downloading video"

                    if (url != null) {
                        try {
                            val uri = Uri.parse(url)
                            val request = DownloadManager.Request(uri).apply {
                                setTitle(title)
                                setDescription(description)
                                setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                                setDestinationInExternalPublicDir(
                                    Environment.DIRECTORY_DOWNLOADS,
                                    "${title.replace(Regex("[^a-zA-Z0-9.-]"), "_")}.mp4"
                                )
                                setAllowedOverMetered(true)
                                setAllowedOverRoaming(true)
                            }
                            val manager = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
                            manager.enqueue(request)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("DOWNLOAD_ERROR", e.localizedMessage, null)
                        }
                    } else {
                        result.error("INVALID_URL", "URL argument was null", null)
                    }
                }
                "openInChrome" -> {
                    val url = call.arguments as? String
                    if (url != null) {
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                setPackage("com.android.chrome")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.error("INVALID_URL", "URL argument was null", null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}


