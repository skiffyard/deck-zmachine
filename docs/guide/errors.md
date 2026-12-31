# Errors

Every failure is an `Error`. A failed call leaves the machine you passed in
untouched.

| `kind` | When |
|---|---|
| `"zmachine"` (`ERROR_KIND`) | the file is not a supported story or is truncated, the call does not match what the machine waits for, an illegal instruction, a damaged save file, more than 13,000 nested calls, or the instruction limit (`setLimit`) passed without a request for input |
| `"limit"` | one call printed more than 1,048,576 characters without a request for input |
| `"runtime"` | the story read past the end of its memory |

```jennifer
try {
    $m = zmachine.restore($m, $data);
} catch (e) {
    io.printf("%s\n", $e.message);
    $m = zmachine.resume($m, false);
}
```
