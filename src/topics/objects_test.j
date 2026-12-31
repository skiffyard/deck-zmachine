# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# zmachine - white-box tests for the objects topic.
# Spliced into zmachine_test.j via include - run with:
#   jennifer test src/zmachine_test.j

func putMissingProperty() {
    def m as Machine init story(LANTERN3);
    putProp($m, HALL, 1, 5);
}

func badAttribute() {
    def m as Machine init story(LANTERN3);
    hasAttr($m, HALL, 32);
}

func objectZero() {
    def m as Machine init story(LANTERN3);
    objectAddress($m, 0);
}

func testTheTree() {
    for (def path in [LANTERN3, LANTERN5]) {
        def m as Machine init story($path);
        testing.assertEqual(toText($m, shortName($m, HALL).codes), "Hall");
        testing.assertEqual(link($m, LAMP, 0), HALL);
        testing.assertEqual(link($m, HALL, 2), PLAYER);
        testing.assertEqual(link($m, PLAYER, 1), LAMP);
        testing.assertEqual(link($m, LAMP, 1), 0);
        testing.assertEqual(link($m, 0, 0), 0);
    }
}

func testInsertAndDetach() {
    for (def path in [LANTERN3, LANTERN5]) {
        def m as Machine init story($path);
        $m = insertObject($m, LAMP, PLAYER);
        testing.assertEqual(link($m, LAMP, 0), PLAYER);
        testing.assertEqual(link($m, PLAYER, 2), LAMP);
        testing.assertEqual(link($m, LAMP, 1), 0);
        testing.assertEqual(link($m, HALL, 2), PLAYER);
        testing.assertEqual(link($m, PLAYER, 1), 0);
        $m = detach($m, PLAYER);
        testing.assertEqual(link($m, HALL, 2), 0);
        testing.assertEqual(link($m, PLAYER, 0), 0);
        # the lamp went with the player
        testing.assertEqual(link($m, LAMP, 0), PLAYER);
    }
}

func testDetachFromTheMiddleOfASiblingList() {
    def m as Machine init story(LANTERN3);
    $m = insertObject($m, GARDEN, HALL);
    # HALL's children: GARDEN, PLAYER, LAMP
    $m = detach($m, PLAYER);
    testing.assertEqual(link($m, GARDEN, 1), LAMP);
    testing.assertEqual(link($m, PLAYER, 0), 0);
}

func testAttributes() {
    for (def path in [LANTERN3, LANTERN5]) {
        def m as Machine init story($path);
        testing.assertTrue(not hasAttr($m, LAMP, 0));
        $m = setAttr($m, LAMP, 0, true);
        $m = setAttr($m, LAMP, 31, true);
        testing.assertTrue(hasAttr($m, LAMP, 0));
        testing.assertTrue(hasAttr($m, LAMP, 31));
        testing.assertEqual($m.mem[objectAddress($m, LAMP)] & 0x80, 0x80);
        $m = setAttr($m, LAMP, 0, false);
        testing.assertTrue(not hasAttr($m, LAMP, 0));
        testing.assertTrue(not hasAttr($m, 0, 0));
    }
    def m5 as Machine init story(LANTERN5);
    $m5 = setAttr($m5, LAMP, 47, true);
    testing.assertTrue(hasAttr($m5, LAMP, 47));
    testing.assertThrows("badAttribute", ERROR_KIND);
    testing.assertThrows("objectZero", ERROR_KIND);
}

func testProperties() {
    for (def path in [LANTERN3, LANTERN5]) {
        def m as Machine init story($path);
        # the name property holds two dictionary words
        def first as int init nextProp($m, LAMP, 0);
        testing.assertTrue($first != 0);
        def data as int init propAddress($m, LAMP, $first);
        testing.assertTrue($data != 0);
        testing.assertEqual(propLength($m, $data), 4);
        testing.assertEqual(getProp($m, LAMP, $first), word($m.mem, $data));
        testing.assertEqual(nextProp($m, LAMP, $first), 0);
        testing.assertEqual(propAddress($m, HALL, $first), 0);
        testing.assertEqual(propLength($m, 0), 0);
        $m = putProp($m, LAMP, $first, 0x1234);
        testing.assertEqual(getProp($m, LAMP, $first), 0x1234);
    }
}

func testMissingPropertiesUseTheDefaults() {
    def m as Machine init story(LANTERN3);
    $m = storeWord($m, $m.objects + 2 * 9, 77);
    testing.assertEqual(getProp($m, HALL, 10), 77);
    testing.assertThrows("putMissingProperty", ERROR_KIND);
}

func detachFromALoop() {
    def m as Machine init story(LANTERN3);
    # the player is the only child of the hall and its own sibling
    $m = setLink($m, HALL, 2, PLAYER);
    $m = setLink($m, PLAYER, 1, PLAYER);
    $m = setLink($m, LAMP, 0, HALL);
    detach($m, LAMP);
}

func readAnEndlessPropertyList() {
    def m as Machine init load(bare(3, []));
    # object 1 at 0x13e, its property list at 0x1000: number 31, one byte, on and on
    $m.mem[0x145] = 0x10;
    for (def i in 0..200) {
        $m.mem[0x1001 + $i] = 31;
    }
    propAddress($m, 1, 5);
}

func testDamagedObjectsAreRefused() {
    testing.assertThrows("detachFromALoop", ERROR_KIND);
    testing.assertThrows("readAnEndlessPropertyList", ERROR_KIND);
}

func testDetachCountsTheSiblingsItPasses() {
    def m as Machine init story(LANTERN5);
    # the garden's children: 1, 2, 3 and the lamp
    $m = setLink($m, GARDEN, 2, 1);
    $m = setLink($m, 1, 1, 2);
    $m = setLink($m, 2, 1, 3);
    $m = setLink($m, 3, 1, LAMP);
    $m = setLink($m, LAMP, 0, GARDEN);
    $m = setLink($m, LAMP, 1, 0);
    $m = detach($m, LAMP);
    testing.assertEqual($m.work, 3);
    testing.assertEqual(link($m, 3, 1), 0);
}
