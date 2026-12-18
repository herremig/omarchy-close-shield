import Quickshell
import Quickshell.Io
import QtQuick
import "Model.js" as Model

// The apps whose windows close without asking, kept in
// $XDG_STATE_HOME/omarchy/close-shield/skipped-apps.json. The close card and
// the bar widget each hold one of these; the file is watched, so a change made
// in one shows in the other.
Item {
  id: root

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string directory: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/omarchy/close-shield"
  readonly property string path: root.directory + "/skipped-apps.json"

  // Window classes (Wayland app ids), in the order they were added.
  property var apps: []
  // Whether the file has been read (or found missing) at least once.
  property bool ready: false

  // The overlay is loaded on demand and asked at once, often before the file
  // has been read; wait for that read rather than answer from an empty list.
  function has(appId) {
    if (!root.ready) file.waitForJob()
    return Model.isSkipped(root.apps, appId)
  }

  function add(appId) {
    root.save(Model.withSkipped(root.apps, appId))
  }

  function remove(appId) {
    root.save(Model.withoutSkipped(root.apps, appId))
  }

  // The close card unloads as soon as it is answered, which would cut short a
  // write of its own, so a detached shell writes the file (made fresh, then
  // moved into place). The folder and the list are arguments, never part of
  // the script.
  function save(list) {
    root.apps = list
    Quickshell.execDetached([
      "sh", "-c",
      'mkdir -p -- "$1" && tmp=$(mktemp "$1/.skipped-apps.XXXXXX") && printf "%s\\n" "$2" > "$tmp" && mv -f -- "$tmp" "$1/skipped-apps.json"',
      "close-shield", root.directory, JSON.stringify(list, null, 2)
    ])
  }

  FileView {
    id: file
    path: root.path
    watchChanges: true
    printErrors: false
    onLoaded: { root.apps = Model.parseSkipList(text()); root.ready = true }
    onLoadFailed: { root.apps = []; root.ready = true }
    onFileChanged: reload()
  }
}
