package com.sachind6.orbit

import android.os.Handler
import android.os.Looper
import com.hierynomus.msdtyp.AccessMask
import com.hierynomus.mserref.NtStatus
import com.hierynomus.msfscc.FileAttributes
import com.hierynomus.mssmb2.SMB2CreateDisposition
import com.hierynomus.mssmb2.SMB2ShareAccess
import com.hierynomus.mssmb2.SMBApiException
import com.hierynomus.smbj.SMBClient
import com.hierynomus.smbj.SmbConfig
import com.hierynomus.smbj.auth.AuthenticationContext
import com.hierynomus.smbj.share.DiskShare
import com.hierynomus.smbj.share.File
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.EnumSet
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Lists and reads files on Windows and NAS shares for Media's storage.
 * Passwords arrive with each call and are kept only for the open session.
 */
class SmbBridge {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val client = SMBClient(
        SmbConfig.builder()
            .withTimeout(20, TimeUnit.SECONDS)
            .withSoTimeout(30, TimeUnit.SECONDS)
            .build(),
    )
    private val shares = HashMap<String, DiskShare>()
    private var openKey: String? = null
    private var openFile: File? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            try {
                val value: Any? = when (call.method) {
                    "list" -> list(call)
                    "read" -> read(call)
                    "close" -> {
                        closeAll()
                        null
                    }
                    else -> {
                        main.post { result.notImplemented() }
                        return@execute
                    }
                }
                main.post { result.success(value) }
            } catch (error: SMBApiException) {
                val code = when (error.status) {
                    NtStatus.STATUS_ACCESS_DENIED,
                    NtStatus.STATUS_LOGON_FAILURE -> "denied"
                    NtStatus.STATUS_OBJECT_NAME_NOT_FOUND,
                    NtStatus.STATUS_OBJECT_PATH_NOT_FOUND,
                    NtStatus.STATUS_BAD_NETWORK_NAME -> "missing"
                    else -> "offline"
                }
                closeAll()
                main.post { result.error(code, null, null) }
            } catch (error: Throwable) {
                closeAll()
                main.post { result.error("offline", null, null) }
            }
        }
    }

    private fun text(call: MethodCall, name: String): String =
        call.argument<String>(name) ?: ""

    private fun share(call: MethodCall): Pair<String, DiskShare> {
        val host = text(call, "host")
        val name = text(call, "share")
        val user = text(call, "user")
        val key = "$user@$host/$name"
        val known = shares[key]
        if (known != null && known.isConnected) return key to known
        val session = client.connect(host).authenticate(
            if (user.isEmpty()) {
                AuthenticationContext.guest()
            } else {
                AuthenticationContext(
                    user,
                    text(call, "pass").toCharArray(),
                    text(call, "domain"),
                )
            },
        )
        val share = session.connectShare(name) as DiskShare
        shares[key] = share
        return key to share
    }

    private fun list(call: MethodCall): List<Map<String, Any?>> {
        val (_, share) = share(call)
        val rows = ArrayList<Map<String, Any?>>()
        for (entry in share.list(text(call, "path"))) {
            val name = entry.fileName
            if (name == "." || name == ".." || name.startsWith(".")) continue
            rows.add(
                mapOf(
                    "name" to name,
                    "folder" to (
                        entry.fileAttributes and
                            FileAttributes.FILE_ATTRIBUTE_DIRECTORY.value != 0L
                        ),
                    "size" to entry.endOfFile,
                    "modified" to entry.lastWriteTime.toEpochMillis() / 1000,
                ),
            )
        }
        return rows
    }

    private fun read(call: MethodCall): ByteArray {
        val (key, share) = share(call)
        val path = text(call, "path")
        val fileKey = "$key:$path"
        var file = openFile
        if (file == null || openKey != fileKey) {
            try {
                file?.close()
            } catch (_: Throwable) {
            }
            file = share.openFile(
                path,
                EnumSet.of(AccessMask.GENERIC_READ),
                null,
                SMB2ShareAccess.ALL,
                SMB2CreateDisposition.FILE_OPEN,
                null,
            )
            openFile = file
            openKey = fileKey
        }
        val offset = (call.argument<Number>("offset") ?: 0).toLong()
        val length = (call.argument<Number>("length") ?: 0).toInt()
        val buffer = ByteArray(length)
        var got = 0
        while (got < length) {
            val count = file!!.read(buffer, offset + got, got, length - got)
            if (count <= 0) break
            got += count
        }
        return if (got == length) buffer else buffer.copyOf(got)
    }

    private fun closeAll() {
        try {
            openFile?.close()
        } catch (_: Throwable) {
        }
        openFile = null
        openKey = null
        for (share in shares.values) {
            try {
                share.close()
            } catch (_: Throwable) {
            }
        }
        shares.clear()
    }
}
