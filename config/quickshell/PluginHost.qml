// Creates the Main.qml of every enabled plugin (once), keeps its `settings` in
// sync, and destroys plugins that are removed from the list. Load errors go to
// the shell log (`qs log`) instead of taking the shell down.
//
// A plugin's Main.qml gets two properties set: `settings` (from hypr/settings.lua)
// and `pluginDir` (its directory). Inside a plugin, `import qs` gives the shell's
// singletons (Theme, Settings, Panels) and `import qs.ui` the shared UI pieces.

import Quickshell
import QtQuick

Scope {
  id: host

  property var created: ({}) // dir -> { id, object }

  function sync() {
    const wanted = {};
    for (const p of Plugins.list) if (p.main) wanted[p.dir] = p;

    // Plugins no longer listed. Before creating the new ones: a plugin whose
    // path changed keeps its id, and unregistering it later would drop the new one.
    for (const dir of Object.keys(host.created)) {
      if (wanted[dir]) continue;
      const entry = host.created[dir];
      Plugins.register(entry.id, null);
      entry.object.destroy();
      const next = Object.assign({}, host.created);
      delete next[dir];
      host.created = next;
    }

    for (const p of Plugins.list) {
      if (!p.main) continue;

      const existing = host.created[p.dir];
      if (existing) {
        existing.object.settings = p.settings || {};
        continue;
      }

      const component = Qt.createComponent(Util.fileUrl(p.dir + "/Main.qml"));
      if (component.status !== Component.Ready) {
        console.warn(`plugin ${p.id}: ${component.errorString()}`);
        continue;
      }
      const object = component.createObject(host, { settings: p.settings || {}, pluginDir: p.dir });
      if (!object) {
        console.warn(`plugin ${p.id}: couldn't create Main.qml`);
        continue;
      }
      const next = Object.assign({}, host.created);
      next[p.dir] = { id: p.id, object: object };
      host.created = next;
      Plugins.register(p.id, object);
      // For a group's bar icon: which panel to open.
      const id = p.id;
      if (object.openChanged) object.openChanged.connect(() => { if (object.open) Plugins.opened(id); });
    }
  }

  Connections {
    target: Plugins
    function onListChanged() { host.sync(); }
  }

  Component.onCompleted: sync()
}
