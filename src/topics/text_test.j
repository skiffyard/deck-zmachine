# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# zmachine - white-box tests for the text topic.
# Spliced into zmachine_test.j via include - run with:
#   jennifer test src/zmachine_test.j

/**
 * ZSCII codes of an ASCII string.
 * @param s {string} the text
 * @return {list of int} its codes
 */
func codesOf(s as string) {
    def out as list of int init [];
    for (def ch in strings.chars($s)) {
        $out[] = convert.toCodepoint($ch);
    }
    return $out;
}

func testTheDefaultAlphabet() {
    def a as list of int init defaultAlphabet();
    testing.assertEqual(len($a), 78);
    testing.assertEqual($a[0], 97);
    testing.assertEqual($a[26], 65);
    testing.assertEqual($a[53], 13);
    testing.assertEqual($a[54], 48);
    testing.assertEqual($a[77], 41);
}

func testTheExtraCharacters() {
    def m as Machine init story(LANTERN5);
    testing.assertEqual(len(strings.chars(EXTRA_CHARS)), 69);
    testing.assertEqual($m.zscii[155], "ä");
    testing.assertEqual($m.zscii[176], "É");
    testing.assertEqual($m.zscii[223], "¿");
    testing.assertEqual($m.zscii[13], "\n");
    testing.assertEqual($m.zscii[1], "");
    testing.assertEqual(toText($m, [72, 105, 13, 155, 1]), "Hi\nä?");
}

func testInputCharactersToZscii() {
    def m as Machine init story(LANTERN5);
    testing.assertEqual(charToZscii($m, "a"), 97);
    testing.assertEqual(charToZscii($m, "\n"), 13);
    testing.assertEqual(charToZscii($m, "ß"), 161);
    testing.assertEqual(charToZscii($m, "€"), 63);
}

func testEncodedWordsAreFoundInTheDictionary() {
    for (def path in [LANTERN3, LANTERN5]) {
        def m as Machine init story($path);
        testing.assertTrue(lookup($m, $m.dict, encodeWord($m, codesOf("lamp"))) != 0);
        testing.assertTrue(lookup($m, $m.dict, encodeWord($m, codesOf("n"))) != 0);
        testing.assertEqual(lookup($m, $m.dict, encodeWord($m, codesOf("xyzzy"))), 0);
    }
}

func testWordsAreCutToTheVersionsLength() {
    def m3 as Machine init story(LANTERN3);
    def m5 as Machine init story(LANTERN5);
    testing.assertEqual(len(encodeWord($m3, codesOf("inventory"))), 4);
    testing.assertEqual(len(encodeWord($m5, codesOf("inventory"))), 6);
    # version 3 compares six letters only
    testing.assertEqual(encodeWord($m3, codesOf("invent")), encodeWord($m3, codesOf("inventory")));
    testing.assertTrue(lookup($m3, $m3.dict, encodeWord($m3, codesOf("inventxyz"))) != 0);
    testing.assertEqual(lookup($m5, $m5.dict, encodeWord($m5, codesOf("inventxyz"))), 0);
}

func testCharactersOutsideTheAlphabetsAreEscaped() {
    def m as Machine init story(LANTERN5);
    def enc as list of int init encodeWord($m, [155]);
    # 5 (shift to A2), 6 (escape), then 155 in two halves
    testing.assertEqual((($enc[0] << 8) | $enc[1]) >> 5, (5 << 5) | 6);
    testing.assertEqual((($enc[0] << 8) | $enc[1]) & 31, 155 >> 5);
}

func testDecodeReadsTheObjectNames() {
    def m as Machine init story(LANTERN3);
    testing.assertEqual(toText($m, shortName($m, LAMP).codes), "brass lamp");
    def t as int init propTable($m, LAMP);
    testing.assertEqual(skipString($m, $t + 1), $t + 1 + 2 * $m.mem[$t]);
}

func testTokeniseWritesTheParseBuffer() {
    def m as Machine init started(LANTERN5);
    $m = fillText($m, "Take  LAMP,now");
    def text as int init $m.readText;
    testing.assertEqual($m.mem[$text + 1], 14);
    testing.assertEqual($m.mem[$text + 2], 116);
    def parse as int init $m.readParse;
    $m = tokenise($m, $text, $parse, 0, false);
    # Inform's dictionary separates on "," as well as on spaces
    testing.assertEqual($m.mem[$parse + 1], 4);
    testing.assertTrue(word($m.mem, $parse + 2) != 0);
    testing.assertEqual($m.mem[$parse + 4], 4);
    testing.assertEqual($m.mem[$parse + 5], 2);
    testing.assertTrue(word($m.mem, $parse + 6) != 0);
    testing.assertEqual($m.mem[$parse + 9], 8);
    testing.assertEqual($m.mem[$parse + 13], 12);
    testing.assertEqual(word($m.mem, $parse + 14), 0);
    testing.assertEqual($m.mem[$parse + 16], 3);
}

func testTokeniseCanKeepUnknownWords() {
    def m as Machine init started(LANTERN5);
    $m = fillText($m, "lamp zzz");
    def parse as int init $m.readParse;
    $m = storeWord($m, $parse + 6, 0x1234);
    $m = tokenise($m, $m.readText, $parse, 0, true);
    testing.assertEqual($m.mem[$parse + 1], 2);
    testing.assertEqual(word($m.mem, $parse + 6), 0x1234);
}

func testVersion3TextIsZeroTerminated() {
    def m as Machine init started(LANTERN3);
    $m = fillText($m, "look");
    def text as int init $m.readText;
    testing.assertEqual($m.mem[$text + 1], 108);
    testing.assertEqual($m.mem[$text + 5], 0);
    testing.assertEqual(bufferChars($m, $text), codesOf("look"));
}

func testLongInputIsCutToTheBuffer() {
    def m as Machine init started(LANTERN5);
    $m = fillText($m, strings.replicate("a", 200));
    testing.assertEqual($m.mem[$m.readText + 1], 80);
}

func decodeALongString() {
    # 500 uses of an abbreviation of 3,000 characters
    def m as Machine init load(bare(5, []));
    $m.mem[0x300] = 0x08;
    for (def i in 0..1000) {
        $m.mem[0x1000 + 2 * $i] = 0x18;
        $m.mem[0x1001 + 2 * $i] = 0xc6;
    }
    $m.mem[0x17ce] = 0x98;
    for (def i in 0..500) {
        # z-characters 1, 0 and a space
        $m.mem[0x800 + 2 * $i] = 0x04;
    }
    $m.mem[0xbe6] = 0x84;
    decode($m, 0x800, false);
}

func testAbbreviationsAreHeldToTheOutputCap() {
    testing.assertThrows("decodeALongString", "limit");
}

func testUnicodeTextSkipsSurrogates() {
    testing.assertEqual(unicodeText(0x2192), "→");
    testing.assertEqual(unicodeText(0xd800), "");
    testing.assertEqual(unicodeText(0xdfff), "");
    # print_unicode of a surrogate, and of an arrow
    def code as list of int init [0xbe, 11, 0x3f, 0xd8, 0, 0xbe, 11, 0x3f, 0x21, 0x92, 0xba];
    def m as Machine init load(bare(5, $code));
    testing.assertEqual(output(run($m)), "?→");
}

func testControlCodesAreNoCharacters() {
    for (def code in [0, 8, 10, 13, 27, 31, 0x7f, 0x80, 0x9b, 0x9f, 0xd800]) {
        testing.assertEqual(unicodeText($code), "");
    }
    testing.assertEqual(unicodeText(32), " ");
    testing.assertEqual(unicodeText(0xa0), convert.fromCodepoint(0xa0));
    # print_unicode with ESC and "[", then quit
    def code as list of int init [0xbe, 0x0b, 0x7f, 0x1b, 0xbe, 0x0b, 0x7f, 0x5b, 0xba];
    def m as Machine init run(load(bare(5, $code)));
    testing.assertEqual(output($m), "?[");
}

func testAUnicodeTableCannotNameAControlCode() {
    def s as bytes init bare(5, [0xe5, 0x7f, 155, 0xe5, 0x7f, 156, 0xba]);
    # header extension at 0x200, Unicode table at 0x210: ESC and the euro sign
    $s[0x36] = 2;
    $s[0x201] = 3;
    $s[0x206] = 2;
    $s[0x207] = 0x10;
    $s[0x210] = 2;
    $s[0x212] = 0x1b;
    $s[0x213] = 0x20;
    $s[0x214] = 0xac;
    testing.assertEqual(output(run(load($s))), "?€");
}

func testABufferEndsAtItsCapacity() {
    def m as Machine init story(LANTERN3);
    $m.mem[0x40] = 3;
    for (def i in 0x41..0x50) {
        $m.mem[$i] = 97;
    }
    testing.assertEqual(bufferChars($m, 0x40), [97, 97, 97]);
}
