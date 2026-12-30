# Google ML Kit's Flutter plugin mentions every optional script options class,
# while Orbit bundles only the Latin recognition model. Suppress R8 missing
# class warnings for the unused Chinese, Devanagari, Japanese, and Korean
# option classes.
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# libtorrent4j is called from native code by name.
-keep class org.libtorrent4j.** { *; }

# smbj finds its packet handlers and ciphers by name, and mentions desktop
# classes Android does not have.
-keep class com.hierynomus.** { *; }
-keep class net.engio.mbassy.** { *; }
-keep class org.bouncycastle.** { *; }
-dontwarn javax.el.**
-dontwarn org.ietf.jgss.**
-dontwarn org.slf4j.**
-dontwarn javax.naming.**

# Found by name when the player looks for software decoders.
-keep class androidx.media3.decoder.ffmpeg.** { *; }
