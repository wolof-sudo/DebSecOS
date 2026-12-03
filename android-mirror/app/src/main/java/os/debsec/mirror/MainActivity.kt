package os.debsec.mirror

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.LayoutInflater
import android.view.View
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.TextView

/**
 * One screen, one job: pick a desktop, (first time) enter its 6-digit code, mirror.
 * Icon-first controls: names live in contentDescription + tooltip (design rule 20).
 */
class MainActivity : Activity() {

    private lateinit var list: LinearLayout
    private lateinit var empty: View
    private lateinit var code: EditText
    private lateinit var status: TextView
    private lateinit var action: ImageButton
    private lateinit var discovery: Discovery
    private lateinit var trust: TrustStore

    private var desktops: List<Desktop> = emptyList()
    private var selected: Desktop? = null

    private val requestCapture = 1

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)
        list = findViewById(R.id.desktops)
        empty = findViewById(R.id.empty)
        code = findViewById(R.id.code)
        status = findViewById(R.id.status)
        action = findViewById(R.id.action)
        trust = TrustStore(this)

        val glass = LiquidGlass.attach(
            background = findViewById(R.id.wallpaper),
            surface = findViewById(R.id.card),
            radiusPx = resources.getDimension(R.dimen.radius_outer),
            tintArgb = getColor(R.color.glassTint),
            eco = isPowerSaveMode()   // Android battery saver = DebSecOS Eco mode
        )
        if (glass) findViewById<View>(R.id.card).setBackgroundResource(R.drawable.card_glass)

        action.tooltipText = action.contentDescription
        action.setOnClickListener { onAction() }
        code.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
            override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
            override fun afterTextChanged(s: Editable?) = render()
        })

        discovery = Discovery(this) { desktops = it; render() }

        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2)
    }

    private fun isPowerSaveMode(): Boolean =
        getSystemService(android.os.PowerManager::class.java).isPowerSaveMode

    override fun onStart() {
        super.onStart()
        MirrorService.listener = { render() }
        discovery.start()
        render()
    }

    override fun onStop() {
        discovery.stop()
        MirrorService.listener = null
        super.onStop()
    }

    private fun onAction() {
        when (MirrorService.state) {
            MirrorService.State.CONNECTING, MirrorService.State.MIRRORING ->
                startService(Intent(this, MirrorService::class.java).setAction(MirrorService.ACTION_STOP))
            else -> {
                if (selected == null) return
                val mpm = getSystemService(MediaProjectionManager::class.java)
                @Suppress("DEPRECATION")
                startActivityForResult(mpm.createScreenCaptureIntent(), requestCapture)
            }
        }
    }

    @Deprecated("Activity result API from the framework; no AndroidX on purpose")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val d = selected ?: return
        if (requestCode != requestCapture || resultCode != RESULT_OK || data == null) return
        getSystemService(InputMethodManager::class.java).hideSoftInputFromWindow(code.windowToken, 0)
        startForegroundService(
            Intent(this, MirrorService::class.java)
                .setAction(MirrorService.ACTION_START)
                .putExtra(MirrorService.EXTRA_RESULT_CODE, resultCode)
                .putExtra(MirrorService.EXTRA_RESULT_DATA, data)
                .putExtra(MirrorService.EXTRA_HOST, d.host.hostAddress)
                .putExtra(MirrorService.EXTRA_PORT, d.port)
                .putExtra(MirrorService.EXTRA_NAME, d.name)
                .putExtra(MirrorService.EXTRA_CODE, code.text.toString().takeIf { it.length == 6 })
        )
    }

    private fun render() {
        if (selected != null && desktops.none { it.name == selected!!.name }) selected = null
        if (selected == null && desktops.size == 1) selected = desktops.first()

        list.removeAllViews()
        val inflater = LayoutInflater.from(this)
        for (d in desktops) {
            val row = inflater.inflate(R.layout.row_desktop, list, false)
            row.findViewById<TextView>(R.id.name).text = d.name.substringBefore("._")
            row.isSelected = d == selected
            row.findViewById<View>(R.id.paired).visibility = if (trust.isPaired(d.name)) View.VISIBLE else View.GONE
            row.setOnClickListener { selected = d; render() }
            row.setOnLongClickListener { trust.forget(d.name); render(); true }
            list.addView(row)
        }
        empty.visibility = if (desktops.isEmpty()) View.VISIBLE else View.GONE

        val sel = selected
        val needsCode = sel != null && !trust.isPaired(sel.name)
        code.visibility = if (needsCode) View.VISIBLE else View.GONE

        val state = MirrorService.state
        val active = state == MirrorService.State.CONNECTING || state == MirrorService.State.MIRRORING
        action.setImageResource(if (active) R.drawable.ic_stop else R.drawable.ic_mirror)
        action.contentDescription = getString(if (active) R.string.stop else R.string.mirror)
        action.tooltipText = action.contentDescription
        action.isEnabled = active || (sel != null && (!needsCode || code.text.length == 6))
        action.isActivated = active

        status.text = when (state) {
            MirrorService.State.CONNECTING -> getString(R.string.connecting)
            MirrorService.State.MIRRORING -> getString(R.string.mirroring)
            MirrorService.State.FAILED -> MirrorService.lastError ?: ""
            MirrorService.State.IDLE -> ""
        }
        status.visibility = if (status.text.isNullOrEmpty()) View.GONE else View.VISIBLE
    }
}
