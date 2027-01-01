// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Switch
import xyz.erik.opi.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import xyz.erik.opi.engine.UserWordStore
import xyz.erik.opi.keyboard.OpiIcons
import java.io.IOException

/** 导入文本上限：短语表是手写的，1 MiB 远超正常规模；超限挡在读入之前（同用户词的有界读）。 */
private const val MAX_IMPORT_CHARS = 1024 * 1024

/** 编辑弹窗的目标：新增或改第 [PhraseDialog.Edit.index] 行。 */
private sealed interface PhraseDialog {
    data object Add : PhraseDialog
    data class Edit(val index: Int) : PhraseDialog
}

private data class ImportOutcome(
    val merged: CustomPhraseCodec.MergeResult,
    val pushError: String?,
)

/**
 * 「自定义短语」设置页（2026-10-23）：启用开关 / 分页列表（每页 10 条）/
 * 增删改 / 导入导出（SAF，JSON + TSV 导出，JSON/TSV/CSV/等号/空白五种导入）。
 *
 * 数据流只有一条：**改之前先进宿主文件**（[CustomPhraseStore.save]），存盘成功才改
 * UI，再推引擎。存盘失败 = 什么都没变；引擎拒绝只提示、不回滚（宿主文件是唯一真源，
 * IME 下次启动会重推）。这样任何时刻屏幕显示的都等于磁盘上的那一份。
 *
 * @param english true = 英文套（2026-10-24）：独立文件、独立开关、只在英文键盘匹配；
 *   其余（分页/增删改/导入导出）与中文套共用这一份 UI 与 [CustomPhraseCodec]。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CustomPhraseScreen(onBack: () -> Unit, english: Boolean = false) {
    val context = LocalContext.current
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    val store = remember(english) {
        if (english) CustomPhraseStore.englishFrom(context) else CustomPhraseStore.from(context)
    }
    var loaded by remember { mutableStateOf(false) }
    var enabled by remember { mutableStateOf(false) }
    var phrases by remember { mutableStateOf<List<CustomPhrase>>(emptyList()) }
    val mutex = remember { Mutex() }
    var page by remember { mutableStateOf(0) }
    var dialog by remember { mutableStateOf<PhraseDialog?>(null) }
    var exportMenu by remember { mutableStateOf(false) }

    // 读盘放在 IO 线程：非法/超大文件不至于卡住主线程（读盘失败仍由 store 留备份）。
    LaunchedEffect(store) {
        val state = withContext(Dispatchers.IO) { store.load() }
        enabled = state.enabled
        phrases = state.phrases
        loaded = true
    }

    fun toast(msg: String) {
        scope.launch { snackbar.showSnackbar(UiLang.t(msg)) }
    }

    /** 一次变更的唯一落点：先存盘 → 再改 UI → 再推引擎（磁盘/引擎调用都走 IO 线程）。 */
    fun apply(nextEnabled: Boolean, next: List<CustomPhrase>, okMessage: String? = null) {
        if (!loaded) {
            toast("Loading phrases, please wait")
            return
        }
        scope.launch {
            mutex.withLock {
                val state = CustomPhraseStore.State(nextEnabled, next)
                val saveError = withContext(Dispatchers.IO) { store.save(state) }
                if (saveError != null) {
                    toast(UiLang.t("Save failed: ") + UiLang.t(saveError))
                    return@withLock
                }
                enabled = nextEnabled
                phrases = next
                page = CustomPhraseCodec.clampPage(page, next.size)
                val pushError = withContext(Dispatchers.IO) { store.push(state) }
                when {
                    pushError != null -> toast(UiLang.t("Saved, but the engine rejected it: ") + UiLang.t(pushError))
                    okMessage != null -> toast(okMessage)
                }
            }
        }
    }

    fun export(uri: Uri, text: String) {
        if (!loaded) {
            toast("Loading phrases, please wait")
            return
        }
        scope.launch {
            val error = withContext(Dispatchers.IO) {
                runCatching {
                    val out = context.contentResolver.openOutputStream(uri) ?: throw IOException("Cannot open target file")
                    out.bufferedWriter(Charsets.UTF_8).use { it.write(text) }
                }.exceptionOrNull()
            }
            if (error == null) toast("Exported")
            else toast(UiLang.t("Export failed: ") + "${error.message ?: error::class.simpleName}")
        }
    }

    // 两种导出格式各一个 CreateDocument：系统文件选择器按 MIME 给扩展名/默认应用。
    val exportJson = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json"),
    ) { uri ->
        if (uri != null) export(uri, CustomPhraseCodec.encodeCanonical(phrases))
    }
    val exportTsv = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/tab-separated-values"),
    ) { uri ->
        if (uri != null) export(uri, CustomPhraseCodec.encodeTsv(phrases))
    }

    val importFile = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult // 用户取消不是失败
        if (!loaded) {
            toast("Loading phrases, please wait")
            return@rememberLauncherForActivityResult
        }
        scope.launch {
            mutex.withLock {
            val currentEnabled = enabled
            val currentPhrases = phrases
            val result = withContext(Dispatchers.IO) {
                val raw = try {
                    val stream = context.contentResolver.openInputStream(uri)
                        ?: throw IOException("Cannot open selected file")
                    stream.bufferedReader().use { r ->
                        UserWordStore.readImportText(r, MAX_IMPORT_CHARS)
                            ?: throw IOException(
                                UiLang.t("File exceeds ") + "${MAX_IMPORT_CHARS / 1024}" + " KB",
                            )
                    }
                } catch (e: Throwable) {
                    return@withContext UiLang.t("Could not read selected file (") +
                        "${e.message ?: e::class.simpleName}" + ")"
                }
                when (val decoded = CustomPhraseCodec.decode(raw)) {
                    is CustomPhraseDecode.Invalid -> UiLang.t("Import failed: ") + UiLang.t(decoded.reason)
                    is CustomPhraseDecode.Ok -> {
                        val merged = CustomPhraseCodec.merge(currentPhrases, decoded.phrases)
                        if (merged.phrases.size > CustomPhraseCodec.MAX_PHRASES) {
                            return@withContext (
                                UiLang.t("Import failed: merged result exceeds the limit (at most ") +
                                    "${CustomPhraseCodec.MAX_PHRASES}" +
                                    UiLang.t(" phrases, currently ") +
                                    "${merged.phrases.size}" + UiLang.t(" phrases)")
                            )
                        }
                        val state = CustomPhraseStore.State(currentEnabled, merged.phrases)
                        val saveError = store.save(state)
                        if (saveError != null) {
                            return@withContext UiLang.t("Import failed, not saved: ") + UiLang.t(saveError)
                        }
                        val pushError = store.push(state)
                        ImportOutcome(merged, pushError)
                    }
                }
            }
            when (result) {
                is String -> toast(result)
                is ImportOutcome -> {
                    phrases = result.merged.phrases
                    page = 0
                    val pushError = result.pushError
                    if (pushError != null) {
                        toast(UiLang.t("Imported, but the engine rejected it: ") + UiLang.t(pushError))
                    } else {
                        toast(
                            UiLang.t("Import complete: added ") + "${result.merged.added}" +
                                UiLang.t(" phrases, updated ") + "${result.merged.updated}" +
                                UiLang.t(" entries"),
                        )
                    }
                }
                else -> toast(result.toString())
            }
            }
        }
    }

    Scaffold(modifier = Modifier.opiSettingsSceneBackground(), containerColor = Color.Transparent,
        topBar = {
            TopAppBar(
                title = { Text(if (english) "English custom phrases" else "Custom phrases") },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent),
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(OpiIcons.ArrowBack, contentDescription = UiLang.t("Back")) }
                },
            )
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
      if (!loaded) {
        Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
            Text("Loading…")
        }
      } else {
        Box(
            modifier = Modifier.fillMaxSize().padding(padding),
            contentAlignment = Alignment.TopCenter,
        ) {
            Column(
                modifier = Modifier
                    .widthIn(max = 640.dp)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState()),
            ) {
                ListItem(
                    headlineContent = { Text("Enable custom phrases") },
                    supportingContent = {
                        Text(
                            if (english) {
                                "Matches only on the English keyboard: phrases appear after typing the full letters"
                            } else {
                                "Phrases appear in the candidate bar after typing the complete letters"
                            },
                        )
                    },
                    trailingContent = {
                        Switch(
                            checked = enabled,
                            onCheckedChange = { v -> apply(v, phrases) },
                        )
                    },
                )
                HorizontalDivider()
                ListItem(
                    headlineContent = {
                        Text(UiLang.t("Total ") + "${phrases.size}" + UiLang.t(" entries"))
                    },
                    supportingContent = {
                        Text(
                            UiLang.t("Per page ") + "${CustomPhraseCodec.PAGE_SIZE}" +
                                UiLang.t(" entries"),
                        )
                    },
                    trailingContent = {
                        TextButton(onClick = { dialog = PhraseDialog.Add }) { Text("Add") }
                    },
                )

                if (phrases.isEmpty()) {
                    Text(
                        text = "No phrases yet. Tap Add or import from a file.",
                        modifier = Modifier.fillMaxWidth().padding(16.dp),
                        fontSize = 14.sp,
                    )
                } else {
                    val pageIndex = CustomPhraseCodec.clampPage(page, phrases.size)
                    val pageCount = CustomPhraseCodec.pageCount(phrases.size)
                    val visible = CustomPhraseCodec.pageSlice(phrases, pageIndex)
                    val start = pageIndex * CustomPhraseCodec.PAGE_SIZE
                    for ((offset, phrase) in visible.withIndex()) {
                        val row = start + offset
                        ListItem(
                            headlineContent = { Text(phrase.trigger) },
                            supportingContent = {
                                Text(phrase.text, maxLines = 2, overflow = TextOverflow.Ellipsis)
                            },
                            trailingContent = {
                                Row {
                                    TextButton(onClick = { dialog = PhraseDialog.Edit(row) }) {
                                        Text("Edit")
                                    }
                                    TextButton(onClick = {
                                        apply(
                                            enabled,
                                            phrases.filterIndexed { i, _ -> i != row },
                                            "Deleted",
                                        )
                                    }) { Text("Delete") }
                                }
                            },
                        )
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        TextButton(
                            onClick = { page = pageIndex - 1 },
                            enabled = pageIndex > 0,
                            modifier = Modifier.weight(1f),
                        ) { Text("‹ Previous") }
                        Text(
                            text = UiLang.t("Page number ") + "${pageIndex + 1} / $pageCount" +
                                UiLang.t(" page"),
                            modifier = Modifier.weight(1f),
                            textAlign = TextAlign.Center,
                            fontSize = 13.sp,
                        )
                        TextButton(
                            onClick = { page = pageIndex + 1 },
                            enabled = pageIndex < pageCount - 1,
                            modifier = Modifier.weight(1f),
                        ) { Text("Next ›") }
                    }
                }
                HorizontalDivider()
                ListItem(
                    headlineContent = { Text("Export phrases") },
                    supportingContent = { Text("JSON (re-importable) / TSV (trigger⇥phrase, spreadsheet-friendly)") },
                    trailingContent = {
                        TextButton(onClick = { exportMenu = true }) { Text("Export") }
                    },
                )
                HorizontalDivider()
                ListItem(
                    headlineContent = { Text("Import phrases") },
                    supportingContent = {
                        Text("Supports JSON / TSV / CSV / letter=phrase / letter space phrase; duplicate letters use the newly imported value")
                    },
                    trailingContent = {
                        TextButton(onClick = {
                            importFile.launch(
                                arrayOf(
                                    "application/json",
                                    "text/plain",
                                    "text/csv",
                                    "text/tab-separated-values",
                                    "application/octet-stream",
                                ),
                            )
                        }) { Text("Import") }
                    },
                )
            }
        }
      }
    }

    if (exportMenu) {
        AlertDialog(
            onDismissRequest = { exportMenu = false },
            title = { Text("Export format") },
            text = { Text("JSON includes a version and can be imported back as-is; TSV has one \"letter⇥phrase\" per line, suitable for spreadsheets.") },
            confirmButton = {
                TextButton(onClick = {
                    exportMenu = false
                    exportJson.launch(if (english) "opi-custom-phrases-en.json" else "opi-custom-phrases.json")
                }) { Text("JSON") }
            },
            dismissButton = {
                TextButton(onClick = {
                    exportMenu = false
                    exportTsv.launch(if (english) "opi-custom-phrases-en.tsv" else "opi-custom-phrases.tsv")
                }) { Text("TSV") }
            },
        )
    }

    when (val d = dialog) {
        PhraseDialog.Add -> PhraseEditDialog(
            initial = null,
            existing = phrases,
            onDismiss = { dialog = null },
            onSave = { p ->
                dialog = null
                apply(enabled, phrases + p, "Added")
            },
        )
        is PhraseDialog.Edit -> {
            val current = phrases.getOrNull(d.index)
            if (current != null) {
                PhraseEditDialog(
                    initial = current,
                    // 查重时排除被编辑的那一行自己（trigger 可以不改）
                    existing = phrases.filterIndexed { i, _ -> i != d.index },
                    onDismiss = { dialog = null },
                    onSave = { p ->
                        dialog = null
                        apply(enabled, phrases.toMutableList().also { it[d.index] = p }, "Saved")
                    },
                )
            }
        }
        null -> Unit
    }
}

/**
 * 新增/编辑弹窗。校验与导入共用 [CustomPhraseCodec.validTrigger]（同一份规则），
 * 另外挡住**与本表内其它行重复**的 trigger —— 引擎按字母匹配，重复行没有意义。
 */
@Composable
private fun PhraseEditDialog(initial: CustomPhrase?, existing: List<CustomPhrase>,
    onDismiss: () -> Unit, onSave: (CustomPhrase) -> Unit) {
    var trigger by remember(initial) { mutableStateOf(initial?.trigger ?: "") }
    var text by remember(initial) { mutableStateOf(initial?.text ?: "") }
    var error by remember(initial) { mutableStateOf<String?>(null) }

    fun submit() {
        val t = trigger.trim()
        val x = text.trim()
        val problem = when {
            t.isEmpty() -> "Shortcut cannot be empty"
            !CustomPhraseCodec.validTrigger(t) -> "Shortcut must contain English letters only (a–z)"
            t.length > CustomPhraseCodec.MAX_TRIGGER_LEN ->
                UiLang.t("Shortcut max ") + "${CustomPhraseCodec.MAX_TRIGGER_LEN}" + UiLang.t(" characters")
            x.isEmpty() -> "Phrase cannot be empty"
            existing.any { it.trigger == t.lowercase() } ->
                UiLang.t("The code \"") + t.lowercase() + UiLang.t("\" is already used by another phrase")
            initial == null && existing.size >= CustomPhraseCodec.MAX_PHRASES ->
                UiLang.t("Reached the limit (at most ") + "${CustomPhraseCodec.MAX_PHRASES}" +
                    UiLang.t(" phrases)")
            else -> null
        }
        error = problem
        if (problem == null) onSave(CustomPhrase(t.lowercase(), x))
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Add phrase" else "Edit phrase") },
        text = {
            Column {
                OutlinedTextField(
                    value = trigger,
                    onValueChange = { trigger = it },
                    label = { Text("Trigger") },
                    singleLine = true,
                    supportingText = { Text("Phrases appear after typing these letters (case-insensitive)") },
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it },
                    label = { Text("Phrase") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                if (error != null) {
                    Text(
                        text = error!!,
                        color = MaterialTheme.colorScheme.error,
                        fontSize = 12.sp,
                        modifier = Modifier.padding(top = 8.dp),
                    )
                }
            }
        },
        confirmButton = { TextButton(onClick = { submit() }) { Text("Save") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}
