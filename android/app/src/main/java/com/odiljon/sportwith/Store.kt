package com.odiljon.sportwith

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

class Store(private val ctx: Context) {

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    private val programFile = File(ctx.filesDir, "program_v1.json")
    private val hacksFile = File(ctx.filesDir, "hacks_v1.json")

    var workouts by mutableStateOf<List<Workout>>(emptyList())
        private set
    var hacks by mutableStateOf<List<Hack>>(emptyList())
        private set
    var restEnd by mutableStateOf<Long?>(null)
        private set
    var restTotal by mutableStateOf(0)
        private set
    var restName by mutableStateOf("")
        private set
    private var restWorkoutId: String? = null
    private var restExerciseId: String? = null

    init {
        workouts = try {
            if (programFile.exists()) {
                json.decodeFromString<List<Workout>>(programFile.readText())
            } else Program.make()
        } catch (e: Exception) {
            Program.make()
        }
        hacks = try {
            if (hacksFile.exists()) json.decodeFromString<List<Hack>>(hacksFile.readText()) else emptyList()
        } catch (e: Exception) {
            emptyList()
        }
    }

    // ---------- persistence ----------

    private fun setWorkoutsAndSave(list: List<Workout>) {
        workouts = list
        try {
            programFile.writeText(json.encodeToString(list))
        } catch (_: Exception) {
        }
    }

    private fun setHacksAndSave(list: List<Hack>) {
        hacks = list
        try {
            hacksFile.writeText(json.encodeToString(list))
        } catch (_: Exception) {
        }
    }

    fun replaceProgram(list: List<Workout>) {
        stopRest()
        setWorkoutsAndSave(renumber(list, 1))
    }

    fun appendProgram(list: List<Workout>) {
        val start = (workouts.maxOfOrNull { it.number } ?: 0) + 1
        setWorkoutsAndSave(workouts + renumber(list, start))
    }

    private fun renumber(list: List<Workout>, start: Int): List<Workout> =
        list.mapIndexed { i, w -> w.copy(id = newId(), number = start + i) }

    private val prefs = ctx.getSharedPreferences("sportwith", Context.MODE_PRIVATE)

    var planName by mutableStateOf(prefs.getString("planName", null) ?: DEFAULT_PLAN_NAME)
        private set

    private fun savePlanName(name: String) {
        planName = name
        prefs.edit().putString("planName", name).apply()
    }

    var planNotes by mutableStateOf(prefs.getString("planNotes", null) ?: "")
        private set

    // ---------- библиотека планов ----------

    private val libraryFile = File(ctx.filesDir, "plans_v1.json")

    /** Сохранённые планы (кроме текущего) */
    var library by mutableStateOf<List<SavedPlan>>(
        try {
            if (libraryFile.exists()) json.decodeFromString<List<SavedPlan>>(libraryFile.readText()) else emptyList()
        } catch (e: Exception) {
            emptyList()
        }
    )
        private set

    private var activePlanId: String = prefs.getString("activePlanId", null) ?: newId().also {
        prefs.edit().putString("activePlanId", it).apply()
    }

    private fun setActiveId(id: String) {
        activePlanId = id
        prefs.edit().putString("activePlanId", id).apply()
    }

    private fun setLibraryAndSave(list: List<SavedPlan>) {
        library = list
        try {
            libraryFile.writeText(json.encodeToString(list))
        } catch (_: Exception) {
        }
    }

    private fun currentAsSaved(): SavedPlan =
        SavedPlan(id = activePlanId, name = planName, notes = planNotes, workouts = workouts)

    /** Сохранить текущий план в список (перед заменой) */
    fun archiveCurrent() {
        if (workouts.isEmpty()) return
        setLibraryAndSave(listOf(currentAsSaved()) + library.filter { it.id != activePlanId })
    }

    /** Сделать сохранённый план текущим (текущий уходит в список) */
    fun activate(id: String) {
        val p = library.firstOrNull { it.id == id } ?: return
        archiveCurrent()
        stopRest()
        setLibraryAndSave(library.filter { it.id != id })
        setActiveId(p.id)
        setWorkoutsAndSave(p.workouts)
        savePlanName(p.name)
        saveNotes(p.notes)
    }

    fun renameSaved(id: String, name: String) {
        val t = name.trim()
        if (t.isEmpty()) return
        setLibraryAndSave(library.map { if (it.id == id) it.copy(name = t) else it })
    }

    fun deleteSaved(id: String) {
        setLibraryAndSave(library.filter { it.id != id })
    }

    /** Удалить текущий план: следующим станет последний сохранённый (или пустой) */
    fun deleteCurrent() {
        stopRest()
        val next = library.firstOrNull()
        if (next != null) {
            setLibraryAndSave(library.drop(1))
            setActiveId(next.id)
            setWorkoutsAndSave(next.workouts)
            savePlanName(next.name)
            saveNotes(next.notes)
        } else {
            setActiveId(newId())
            setWorkoutsAndSave(emptyList())
            savePlanName("Мой план")
            saveNotes("")
        }
    }

    fun duplicateCurrent() {
        val copy = currentAsSaved().copy(
            id = newId(),
            name = "$planName (копия)",
            workouts = ImportExport.cleaned(workouts),
            updated = System.currentTimeMillis()
        )
        setLibraryAndSave(listOf(copy) + library)
    }

    fun saveNotes(text: String) {
        planNotes = text.trim()
        prefs.edit().putString("planNotes", planNotes).apply()
    }

    fun resetProgram() {
        archiveCurrent()
        setActiveId(newId())
        stopRest()
        setWorkoutsAndSave(Program.make())
        savePlanName(DEFAULT_PLAN_NAME)
        saveNotes("")
    }

    /** Импорт: заменить план целиком или добавить тренировки к текущему */
    fun applyImport(r: ImportResult, replace: Boolean) {
        if (replace) {
            archiveCurrent()
            setActiveId(newId())
            replaceProgram(r.workouts)
            r.name?.takeIf { it.isNotBlank() }?.let { savePlanName(it) }
            saveNotes(r.notes ?: "")
        } else {
            appendProgram(r.workouts)
            val extra = r.notes
            if (!extra.isNullOrBlank()) saveNotes(if (planNotes.isEmpty()) extra else planNotes + "\n\n" + extra)
        }
    }

    // ---------- свой план ----------

    fun newEmptyPlan() {
        archiveCurrent()
        setActiveId(newId())
        replaceProgram(emptyList())
        savePlanName("Мой план")
        saveNotes("")
    }

    fun renamePlan(name: String) {
        val t = name.trim()
        if (t.isNotEmpty()) savePlanName(t)
    }

    private fun renumbered(list: List<Workout>): List<Workout> =
        list.mapIndexed { i, w -> w.copy(number = i + 1) }

    fun addWorkout(title: String, legDay: Boolean) {
        val n = workouts.size + 1
        val w = Workout(
            number = n,
            title = title.trim().ifEmpty { "Тренировка $n" },
            subtitle = if (legDay) "День ног" else "Своя тренировка",
            legDay = legDay,
            exercises = emptyList()
        )
        setWorkoutsAndSave(workouts + w)
    }

    fun renameWorkout(id: String, title: String) {
        val t = title.trim()
        if (t.isEmpty()) return
        mutateWorkout(id) { it.copy(title = t) }
    }

    fun deleteWorkout(id: String) {
        setWorkoutsAndSave(renumbered(workouts.filter { it.id != id }))
    }

    fun moveWorkout(id: String, delta: Int) {
        val i = workouts.indexOfFirst { it.id == id }
        val j = i + delta
        if (i < 0 || j < 0 || j >= workouts.size) return
        val list = workouts.toMutableList()
        val tmp = list[i]
        list[i] = list[j]
        list[j] = tmp
        setWorkoutsAndSave(renumbered(list))
    }

    fun toggleMain(wid: String, eid: String) {
        mutateExercise(wid, eid) { e ->
            if (e.kind == Kind.MAIN) e.copy(kind = Kind.ACCESSORY, rest = 90)
            else e.copy(kind = Kind.MAIN, rest = 180)
        }
    }

    companion object {
        const val DEFAULT_PLAN_NAME = "Блок 02 · Акцент на верх"
    }

    // ---------- queries ----------

    val nextWorkout: Workout? get() = workouts.firstOrNull { it.completedAt == null }
    val doneCount: Int get() = workouts.count { it.completedAt != null }

    fun workout(id: String): Workout? = workouts.firstOrNull { it.id == id }

    val allExerciseNames: List<String>
        get() {
            val seen = LinkedHashSet<String>()
            for (w in workouts) for (e in w.exercises) seen.add(e.name)
            return seen.toList()
        }

    // ---------- mutations ----------

    private fun mutateWorkout(id: String, change: (Workout) -> Workout) {
        setWorkoutsAndSave(workouts.map { if (it.id == id) change(it) else it })
    }

    private fun mutateExercise(wid: String, eid: String, change: (Exercise) -> Exercise) {
        mutateWorkout(wid) { w ->
            w.copy(exercises = w.exercises.map { if (it.id == eid) change(it) else it })
        }
    }

    fun toggleSet(wid: String, eid: String, sid: String) {
        var restAfter = 0
        var name = ""
        mutateExercise(wid, eid) { e ->
            val k = e.sets.indexOfFirst { it.id == sid }
            if (k < 0) return@mutateExercise e
            val nowDone = !e.sets[k].done
            val newSets = e.sets.mapIndexed { i, s -> if (i == k) s.copy(done = nowDone) else s }
            if (nowDone) {
                restAfter = e.rest
                name = e.name
            }
            e.copy(sets = newSets)
        }
        if (restAfter > 0) startRest(restAfter, wid, eid, name)
    }

    /** Время отдыха для одного упражнения (точное, в секундах) */
    fun setRest(wid: String, eid: String, seconds: Int) {
        mutateExercise(wid, eid) { it.copy(rest = maxOf(0, seconds)) }
    }

    fun updateSet(wid: String, eid: String, sid: String, weight: Double, reps: Int, applyToNext: Boolean) {
        mutateExercise(wid, eid) { e ->
            val k = e.sets.indexOfFirst { it.id == sid }
            if (k < 0) return@mutateExercise e
            val newSets = e.sets.mapIndexed { i, s ->
                when {
                    i == k -> if (s.isMax) s.copy(weight = weight, actual = reps) else s.copy(weight = weight, target = reps)
                    i > k && applyToNext -> if (s.isMax) s.copy(weight = weight) else s.copy(weight = weight, target = reps)
                    else -> s
                }
            }
            e.copy(sets = newSets)
        }
    }

    fun addSet(wid: String, eid: String) {
        mutateExercise(wid, eid) { e ->
            val last = e.sets.lastOrNull()
            val s = if (last != null) SetEntry(weight = last.weight, target = last.target)
            else SetEntry(weight = 0.0, target = 10)
            e.copy(sets = e.sets + s)
        }
    }

    fun removeSet(wid: String, eid: String) {
        mutateExercise(wid, eid) { e ->
            if (e.sets.size > 1) e.copy(sets = e.sets.dropLast(1)) else e
        }
    }

    fun rename(wid: String, eid: String, name: String) {
        val t = name.trim()
        if (t.isEmpty()) return
        mutateExercise(wid, eid) { it.copy(name = t) }
    }

    fun setVideo(wid: String, eid: String, link: String) {
        val t = link.trim()
        mutateExercise(wid, eid) { it.copy(video = t.ifEmpty { null }) }
    }

    fun deleteExercise(wid: String, eid: String) {
        mutateWorkout(wid) { w -> w.copy(exercises = w.exercises.filter { it.id != eid }) }
    }

    fun addExercise(wid: String, name: String) {
        val t = name.trim()
        if (t.isEmpty()) return
        val new = Exercise(
            name = t,
            kind = Kind.ACCESSORY,
            rest = 90,
            sets = List(3) { SetEntry(weight = 0.0, target = 10) },
            custom = true
        )
        mutateWorkout(wid) { w ->
            val idx = w.exercises.indexOfFirst { it.kind == Kind.FINISHER || it.kind == Kind.STRETCH }
            val list = w.exercises.toMutableList()
            if (idx >= 0) list.add(idx, new) else list.add(new)
            w.copy(exercises = list)
        }
    }

    fun complete(wid: String) {
        stopRest()
        mutateWorkout(wid) { it.copy(completedAt = System.currentTimeMillis()) }
    }

    fun reopen(wid: String) {
        mutateWorkout(wid) { it.copy(completedAt = null) }
    }

    // ---------- hacks ----------

    fun addHack(title: String, link: String, exercise: String?) {
        val l = link.trim()
        if (l.isEmpty()) return
        val t = title.trim().ifEmpty { "Лайфхак" }
        setHacksAndSave(listOf(Hack(title = t, link = l, exercise = exercise)) + hacks)
    }

    fun deleteHack(id: String) {
        setHacksAndSave(hacks.filter { it.id != id })
    }

    fun hacksFor(exercise: String): List<Hack> = hacks.filter { it.exercise == exercise }

    // ---------- rest timer ----------

    private fun alarmIntent(): PendingIntent = PendingIntent.getBroadcast(
        ctx, 1, Intent(ctx, RestReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun scheduleAlarm(at: Long) {
        try {
            val am = ctx.getSystemService(AlarmManager::class.java) ?: return
            am.cancel(alarmIntent())
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarmIntent())
        } catch (_: Exception) {
        }
    }

    private fun cancelAlarm() {
        try {
            ctx.getSystemService(AlarmManager::class.java)?.cancel(alarmIntent())
        } catch (_: Exception) {
        }
    }

    fun startRest(seconds: Int, wid: String? = null, eid: String? = null, name: String = "") {
        TimerSound.stop()
        if (seconds <= 0) {
            stopRest()
            return
        }
        restWorkoutId = wid
        restExerciseId = eid
        restName = name
        restTotal = seconds
        val end = System.currentTimeMillis() + seconds * 1000L
        restEnd = end
        scheduleAlarm(end)
    }

    /** Поставить точное время текущему таймеру и запомнить его для этого упражнения */
    fun setCurrentRest(seconds: Int) {
        val w = restWorkoutId
        val e = restExerciseId
        if (w != null && e != null) setRest(w, e, seconds)
        startRest(seconds, w, e, restName)
    }

    fun stopRest() {
        restEnd = null
        TimerSound.stop()
        cancelAlarm()
    }

    /** Время вышло, пока приложение свёрнуто: сигнал даст уведомление */
    fun clearRestSilently() {
        restEnd = null
    }

    fun finishRest() {
        restEnd = null
        cancelAlarm()
        TimerSound.play(ctx)
    }
}
