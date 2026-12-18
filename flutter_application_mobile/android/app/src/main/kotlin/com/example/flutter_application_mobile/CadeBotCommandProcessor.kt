package com.example.flutter_application_mobile

import org.apache.commons.text.similarity.LevenshteinDistance
import kotlin.math.max

object CadeBotCommandProcessor {

    private const val SIMILARITY_THRESHOLD = 0.95 // Độ giống câu lệnh tối thiểu
    private const val CONFIDENCE_THRESHOLD = 0.80 // Ngưỡng Vosk confidence
    private const val MATCH_SCORE_THRESHOLD = 0.85 // Score tổng tối thiểu

    val COMMANDS_VI = arrayOf(
        "nguy hiểm", "nguy hiem", "nguy hiểm quá",
        "cứu", "cứu tôi", "cứu với", "báo động", "khẩn cấp",
        "giúp tôi", "cứu cứu", "cứu tui", "báo động khẩn"
    )

    val COMMANDS_EN = arrayOf(
        "help", "help me", "sos", "emergency", "call police"
    )

    data class VoskWordItem(val word: String, val conf: Double)

    data class CommandResult(
        val command: String?,
        val score: Double,
        val confidence: Double,
        val similarity: Double,
        val isMatched: Boolean
    )

    fun getVoskGrammar(commands: Array<String>): String {
        val sb = StringBuilder("[")
        for (cmd in commands) {
            sb.append("\"").append(cmd).append("\", ")
        }
        sb.append("\"[unk]\"]")
        return sb.toString()
    }

    fun findBestMatch(
        detectedText: String?,
        wordList: List<VoskWordItem>?,
        availableCommands: Array<String>
    ): CommandResult {
        if (detectedText.isNullOrBlank()) {
            return CommandResult(null, 0.0, 0.0, 0.0, false)
        }

        val text = normalize(detectedText)
        if (text.isEmpty()) {
            return CommandResult(null, 0.0, 0.0, 0.0, false)
        }

        // Grammar Vosk có token [unk] cho âm thanh không khớp lệnh; nếu câu
        // nhận được chứa token này thì chắc chắn không phải lệnh SOS.
        if (text.contains("[unk]") || text.contains("unk")) {
            return CommandResult(null, 0.0, 0.0, 0.0, false)
        }

        // Không có confidence thật từ Vosk thì không được coi là khớp.
        val confidence = averageConfidence(wordList)
            ?: return CommandResult(null, 0.0, 0.0, 0.0, false)
        if (confidence < CONFIDENCE_THRESHOLD) {
            return CommandResult(null, 0.0, confidence, 0.0, false)
        }

        var bestCmd: String? = null
        var maxSimilarity = 0.0
        val lcd = LevenshteinDistance.getDefaultInstance()

        for (cmd in availableCommands) {
            val target = normalize(cmd)
            if (target.isEmpty()) continue

            val similarity = calculateSimilarity(text, target, lcd)
            if (similarity > maxSimilarity) {
                maxSimilarity = similarity
                bestCmd = cmd
            }
        }

        // Score cuối phản ánh cả độ giống câu lệnh và độ tin cậy nhận dạng,
        // nên không còn cố định 1.0 khi câu nói không thật sự khớp.
        val score = round3(maxSimilarity * confidence)
        val isMatched = maxSimilarity >= SIMILARITY_THRESHOLD &&
            confidence >= CONFIDENCE_THRESHOLD &&
            score >= MATCH_SCORE_THRESHOLD

        return CommandResult(
            command = if (isMatched) bestCmd else null,
            score = score,
            confidence = confidence,
            similarity = maxSimilarity,
            isMatched = isMatched
        )
    }

    private fun averageConfidence(wordList: List<VoskWordItem>?): Double? {
        if (wordList.isNullOrEmpty()) return null
        var sum = 0.0
        var count = 0
        for (item in wordList) {
            val conf = item.conf
            if (!conf.isFinite()) continue
            sum += conf.coerceIn(0.0, 1.0)
            count++
        }
        if (count == 0) return null
        return round3(sum / count)
    }

    private fun calculateSimilarity(s1: String, s2: String, lcd: LevenshteinDistance): Double {
        if (s1 == s2) return 1.0

        // Chỉ chấp nhận câu nói chứa nguyên cụm lệnh, không chấp nhận chiều
        // ngược lại (câu nói ngắn nằm trong lệnh) vì dễ kích hoạt nhầm.
        if (s1.contains(s2)) return 0.97

        val distance = lcd.apply(s1, s2)
        val maxLength = max(s1.length, s2.length)
        if (maxLength == 0) return 0.0
        return 1.0 - (distance.toDouble() / maxLength.toDouble())
    }

    private fun normalize(value: String): String {
        return value
            .trim()
            .lowercase()
            .replace(Regex("\\s+"), " ")
            .replace(Regex("[.,!?;:\"'“”‘’…]+"), "")
            .trim()
    }

    private fun round3(value: Double): Double = Math.round(value * 1000.0) / 1000.0
}
