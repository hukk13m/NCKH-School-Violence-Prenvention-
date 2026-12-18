package com.example.flutter_application_mobile

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CadeBotCommandProcessorTest {

    private fun words(vararg pairs: Pair<String, Double>) =
        pairs.map { CadeBotCommandProcessor.VoskWordItem(it.first, it.second) }

    @Test
    fun `exact emergency phrase with high confidence is matched`() {
        val result = CadeBotCommandProcessor.findBestMatch(
            "cứu tôi",
            words("cứu" to 0.94, "tôi" to 0.91),
            CadeBotCommandProcessor.COMMANDS_VI,
        )

        assertTrue(result.isMatched)
        assertTrue("score should reflect confidence, not default to 1.0", result.score < 1.0)
        assertTrue("score should stay above the trigger threshold", result.score >= 0.70)
    }

    @Test
    fun `unrelated speech with high confidence is not matched`() {
        val result = CadeBotCommandProcessor.findBestMatch(
            "hôm nay trời đẹp quá",
            words("hôm" to 0.95, "nay" to 0.95, "trời" to 0.95, "đẹp" to 0.95, "quá" to 0.95),
            CadeBotCommandProcessor.COMMANDS_VI,
        )

        assertFalse(result.isMatched)
    }

    @Test
    fun `exact phrase with low confidence is not matched`() {
        val result = CadeBotCommandProcessor.findBestMatch(
            "cứu tôi",
            words("cứu" to 0.20, "tôi" to 0.18),
            CadeBotCommandProcessor.COMMANDS_VI,
        )

        assertFalse(result.isMatched)
    }

    @Test
    fun `missing word confidence is not treated as perfect confidence`() {
        val result = CadeBotCommandProcessor.findBestMatch(
            "cứu tôi",
            null,
            CadeBotCommandProcessor.COMMANDS_VI,
        )

        assertFalse(result.isMatched)
    }

    @Test
    fun `stop is not treated as an emergency command`() {
        assertFalse(CadeBotCommandProcessor.COMMANDS_EN.contains("stop"))
    }
}
