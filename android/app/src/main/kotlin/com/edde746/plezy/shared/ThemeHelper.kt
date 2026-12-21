package com.edde746.plezy.shared

import android.graphics.Color

object ThemeHelper {
  fun themeColor(mode: String?): Int? = when (mode) {
    "oled" -> Color.BLACK
    "dark" -> Color.parseColor("#08080A")
    "light" -> Color.parseColor("#F7F7F8")
    else -> null
  }
}
