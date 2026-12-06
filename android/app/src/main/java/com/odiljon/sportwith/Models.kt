package com.odiljon.sportwith

import android.net.Uri
import kotlinx.serialization.Serializable
import java.util.Locale
import java.util.UUID

fun newId(): String = UUID.randomUUID().toString()

@Serializable
enum class SetUnit { REPS, SECONDS }

@Serializable
enum class Kind(val title: String) {
    MAIN("Основа"),
    ACCESSORY("Аксессуары"),
    FINISHER("Спина · Кор · Хват"),
    STRETCH("Заминка")
}

@Serializable
data class SetEntry(
    val id: String = newId(),
    /** 0 = собственный вес */
    val weight: Double,
    /** 0 = на максимум */
    val target: Int,
    val actual: Int? = null,
    val done: Boolean = false
) {
    val isMax: Boolean get() = target == 0
    val value: Int? get() = actual ?: if (isMax) null else target
}

@Serializable
data class Exercise(
    val id: String = newId(),
    val name: String,
    val note: String = "",
    val kind: Kind,
    val unit: SetUnit = SetUnit.REPS,
    val perDumbbell: Boolean = false,
    val rest: Int,
    val sets: List<SetEntry>,
    val custom: Boolean = false,
    val video: String? = null
) {
    val doneCount: Int get() = sets.count { it.done }

    val bestE1RM: Double?
        get() {
            var best: Double? = null
            for (s in sets) {
                if (!s.done || s.weight <= 0) continue
                val reps = s.value ?: continue
                if (reps <= 0) continue
                val e = s.weight * (1.0 + reps / 30.0)
                if (best == null || e > best) best = e
            }
            return best
        }

    val techniqueUrl: String
        get() {
            val v = video?.trim()
            if (!v.isNullOrEmpty()) return if (v.startsWith("http")) v else "https://$v"
            return "https://www.youtube.com/results?search_query=" +
                Uri.encode("$name техника выполнения")
        }
}

@Serializable
data class Workout(
    val id: String = newId(),
    val number: Int,
    val title: String,
    val subtitle: String,
    val legDay: Boolean,
    val exercises: List<Exercise>,
    val completedAt: Long? = null
) {
    val totalSets: Int get() = exercises.sumOf { it.sets.size }
    val doneSets: Int get() = exercises.sumOf { it.doneCount }

    val tonnage: Double
        get() {
            var total = 0.0
            for (e in exercises) {
                if (e.unit != SetUnit.REPS) continue
                val k = if (e.perDumbbell) 2.0 else 1.0
                for (s in e.sets) {
                    if (s.done) total += s.weight * (s.value ?: 0) * k
                }
            }
            return total
        }
}

@Serializable
data class Hack(
    val id: String = newId(),
    val title: String,
    val link: String,
    val exercise: String? = null,
    val added: Long = System.currentTimeMillis()
) {
    private val uri: Uri?
        get() {
            val t = link.trim()
            if (t.isEmpty()) return null
            return Uri.parse(if (t.startsWith("http")) t else "https://$t")
        }

    val fullUrl: String get() = uri?.toString() ?: link

    val youtubeId: String?
        get() {
            val u = uri ?: return null
            val host = u.host?.lowercase(Locale.ROOT) ?: return null
            val parts = u.pathSegments ?: emptyList()
            if (host.contains("youtu.be")) return parts.firstOrNull()
            if (host.contains("youtube.com")) {
                u.getQueryParameter("v")?.let { return it }
                if (parts.size >= 2 && parts[0] in listOf("shorts", "embed", "live")) return parts[1]
            }
            return null
        }

    val instagramEmbed: String?
        get() {
            val u = uri ?: return null
            val host = u.host?.lowercase(Locale.ROOT) ?: return null
            if (!host.contains("instagram.com")) return null
            val parts = u.pathSegments ?: emptyList()
            if (parts.size >= 2 && parts[0] in listOf("reel", "reels", "p", "tv")) {
                val kind = if (parts[0] == "reels") "reel" else parts[0]
                return "https://www.instagram.com/$kind/${parts[1]}/embed/"
            }
            return null
        }

    val isInstagram: Boolean get() = link.lowercase(Locale.ROOT).contains("instagram.com")

    val thumbnail: String? get() = youtubeId?.let { "https://img.youtube.com/vi/$it/hqdefault.jpg" }

    val playerUrl: String
        get() = youtubeId?.let { "https://m.youtube.com/watch?v=$it" } ?: instagramEmbed ?: fullUrl
}

fun fmtKg(d: Double): String =
    if (d % 1.0 == 0.0) d.toInt().toString()
    else String.format(Locale.US, "%.1f", d).replace('.', ',')

fun timeStr(seconds: Int): String = String.format(Locale.US, "%d:%02d", seconds / 60, seconds % 60)

fun two(n: Int): String = String.format(Locale.US, "%02d", n)

/** Сохранённый план */
@Serializable
data class SavedPlan(
    val id: String = newId(),
    val name: String,
    val notes: String = "",
    val workouts: List<Workout>,
    val updated: Long = System.currentTimeMillis()
) {
    val doneCount: Int get() = workouts.count { it.completedAt != null }
    val isStarted: Boolean get() = doneCount > 0
    val exerciseCount: Int get() = workouts.sumOf { it.exercises.size }
}
