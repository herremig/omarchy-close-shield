// node tests/model.test.mjs
import { readFileSync } from "node:fs"
import assert from "node:assert/strict"
const src = readFileSync(new URL("../Model.js", import.meta.url), "utf8").replace(".pragma library", "")
const M = new Function(src + "; return { windowName, normalizedAddress, closeDispatch, labels, appName, summonKey, parseSkipList, isSkipped, withSkipped, withoutSkipped, focusMonitorDispatch, commandName, parseProcesses, runningCommands, closeImpact }")()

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
assert.equal(M.summonKey('{"key":"Q"}'), "Q")
assert.equal(M.summonKey('{"key":"q"}'), "Q")
assert.equal(M.summonKey("{}"), "W")
assert.equal(M.summonKey(""), "W")
assert.equal(M.summonKey("not json"), "W")
assert.equal(M.summonKey('{"key":"Q; rm"}'), "W")
assert.equal(M.summonKey({ key: "Q" }), "Q")

// Skipped apps
assert.deepEqual(M.parseSkipList('["firefox","firefox"," kitty ",3,"",null]'), ["firefox", "kitty", "3"])
assert.deepEqual(M.parseSkipList("not json"), [])
assert.deepEqual(M.parseSkipList('{"a":1}'), [])
assert.deepEqual(M.parseSkipList(JSON.stringify(Array.from({ length: 300 }, (_, i) => "app" + i))).length, 200)
assert.deepEqual(M.parseSkipList('["x\\u0000y","' + "a".repeat(201) + '"]'), [])
assert.equal(M.isSkipped(["kitty"], "kitty"), true)
assert.equal(M.isSkipped(["kitty"], "Kitty"), false)
assert.equal(M.isSkipped(["kitty"], ""), false)
assert.deepEqual(M.withSkipped(["a"], "b"), ["a", "b"])
assert.deepEqual(M.withSkipped(["a"], "a"), ["a"])
assert.deepEqual(M.withSkipped(["a"], ""), ["a"])
assert.deepEqual(M.withoutSkipped(["a", "b"], "a"), ["b"])
assert.deepEqual(M.withoutSkipped(["a"], "zzz"), ["a"])

// Monitor focus
assert.equal(M.focusMonitorDispatch("DP-1"), 'hl.dsp.focus({ monitor = "DP-1" })')
assert.equal(M.focusMonitorDispatch('DP-1" }) hl.exec_cmd("x'), "")
assert.equal(M.focusMonitorDispatch(""), "")

// What else would close
assert.equal(M.commandName("./target/release/kitchen-dashboard --live"), "kitchen-dashboard")
assert.equal(M.commandName("/usr/bin/node /usr/bin/npm run dev"), "npm")
assert.equal(M.commandName("python3.12 -u serve.py"), "serve.py")
assert.equal(M.commandName("-bash"), "bash")
assert.equal(M.commandName("x".repeat(50)).length, 32)
const ps = `
  100     1 ghostty
  101   100 /bin/bash
  102   101 nvim notes.md
  103   102 rust-analyzer
  104   101 tmux attach
  200     1 ghostty -e claude
  201   200 claude
  202   201 bash -c ls
  300     1 /opt/google/chrome/chrome
  301   300 cat
  400     1 ghostty
  401   400 -zsh
`
const table = M.parseProcesses(ps)
assert.deepEqual(M.runningCommands(table, 100), ["nvim"])
assert.deepEqual(M.runningCommands(table, 200), ["claude"])
assert.deepEqual(M.runningCommands(table, 300), [])
assert.deepEqual(M.runningCommands(table, 400), [])
assert.deepEqual(M.runningCommands(table, 999), [])
const clients = JSON.stringify([
  { address: "0xa", pid: 100 }, { address: "0xb", pid: 300 }, { address: "0xc", pid: 300 }, { address: "0xd", pid: 300 }
])
assert.deepEqual(M.closeImpact(clients, ps, "0xa"), { otherWindows: 0, commands: ["nvim"], moreCommands: 0 })
assert.deepEqual(M.closeImpact(clients, ps, "b"), { otherWindows: 2, commands: [], moreCommands: 0 })
assert.deepEqual(M.closeImpact(clients, ps, "0xff"), { otherWindows: 0, commands: [], moreCommands: 0 })
assert.deepEqual(M.closeImpact("garbage", ps, "0xa"), { otherWindows: 0, commands: [], moreCommands: 0 })
const busy = "  1 0 ghostty\n  2 1 bash\n" + ["a", "b", "c", "d", "e", "f"].map((n, i) => `  ${10 + i} 2 ${n}`).join("\n")
assert.deepEqual(M.closeImpact(JSON.stringify([{ address: "0x1", pid: 1 }]), busy, "0x1"), { otherWindows: 0, commands: ["a", "b", "c", "d"], moreCommands: 2 })
console.log("ok")
