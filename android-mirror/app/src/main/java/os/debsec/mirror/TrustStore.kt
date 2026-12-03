package os.debsec.mirror

import android.content.Context
import java.security.cert.CertificateException
import java.security.cert.X509Certificate
import java.util.UUID
import javax.net.ssl.X509TrustManager

/**
 * Remembers paired desktops: pinned certificate fingerprint + device key.
 * Stored in private app storage, excluded from backups (data_extraction_rules.xml).
 */
class TrustStore(context: Context) {
    private val prefs = context.getSharedPreferences("trust", Context.MODE_PRIVATE)

    val deviceId: String
        get() = prefs.getString("device_id", null) ?: UUID.randomUUID().toString().also {
            prefs.edit().putString("device_id", it).apply()
        }

    fun pinnedFingerprint(desktop: String): String? = prefs.getString("fp:$desktop", null)
    fun deviceKey(desktop: String): String? = prefs.getString("key:$desktop", null)
    fun isPaired(desktop: String) = pinnedFingerprint(desktop) != null && deviceKey(desktop) != null

    fun savePairing(desktop: String, fingerprintHex: String, key: String) {
        prefs.edit().putString("fp:$desktop", fingerprintHex).putString("key:$desktop", key).apply()
    }

    fun forget(desktop: String) {
        prefs.edit().remove("fp:$desktop").remove("key:$desktop").apply()
    }
}

/**
 * For a paired desktop: accept only the pinned certificate.
 * For pairing: accept the presented certificate, but the 6-digit code is bound to its
 * fingerprint through the HMAC, so a man-in-the-middle certificate fails pairing.
 */
class PinningTrustManager(private val pinnedHex: String?) : X509TrustManager {
    var seen: X509Certificate? = null
        private set

    override fun checkServerTrusted(chain: Array<out X509Certificate>, authType: String) {
        val cert = chain.firstOrNull() ?: throw CertificateException("no certificate")
        if (pinnedHex != null && Protocol.fingerprint(cert).toHex() != pinnedHex) {
            throw CertificateException("certificate changed – pair again")
        }
        seen = cert
    }

    override fun checkClientTrusted(chain: Array<out X509Certificate>, authType: String) =
        throw CertificateException("client mode only")

    override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
}
