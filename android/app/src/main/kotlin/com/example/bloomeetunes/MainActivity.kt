package com.aquastub.shinestream

import com.chaquo.python.AndroidPlatform
import com.chaquo.python.Python
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shinestream/python")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "execute" -> {
                        val pluginPath = call.argument<String>("pluginPath")
                        val requestJson = call.argument<String>("requestJson")
                        val approved = call.argument<Boolean>("approved") ?: false

                        if (!approved) {
                            result.error("PERMISSION_DENIED", "Python add-on execution requires explicit approval.", null)
                            return@setMethodCallHandler
                        }
                        if (pluginPath.isNullOrBlank() || requestJson == null) {
                            result.error("INVALID_ARGUMENT", "pluginPath and requestJson are required.", null)
                            return@setMethodCallHandler
                        }

                        Thread {
                            try {
                                val pluginDirectory = File(pluginPath).canonicalFile
                                val entryPoint = File(pluginDirectory, "plugin.py")
                                require(pluginDirectory.isDirectory && entryPoint.isFile) {
                                    "Python add-on entry point plugin.py was not found."
                                }

                                if (!Python.isStarted()) {
                                    Python.start(AndroidPlatform(applicationContext))
                                }
                                val response = Python.getInstance()
                                    .getModule("shinestream_host")
                                    .callAttr("execute", pluginDirectory.absolutePath, requestJson)
                                    .toString()

                                runOnUiThread { result.success(response) }
                            } catch (error: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "PYTHON_EXECUTION_FAILED",
                                        error.message ?: "Python add-on execution failed.",
                                        null
                                    )
                                }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
