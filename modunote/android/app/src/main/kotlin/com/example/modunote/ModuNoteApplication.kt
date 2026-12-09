package com.example.modunote

import android.app.Application
import android.content.Context
import android.util.Log
import java.io.File
import java.security.KeyStore

/**
 * Heals Firebase Auth's encrypted session storage before anything touches it.
 *
 * Firebase Auth persists the signed-in user encrypted with a Tink keyset kept in
 * SharedPreferences, wrapped by a master key in the Android Keystore
 * (alias `firebear_main_key_id_for_storage_crypto.<app key>`). Android Auto Backup restores the SharedPreferences
 * (keyset + stored user) on a reinstall, but never the Keystore key. The SDK then
 * finds a keyset it cannot decrypt, fails to initialise ("Keystore cannot load
 * the key"), and never persists a session: the user lands on the login screen on
 * every cold start, forever.
 *
 * If Firebase Auth's prefs exist but the master key does not, they can never be
 * read again, so delete them. The SDK then creates a fresh key + keyset and the
 * next sign-in persists normally. Runs in attachBaseContext, i.e. before any
 * ContentProvider (FirebaseInitProvider) or plugin touches Firebase.
 */
class ModuNoteApplication : Application() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        repairFirebaseAuthStorage(base)
    }

    private fun repairFirebaseAuthStorage(context: Context) {
        try {
            val prefsDir = File(context.applicationInfo.dataDir, "shared_prefs")
            val authPrefs = prefsDir.listFiles { f ->
                f.name.startsWith(AUTH_PREFS_PREFIX)
            }?.toList().orEmpty()
            if (authPrefs.isEmpty()) return // nothing persisted yet

            val keyStore = KeyStore.getInstance("AndroidKeyStore")
            keyStore.load(null)
            // The SDK's real alias carries a per-app suffix
            // (firebear_main_key_id_for_storage_crypto.<app key>), so match on
            // the prefix: any Firebase Auth master key means the storage is
            // readable and must be left alone. Only delete when none exists.
            val hasMasterKey = keyStore.aliases().asSequence()
                .any { it.startsWith(MASTER_KEY_ALIAS_PREFIX) }
            if (hasMasterKey) return // healthy

            Log.w(
                TAG,
                "Firebase Auth master key missing; deleting unreadable auth storage: " +
                    authPrefs.joinToString { it.name },
            )
            authPrefs.forEach { it.delete() }
        } catch (e: Exception) {
            // Never block app start; worst case the old behaviour remains.
            Log.w(TAG, "repairFirebaseAuthStorage failed", e)
        }
    }

    private companion object {
        const val TAG = "ModuNoteAuthRepair"
        const val AUTH_PREFS_PREFIX = "com.google.firebase.auth.api"
        const val MASTER_KEY_ALIAS_PREFIX = "firebear_main_key_id_for_storage_crypto"
    }
}
