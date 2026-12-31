# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.29.0

# zmachine - white-box tests for the quetzal topic.
# Spliced into zmachine_test.j via include - run with:
#   jennifer test src/zmachine_test.j

/**
 * Play Lantern into the garden with the lamp, save there, and return the
 * save file.
 * @param path {string} the story file
 * @return {bytes} the Quetzal file
 */
func gardenSave(path as string) {
    def m as Machine init play(started($path), ["take lamp", "n", "save"]);
    return saveData($m);
}

/**
 * Lantern in the hall, waiting for the file of a restore.
 * @param path {string} the story file
 * @return {Machine} the machine
 */
func restoring(path as string) {
    return play(started($path), ["restore"]);
}

func saveDataWhileReading() {
    saveData(started(LANTERN5));
}

func resumeWhileReading() {
    resume(started(LANTERN5), true);
}

func restoreWhileReading() {
    restore(started(LANTERN5), gardenSave(LANTERN5));
}

func restoreGarbage() {
    restore(restoring(LANTERN5), encoding.encode("utf-8", "FORM....IFZS"));
}

func restoreOtherStory() {
    restore(restoring(LANTERN5), gardenSave(LANTERN8));
}

func restoreTruncated() {
    def data as bytes init gardenSave(LANTERN5);
    restore(restoring(LANTERN5), $data[..len($data) - 20]);
}

func testSaveWritesAQuetzalFile() {
    def data as bytes init gardenSave(LANTERN5);
    testing.assertEqual(encoding.decode("utf-8", $data[0..4]), "FORM");
    testing.assertEqual(getBE($data, 4, 4), len($data) - 8);
    testing.assertEqual(encoding.decode("utf-8", $data[8..16]), "IFZSIFhd");
    testing.assertTrue(binary.contains($data, encoding.encode("utf-8", "CMem")));
    testing.assertTrue(binary.contains($data, encoding.encode("utf-8", "Stks")));
}

func testTheDummyFrameIsZero() {
    def m as Machine init play(started(LANTERN5), ["save"]);
    def stacks as bytes init writeStacks($m);
    for (def i in 0..6) {
        testing.assertEqual($stacks[$i], 0);
    }
}

func testResumeTellsTheGameHowTheSaveWent() {
    for (def path in [LANTERN3, LANTERN5]) {
        def m as Machine init play(started($path), ["save"]);
        testing.assertEqual(output(resume($m, true)), "Saved.\n\n>");
        testing.assertEqual(output(resume($m, false)), "Save failed.\n\n>");
    }
}

func testRestoreReturnsToTheSavedState() {
    for (def path in [LANTERN3, LANTERN5, LANTERN8]) {
        def m as Machine init restore(restoring($path), gardenSave($path));
        # the game goes on from its save instruction, which now succeeded
        testing.assertEqual(output($m), "Saved.\n\n>");
        $m = send($m, "look");
        testing.assertEqual(
            output($m),
            "Garden\nAn overgrown garden. The hall is to the south.\n\n>");
        $m = send($m, "i");
        testing.assertEqual(output($m), "You are carrying:\n  brass lamp\n\n>");
    }
}

func testARefusedRestoreFails() {
    def m as Machine init resume(restoring(LANTERN5), true);
    testing.assertEqual(output($m), "Restore failed.\n\n>");
}

func testABadSaveFileThrowsAndLeavesTheMachineWaiting() {
    testing.assertThrows("restoreGarbage", ERROR_KIND);
    testing.assertThrows("restoreOtherStory", ERROR_KIND);
    testing.assertThrows("restoreTruncated", ERROR_KIND);
    def m as Machine init restoring(LANTERN5);
    try {
        restore($m, binary.make(4));
    } catch (e) {
        testing.assertEqual($e.kind, ERROR_KIND);
    }
    testing.assertEqual(waiting($m), Wait.Restore);
}

func testHostMistakesAroundSaving() {
    testing.assertThrows("saveDataWhileReading", ERROR_KIND);
    testing.assertThrows("resumeWhileReading", ERROR_KIND);
    testing.assertThrows("restoreWhileReading", ERROR_KIND);
}

func testMemoryCompressionRoundTrips() {
    def m as Machine init play(started(LANTERN5), ["take lamp", "n"]);
    def packed as bytes init compressMemory($m);
    testing.assertTrue(len($packed) < $m.staticBase);
    testing.assertEqual(expandMemory($m, $packed, true), $m.mem);
    testing.assertEqual(expandMemory($m, $m.mem[..$m.staticBase], false), $m.mem);
    # a fresh machine differs from the story only in the header the interpreter writes
    def fresh as bytes init compressMemory(story(LANTERN5));
    testing.assertTrue(len($fresh) > 0 and len($fresh) < 64);
}

func testUndo() {
    def m as Machine init play(started(LANTERN5), ["take lamp", "n"]);
    $m = send($m, "undo");
    testing.assertEqual(output($m), "Undone.\n\n>");
    $m = send($m, "look");
    testing.assertTrue(strings.startsWith(output($m), "Hall\n"));
    $m = send($m, "undo");
    $m = send($m, "undo");
    $m = send($m, "i");
    testing.assertEqual(output($m), "You are empty-handed.\n\n>");
}

func testUndoKeepsALimitedHistory() {
    def lines as list of string init [];
    for (def i in 0..UNDO_DEPTH + 3) {
        $lines[] = "look";
    }
    def m as Machine init play(started(LANTERN5), $lines);
    testing.assertEqual(len($m.undos), UNDO_DEPTH);
    for (def i in 0..UNDO_DEPTH) {
        $m = send($m, "undo");
    }
    $m = send($m, "undo");
    testing.assertEqual(output($m), "Nothing to undo.\n\n>");
}

func restoreBinaryData() {
    def m as Machine init send(started(LANTERN5), "restore");
    restore($m, binary.make(64, 0xff));
}

func testASaveFileOfAnyBytesIsADeckError() {
    testing.assertThrows("restoreBinaryData", ERROR_KIND);
}

func testRestoreClosesTheUpperWindowInVersion3() {
    def m as Machine init started(LANTERN3);
    def file as bytes init gardenSave(LANTERN3);
    $m = split($m, 3);
    testing.assertEqual(len(readQuetzal($m, $file).upper), 0);
}

/**
 * Read a Stks body and return what it fails with.
 * @param body {bytes} the chunk body
 * @return {string} the message, "" when it is taken
 */
func stacksFailure(body as bytes) {
    try {
        readStacks(story(LANTERN5), $body);
    } catch (e) {
        testing.assertEqual($e.kind, ERROR_KIND);
        return $e.message;
    }
    return "";
}

/**
 * One frame of a Stks body without locals.
 * @param pc {int} the return address
 * @param mask {int} the argument mask
 * @param evals {int} words of evaluation stack, all 0
 * @return {bytes} the record
 */
func frameOf(pc as int, mask as int, evals as int) {
    def out as bytes init putBE(binary.make(0), $pc, 3);
    $out = putBE($out, 0, 2);
    $out[] = $mask;
    $out = putBE($out, $evals, 2);
    return binary.join([$out, binary.make(2 * $evals)]);
}

func testRestoredStacksAreChecked() {
    def dummy as bytes init frameOf(0, 0, 0);
    testing.assertEqual(stacksFailure(binary.join([$dummy, frameOf(0x500, 3, 2)])), "");
    testing.assertTrue(strings.contains(
        stacksFailure(binary.join([$dummy, frameOf(0xffffff, 0, 0)])),
        "returning to $ffffff"));
    testing.assertTrue(strings.contains(
        stacksFailure(binary.join([$dummy, frameOf(0x500, 5, 0)])),
        "arguments"));
}

func testARestoredStackHasTheMachinesLimits() {
    testing.assertEqual(stacksFailure(frameOf(0, 0, STACK_LIMIT)), "");
    testing.assertTrue(strings.contains(
        stacksFailure(binary.join([frameOf(0, 0, STACK_LIMIT), frameOf(0x500, 0, 1)])),
        "larger than the machine's"));
    def frames as list of bytes init [];
    for (def i in 0..FRAME_LIMIT // FRAME_SIZE) {
        $frames[] = frameOf(0x500, 0, 0);
    }
    testing.assertEqual(stacksFailure(binary.join($frames)), "");
    $frames[] = frameOf(0x500, 0, 0);
    testing.assertTrue(strings.contains(
        stacksFailure(binary.join($frames)),
        "larger than the machine's"));
}

func restoreOutsideTheStory() {
    def data as bytes init gardenSave(LANTERN5);
    # the program counter closes the IFhd chunk, which comes first
    $data[30] = 0xff;
    restore(restoring(LANTERN5), $data);
}

func testARestoredProgramCounterIsChecked() {
    testing.assertThrows("restoreOutsideTheStory", ERROR_KIND);
}
