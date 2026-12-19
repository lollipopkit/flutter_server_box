package tech.lolli.toolbox.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.Spinner
import tech.lolli.toolbox.MainActivity
import tech.lolli.toolbox.R

/**
 * What a widget shows: which server, and which metric leads.
 *
 * Serves both providers. Which one is being configured comes from the id, not
 * from an extra: the launcher hands over an `appWidgetId` and the system knows
 * what it belongs to. What each one *draws* is not configurable — that is the
 * point of there being two of them.
 *
 * The servers are the ones the app published (`WidgetStore`), not an address
 * typed in here. There is no free-text field any more and that is deliberate:
 * the widget reads the agent's authenticated API, so an address on its own is
 * useless — reaching one needs a login, and a login typed into a widget
 * configuration dialog would be a second place credentials live, worse in
 * every way than adding the server in the app.
 */
class WidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var servers: List<WidgetStore.WidgetServer> = emptyList()
    private val radioIdToServerId = HashMap<Int, String>()
    private var serverGroup: RadioGroup? = null
    private var metricSpinner: Spinner? = null
    private var selectedServerId: String? = null
    private var selectedMetric: WidgetMetric? = null

    private companion object {
        const val KEY_SELECTED_SERVER_ID = "selected_server_id"
        const val KEY_SELECTED_METRIC = "selected_metric"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.widget_configure)

        // In case the user backs out before finishing: the system removes a
        // widget whose configuration activity did not answer RESULT_OK.
        setResult(RESULT_CANCELED)

        appWidgetId = intent.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        selectedServerId = savedInstanceState?.getString(KEY_SELECTED_SERVER_ID)
        selectedMetric = savedInstanceState?.getString(KEY_SELECTED_METRIC)?.let { WidgetMetric.from(it) }
        findViewById<Button>(R.id.open_app_button).setOnClickListener {
            // Keep this activity on the stack so returning after adding a server
            // reloads the list in `onResume`, while reusing the app's own task.
            startActivity(
                Intent(this, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            )
        }
        bindUi()
    }

    override fun onResume() {
        super.onResume()
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
        val latest = WidgetStore.servers(applicationContext)
        if (latest != servers) {
            bindUi(latest)
        }
    }

    private fun bindUi(loadedServers: List<WidgetStore.WidgetServer> = WidgetStore.servers(applicationContext)) {
        servers = loadedServers
        val form = findViewById<LinearLayout>(R.id.config_form)
        val emptyState = findViewById<LinearLayout>(R.id.empty_state)
        if (servers.isEmpty()) {
            form.visibility = View.GONE
            emptyState.visibility = View.VISIBLE
            serverGroup = null
            metricSpinner = null
            radioIdToServerId.clear()
            return
        }

        emptyState.visibility = View.GONE
        form.visibility = View.VISIBLE
        val existing = WidgetConfig.load(applicationContext, appWidgetId)
        val initialServerId = selectedServerId?.takeIf { id -> servers.any { it.id == id } }
            ?: existing.serverId
        val initialMetric = metricSpinner?.let {
            WidgetMetric.entries.getOrNull(it.selectedItemPosition)
        } ?: selectedMetric ?: existing.metric
        val group = buildServerList(initialServerId)
        serverGroup = group
        val spinner = buildMetricSpinner(initialMetric)
        metricSpinner = spinner

        findViewById<Button>(R.id.save_button).setOnClickListener {
            val serverId = radioIdToServerId[group.checkedRadioButtonId] ?: return@setOnClickListener
            val metric = WidgetMetric.entries.getOrNull(spinner.selectedItemPosition)
                ?: WidgetMetric.CPU

            WidgetConfig.save(
                applicationContext,
                appWidgetId,
                WidgetConfig(
                    serverId = serverId,
                    metric = metric,
                ),
            )

            // Targeted at this widget, and at its own provider: reconfiguring
            // one must not make every other widget on the screen refetch.
            val provider = AppWidgetManager.getInstance(applicationContext)
                .getAppWidgetInfo(appWidgetId)?.provider
            if (provider != null) {
                sendBroadcast(
                    Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                        component = provider
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(appWidgetId))
                    }
                )
            }

            setResult(
                RESULT_OK,
                Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId),
            )
            finish()
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        val currentId = serverGroup?.checkedRadioButtonId?.let { radioIdToServerId[it] }
            ?: selectedServerId
        if (!currentId.isNullOrEmpty()) {
            outState.putString(KEY_SELECTED_SERVER_ID, currentId)
        }
        val currentMetric = metricSpinner?.let {
            WidgetMetric.entries.getOrNull(it.selectedItemPosition)
        } ?: selectedMetric
        if (currentMetric != null) {
            outState.putString(KEY_SELECTED_METRIC, currentMetric.name)
        }
    }

    private fun buildServerList(initialServerId: String): RadioGroup {
        val group = findViewById<RadioGroup>(R.id.server_group).apply {
            // Selection is persisted by server id in [KEY_SELECTED_SERVER_ID];
            // generated view ids are per-process and must not be restored.
            isSaveEnabled = false
            isSaveFromParentEnabled = false
            setOnCheckedChangeListener(null)
            removeAllViews()
        }
        radioIdToServerId.clear()
        var firstButtonId = View.NO_ID
        var checkedButtonId = View.NO_ID
        for (server in servers) {
            val buttonId = View.generateViewId()
            if (firstButtonId == View.NO_ID) firstButtonId = buttonId
            radioIdToServerId[buttonId] = server.id
            val isMatch = server.id == initialServerId
            if (isMatch) checkedButtonId = buttonId
            group.addView(
                RadioButton(this).apply {
                    id = buttonId
                    isSaveEnabled = false
                    isSaveFromParentEnabled = false
                    val host = WidgetApi.displayHost(server.addr)
                    text = if (server.name == host) {
                        server.name
                    } else {
                        // Two servers can share a name; the host is what tells
                        // them apart.
                        "${server.name}  ·  $host"
                    }
                }
            )
        }
        // Nothing picked yet, or the previous choice was deleted in the app.
        val targetId = if (checkedButtonId != View.NO_ID) checkedButtonId else firstButtonId
        if (targetId != View.NO_ID) {
            group.check(targetId)
            selectedServerId = radioIdToServerId[targetId]
        }
        group.setOnCheckedChangeListener { _, checkedId ->
            selectedServerId = radioIdToServerId[checkedId]
        }
        return group
    }

    // Labels derived from the enum rather than listed beside it, so
    // reordering a case cannot leave the spinner offering the wrong words for
    // the right positions — which is silent, and stored by name, so it would
    // only show up as widgets drawing something nobody asked for.
    private fun buildMetricSpinner(initialMetric: WidgetMetric): Spinner {
        val labels = WidgetMetric.entries.map { getString(it.labelRes) }
        return findViewById<Spinner>(R.id.metric_spinner).apply {
            onItemSelectedListener = null
            adapter = ArrayAdapter(
                this@WidgetConfigureActivity,
                android.R.layout.simple_spinner_dropdown_item,
                labels,
            )
            val index = WidgetMetric.entries.indexOf(initialMetric).coerceAtLeast(0)
            setSelection(index)
            selectedMetric = WidgetMetric.entries[index]
            onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
                override fun onItemSelected(
                    parent: AdapterView<*>?,
                    view: View?,
                    position: Int,
                    id: Long,
                ) {
                    selectedMetric = WidgetMetric.entries.getOrNull(position)
                }

                override fun onNothingSelected(parent: AdapterView<*>?) = Unit
            }
        }
    }
}
