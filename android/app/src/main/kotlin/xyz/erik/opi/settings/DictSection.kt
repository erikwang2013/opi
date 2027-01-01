// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import xyz.erik.opi.i18n.UiLang
import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.ListItem
import androidx.compose.material3.Switch
import xyz.erik.opi.i18n.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import xyz.erik.opi.engine.DictStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.IOException

/**
 * 设置页「词库」一节（2026-10-14，M3 的 2c **移动端半边**）。列表 = 引擎的 `dictList`
 * （系统库 + 导入库）；系统库只读（名字/条数，无开关无删除），导入库可开关可删除。
 *
 * 三件事各自钉在别处，这里只做编排：
 * · 启动装载与删除的「引擎 + 文件两个都做」在 [DictStore]（JVM 门禁 DictStoreTest）；
 * · 开关的**持久化**在 [ImePreferences.disabledDicts] —— 引擎里导入层是内存态，
 *   停用名单必须在每次装载之后重放，否则开关重启复活；
 * · 导入是**流拷**（[DictStore.importTsv]），整份读进内存的写法在本仓已被否决过一次。
 */
@Composable
internal fun DictSection(prefs: ImePreferences, toast: (String) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    // from(context) 无状态（目录 + JNI 四出口），每次组合建一个即可
    val store = remember { DictStore.from(context) }
    // 启动装载：目录里每个 *.tsv 进引擎，停用名单装载后重放。放本节而不是 Activity：
    // 失败提示就显示在下面。文件拷贝与 JNI 装载都放到 IO 线程，避免打开设置页卡顿。
    var report by remember { mutableStateOf(DictStore.LoadReport(0, emptyList())) }
    var entries by remember { mutableStateOf<List<DictStore.Entry>>(emptyList()) }
    var confirmDelete by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        val r = withContext(Dispatchers.IO) {
            // 内置词库首启种子（2026-10-16 康熙；2026-11-08 高频词库）：与服务
            // 启动同一句——首次进词库页先把随包 TSV 种进目录（标记门控；删过的
            // 不复活），再装载。high_freq 先种，导入顺序与文件名字典序一致。
            for (name in listOf("high_freq", "kangxi")) {
                store.seedBundled(name) {
                    try {
                        context.assets.open("$name.tsv")
                    } catch (e: IOException) {
                        null
                    }
                }
            }
            store.loadAll(DictStore.parseDisabled(prefs.disabledDicts))
        }
        report = r
        entries = withContext(Dispatchers.IO) { store.list() }
    }

    fun refresh() {
        scope.launch { entries = withContext(Dispatchers.IO) { store.list() } }
    }

    ListItem(
        headlineContent = { Text("Dictionaries") },
        supportingContent = { Text("TSV dictionary files; system dictionaries are read-only, imported ones can be toggled and deleted") },
    )
    if (report.failed.isNotEmpty()) {
        ListItem(
            headlineContent = {
                Text("${report.failed.size}" + UiLang.t(" dictionary files failed to load"))
            },
            supportingContent = {
                Text(
                    UiLang.t("Maybe not valid TSV: ") + report.failed.joinToString(", ") +
                        "For re-importing the same name file, it can overwrite",
                )
            },
        )
    }
    for (e in entries) {
        HorizontalDivider()
        ListItem(
            headlineContent = {
                Text(if (e.system) e.name + UiLang.t(" (system)") else e.name)
            },
            // 系统库里 trad/stroke 的 enabled = 「这次装载装上了没」；没装上显示 0 条
            // 是谎报（引擎的注释：不是「读不出来」，是真的没这层）
            supportingContent = {
                Text(
                    if (e.system && !e.enabled) {
                        UiLang.t("Not loaded")
                    } else {
                        "${e.count}" + UiLang.t(" entries")
                    },
                )
            },
            trailingContent = {
                Row {
                    // 基础包删掉/未随包的扩展词库：列表里直接给下载入口（与上方组件节同一个下载器）。
                    if (e.system && !e.enabled && e.name in OPTIONAL_SYSTEM_DICTS) {
                        TextButton(onClick = { DictPack.download(context) }) { Text("Download") }
                    }
                    if (!e.system) {
                        Switch(
                            checked = e.enabled,
                            onCheckedChange = { v ->
                                scope.launch {
                                    if (withContext(Dispatchers.IO) { store.setEnabled(e.name, v) }) {
                                        // 引擎认了才写名单：拒了（认不得的名字）不改持久状态
                                        prefs.disabledDicts =
                                            DictStore.withDisabled(prefs.disabledDicts, e.name, v)
                                        refresh()
                                    } else {
                                        toast(
                                            UiLang.t("Cannot change \"") + e.name +
                                                UiLang.t("\": engine rejected it"),
                                        )
                                    }
                                }
                            },
                        )
                        TextButton(onClick = { confirmDelete = e.name }) { Text("Delete") }
                    }
                }
            },
        )
    }
    HorizontalDivider()
    // 选择器：MIME 放宽成 octet-stream/text —— 云盘与 IM 转存的 .tsv 常被判成这两者，
    // 只收 text 会让文件在选择器里直接灰掉（那样就是静默的「干不了」）。
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        // uri == null 是用户按返回取消，不是失败
        if (uri != null) {
            scope.launch {
                // 拷贝与装载都进 io 线程：SAF 回调在主线程上，流拷一份大 tsv 就是 ANR 的配方
                val outcome = withContext(Dispatchers.IO) {
                    runCatching {
                        store.importTsv(displayNameOf(context, uri)) {
                            context.contentResolver.openInputStream(uri)
                                ?: throw IOException("Cannot open selected file")
                        }
                    }
                }
                outcome.fold(
                    onSuccess = { r ->
                        when (r) {
                            is DictStore.ImportResult.Imported -> {
                                // 导入动作的语义 = 「我要用它」：清掉名单里的旧条目，
                                // 否则下次启动装载重放名单时，刚导入的词库又被停用
                                prefs.disabledDicts =
                                    DictStore.withDisabled(prefs.disabledDicts, r.name, enabled = true)
                                toast(
                                    UiLang.t("Imported dictionary: ") + r.name +
                                        " (" + "${r.count}" + UiLang.t(" entries)"),
                                )
                            }

                            is DictStore.ImportResult.Rejected ->
                                toast(UiLang.t("Import failed: ") + UiLang.t(r.reason))
                        }
                        refresh()
                    },
                    // 死 .so（Error）也走这里：导入失败不该把设置页带走
                    onFailure = { toast(UiLang.t("Import failed: ") + "${it.message ?: it}") },
                )
            }
        }
    }
    ListItem(
        headlineContent = { Text("Import dictionary file") },
        supportingContent = { Text("Choose a TSV to copy into the dictionary folder and load (same name overwrites)") },
        trailingContent = {
            TextButton(onClick = {
                picker.launch(arrayOf("text/plain", "application/octet-stream"))
            }) { Text("Choose file") }
        },
    )

    confirmDelete?.let { name ->
        AlertDialog(
            onDismissRequest = { confirmDelete = null },
            title = { Text(UiLang.t("Delete dictionary: ") + name) },
            text = { Text("Removed from both the engine and dictionary folder (cannot be undone). Continue?") },
            confirmButton = {
                TextButton(onClick = {
                    confirmDelete = null
                    scope.launch {
                        withContext(Dispatchers.IO) { store.remove(name) }
                        // 名单里这一条顺手清掉（名单只对存在的词库有意义）
                        prefs.disabledDicts =
                            DictStore.withDisabled(prefs.disabledDicts, name, enabled = true)
                        refresh()
                        toast(UiLang.t("Deleted: ") + name)
                    }
                }) { Text("Delete") }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = null }) { Text("Cancel") }
            },
        )
    }
}

private val OPTIONAL_SYSTEM_DICTS = setOf("trad", "stroke", "wubi86", "wubi98", "kangxi")

/**
 * SAF Uri 的显示名（文件名）。`OpenableColumns.DISPLAY_NAME` 是**提供方答的**，
 * 少数云盘/IM 中转不答 ⇒ 回退 Uri 最后一段，再不行给「dict」（[DictStore.nameOf]
 * 拒绝空名，宁可给个能用的缺省）。
 */
private fun displayNameOf(context: Context, uri: Uri): String {
    context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
        ?.use { c ->
            if (c.moveToFirst()) {
                val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (i >= 0) c.getString(i)?.takeIf { it.isNotEmpty() }?.let { return it }
            }
        }
    return uri.lastPathSegment?.takeIf { it.isNotEmpty() } ?: "dict"
}
