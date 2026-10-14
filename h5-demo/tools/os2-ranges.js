/**
 * OS/2 表位域定义（供 tools/font-repair.js 使用）
 *
 * ulUnicodeRange 的「位号 -> 码点区间」来自 OpenType 1.9.1 规范
 *   https://learn.microsoft.com/en-us/typography/opentype/spec/os2
 * 由 tools/font-repair.js 按字体 cmap 的真实覆盖计算应置位，而非照抄原字体声明。
 *
 * 注意两个常见记错：
 *   - CJK 统一表意文字是 bit 59（U+4E00-9FFF），不是 bit 60
 *   - 半角及全角形式是 bit 68（U+FF00-FFEF），不是 bit 69
 * 已剔除超出 BMP 的区间（本字体 cmap 为 format 4，仅覆盖 BMP）。
 */
'use strict';

const UNICODE_RANGES = [
    [0, 0x0000, 0x007F, 'Basic Latin'],
    [1, 0x0080, 0x00FF, 'Latin-1 Supplement'],
    [2, 0x0100, 0x017F, 'Latin Extended-A'],
    [3, 0x0180, 0x024F, 'Latin Extended-B'],
    [4, 0x0250, 0x02AF, 'IPA Extensions'],
    [4, 0x1D00, 0x1D7F, 'Phonetic Extensions'],
    [5, 0x02B0, 0x02FF, 'Spacing Modifier Letters'],
    [6, 0x0300, 0x036F, 'Combining Diacritical Marks'],
    [7, 0x0370, 0x03FF, 'Greek and Coptic'],
    [8, 0x2C80, 0x2CFF, 'Coptic'],
    [9, 0x0400, 0x04FF, 'Cyrillic'],
    [9, 0x0500, 0x052F, 'Cyrillic Supplement'],
    [10, 0x0530, 0x058F, 'Armenian'],
    [11, 0x0590, 0x05FF, 'Hebrew'],
    [13, 0x0600, 0x06FF, 'Arabic'],
    [15, 0x0900, 0x097F, 'Devanagari'],
    [24, 0x0E00, 0x0E7F, 'Thai'],
    [28, 0x1100, 0x11FF, 'Hangul Jamo'],
    [29, 0x1E00, 0x1EFF, 'Latin Extended Additional'],
    [30, 0x1F00, 0x1FFF, 'Greek Extended'],
    [31, 0x2000, 0x206F, 'General Punctuation'],
    [31, 0x2E00, 0x2E7F, 'Supplemental Punctuation'],
    [32, 0x2070, 0x209F, 'Superscripts And Subscripts'],
    [33, 0x20A0, 0x20CF, 'Currency Symbols'],
    [34, 0x20D0, 0x20FF, 'Combining Diacritical Marks For Symbols'],
    [35, 0x2100, 0x214F, 'Letterlike Symbols'],
    [36, 0x2150, 0x218F, 'Number Forms'],
    [37, 0x2190, 0x21FF, 'Arrows'],
    [38, 0x2200, 0x22FF, 'Mathematical Operators'],
    [39, 0x2300, 0x23FF, 'Miscellaneous Technical'],
    [40, 0x2400, 0x243F, 'Control Pictures'],
    [41, 0x2440, 0x245F, 'Optical Character Recognition'],
    [42, 0x2460, 0x24FF, 'Enclosed Alphanumerics'],
    [43, 0x2500, 0x257F, 'Box Drawing'],
    [44, 0x2580, 0x259F, 'Block Elements'],
    [45, 0x25A0, 0x25FF, 'Geometric Shapes'],
    [46, 0x2600, 0x26FF, 'Miscellaneous Symbols'],
    [47, 0x2700, 0x27BF, 'Dingbats'],
    [48, 0x3000, 0x303F, 'CJK Symbols And Punctuation'],
    [49, 0x3040, 0x309F, 'Hiragana'],
    [50, 0x30A0, 0x30FF, 'Katakana'],
    [51, 0x3100, 0x312F, 'Bopomofo'],
    [52, 0x3130, 0x318F, 'Hangul Compatibility Jamo'],
    [54, 0x3200, 0x32FF, 'Enclosed CJK Letters And Months'],
    [55, 0x3300, 0x33FF, 'CJK Compatibility'],
    [56, 0xAC00, 0xD7AF, 'Hangul Syllables'],
    [59, 0x4E00, 0x9FFF, 'CJK Unified Ideographs'],
    [59, 0x2E80, 0x2EFF, 'CJK Radicals Supplement'],
    [59, 0x2F00, 0x2FDF, 'Kangxi Radicals'],
    [59, 0x2FF0, 0x2FFF, 'Ideographic Description Characters'],
    [59, 0x3400, 0x4DBF, 'CJK Unified Ideographs Extension A'],
    [59, 0x3190, 0x319F, 'Kanbun'],
    [60, 0xE000, 0xF8FF, 'Private Use Area (plane 0)'],
    [61, 0x31C0, 0x31EF, 'CJK Strokes'],
    [61, 0xF900, 0xFAFF, 'CJK Compatibility Ideographs'],
    [62, 0xFB00, 0xFB4F, 'Alphabetic Presentation Forms'],
    [63, 0xFB50, 0xFDFF, 'Arabic Presentation Forms-A'],
    [64, 0xFE20, 0xFE2F, 'Combining Half Marks'],
    [65, 0xFE10, 0xFE1F, 'Vertical Forms'],
    [65, 0xFE30, 0xFE4F, 'CJK Compatibility Forms'],
    [66, 0xFE50, 0xFE6F, 'Small Form Variants'],
    [67, 0xFE70, 0xFEFF, 'Arabic Presentation Forms-B'],
    [68, 0xFF00, 0xFFEF, 'Halfwidth And Fullwidth Forms'],
    [69, 0xFFF0, 0xFFFF, 'Specials'],
    [82, 0x2800, 0x28FF, 'Braille Patterns'],
    [91, 0xFE00, 0xFE0F, 'Variation Selectors']
];

/**
 * ulCodePageRange1 的位号定义（bits 0-31）。
 * 位号取自 OpenType OS/2 规范的 Code Page Bit Assignments 表；每项只保留该位
 * 主要覆盖的码点区间，用于按字体真实覆盖判断是否置位。
 */
const CODEPAGE_RANGES = [
    [0, 0x0000, 0x00FF, 'Latin 1 (1252)'],
    [1, 0x0100, 0x017F, 'Latin 2 (1250)'],
    [2, 0x0400, 0x04FF, 'Cyrillic (1251)'],
    [3, 0x0370, 0x03FF, 'Greek (1253)'],
    [4, 0x011E, 0x011E, 'Turkish (1254)'],
    [5, 0x0590, 0x05FF, 'Hebrew (1255)'],
    [6, 0x0600, 0x06FF, 'Arabic (1256)'],
    [7, 0x0156, 0x0157, 'Baltic (1257)'],
    [16, 0x0E00, 0x0E7F, 'Thai (874)'],
    [17, 0x3040, 0x30FF, 'Japanese (932)'],
    [18, 0xAC00, 0xD7AF, 'Korean Wansung (949)'],
    [19, 0x4E00, 0x9FFF, 'Simplified Chinese (936)'],
    [20, 0xAC00, 0xD7AF, 'Korean Johab (1361)'],
    [21, 0x0E00, 0x0E7F, 'Vietnamese (1258)'],
    [29, 0x4E00, 0x9FFF, 'Mac Chinese Simplified'],
    [30, 0x0E00, 0x0E7F, 'Mac Thai'],
    [31, 0x0000, 0x00FF, 'Macintosh Character Set (US Roman)']
];

module.exports = { UNICODE_RANGES, CODEPAGE_RANGES };
