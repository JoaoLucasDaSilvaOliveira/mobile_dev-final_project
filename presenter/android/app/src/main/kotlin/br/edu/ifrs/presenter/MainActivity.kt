package br.edu.ifrs.presenter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sala/servidor")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "executavel" -> result.success(File(applicationInfo.nativeLibraryDir, "libmockup_server.so").absolutePath)
                    // Armazenamento interno do app: sobrevive a reinícios, some ao desinstalar.
                    "banco" -> result.success(File(filesDir, "historico.db").absolutePath)
                    else -> result.notImplemented()
                }
            }
    }
}
