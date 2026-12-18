// node tests/model.test.mjs
import { readFileSync } from "node:fs"
import assert from "node:assert/strict"
const src = readFileSync(new URL("../Model.js", import.meta.url), "utf8").replace(".pragma library", "")
const M = new Function(src + "; return { windowName, normalizedAddress, closeDispatch, labels, appName }")()

assert.equal(M.windowName("  My\n doc ", "app"), "My doc")
assert.equal(M.windowName("", "firefox"), "firefox")
assert.equal(M.windowName("x".repeat(200), "").length, 80)
assert.equal(M.windowName('<img src="https://example.invalid/t">', ""), '<img src="https://example.invalid/t">')
assert.equal(M.normalizedAddress("55d1c0a0"), "0x55d1c0a0")
assert.equal(M.normalizedAddress("0xABC"), "0xABC")
assert.equal(M.normalizedAddress('0x1" }) hl.exec_cmd("rm'), "")
assert.equal(M.closeDispatch(""), "")
assert.equal(M.closeDispatch("abc"), 'hl.dsp.window.close({ window = "address:0xabc" })')
assert.deepEqual(M.labels("notes.md - Typora", "Typora", "typora"), { app: "Typora", title: "notes.md - Typora" })
assert.deepEqual(M.labels("Typora", "Typora", "typora"), { app: "Typora", title: "" })
assert.deepEqual(M.labels("Some page", "", ""), { app: "Some page", title: "" })
assert.deepEqual(M.labels("Doc", "", "org.foo.Bar"), { app: "Bar", title: "Doc" })
assert.deepEqual(M.labels("claude", "", "org.omarchy.agent"), { app: "Agent", title: "claude" })
assert.equal(M.appName("Alacritty"), "Alacritty")
assert.equal(M.appName("closeguard-test"), "Closeguard test")
assert.equal(M.appName(""), "")
console.log("ok")
