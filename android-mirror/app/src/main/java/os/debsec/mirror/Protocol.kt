package os.debsec.mirror

import java.io.DataOutputStream
import java.security.MessageDigest
import java.security.cert.X509Certificate
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/** Wire protocol v1 – must match desktop/mirror/debsecos_mirror.py and docs/mirroring.md. */
object Protocol {
    const val VERSION = 1
    const val SERVICE_TYPE = "_debsecos-mirror._tcp."
    const val FLAG_CONFIG = 1
    const val FLAG_KEYFRAME = 2

    fun fingerprint(cert: X509Certificate): ByteArray =
        MessageDigest.getInstance("SHA-256").digest(cert.encoded)

    /** HMAC-SHA256(key = code or device key, msg = SHA-256 of the desktop certificate), hex. */
    fun authTag(secret: String, fingerprint: ByteArray): String {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(secret.toByteArray(Charsets.UTF_8), "HmacSHA256"))
        return mac.doFinal(fingerprint).toHex()
    }

    /** [uint32 len][uint64 pts_us][uint8 flags][payload], big endian. */
    fun writePacket(out: DataOutputStream, ptsUs: Long, flags: Int, payload: ByteArray, length: Int) {
        out.writeInt(length)
        out.writeLong(ptsUs)
        out.writeByte(flags)
        out.write(payload, 0, length)
    }
}

fun ByteArray.toHex(): String = joinToString("") { "%02x".format(it) }
