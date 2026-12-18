.pragma library

// Longest window name shown in the question before it is cut short.
var maxNameLength = 80

// The name the question uses for a window: its title, else its app id.
// Whitespace is collapsed so a title with newlines stays on one line.
function windowName(title, appId) {
  var name = String(title || "").replace(/\s+/g, " ").trim()
  if (!name) name = String(appId || "").trim()
  if (name.length > maxNameLength) name = name.slice(0, maxNameLength - 1).trim() + "…"
  return name
}

// Hyprland's address in the form its dispatchers take, or "" if it is not one.
function normalizedAddress(address) {
  var value = String(address || "").trim()
  if (value && value.indexOf("0x") !== 0) value = "0x" + value
  return /^0x[0-9a-f]+$/i.test(value) ? value : ""
}

// The Hyprland (Lua) dispatch that closes exactly that window.
function closeDispatch(address) {
  var value = normalizedAddress(address)
  if (!value) return ""
  return "hl.dsp.window.close({ window = \"address:" + value + "\" })"
}
