// Notes plugin: quick notes under the bar's note icon (click it, SUPER+SHIFT+S, or
// `qs ipc call notes toggle` / `open <n>`). After Tot on macOS: a row of colored
// dots, one note each, in the `dir` setting (default <Documents>/Notes/1.md .. N.md,
// N = `count`). Type right away. It saves a moment after you stop.
// Ctrl+1..9 or a dot switches notes, Esc or a click outside closes. Files edited
// elsewhere are picked up when they change.
// View (or Ctrl+E) shows the note as Markdown, rendered from the editor's text
// through NoteMarkdown.js (raw HTML escaped, links checked). The file itself is
// only ever written as typed. In the view, images alone on a line show (local
// ones, https:// with `remote_images`) and task boxes toggle on a click.
// Ctrl+V (SUPER+V) with an image in the clipboard saves it to <note folder>/img/ and links it.
// Edit opens the note's file in apps.editor ($EDITOR when empty) in the terminal.
// Full (or F11) spreads the panel over the screen. Full and View stay that way
// next time.

import Quickshell
import Quickshell.Io
import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs
import qs.ui
import "NoteMarkdown.js" as Md

Scope {
  id: root

  // Set by PluginHost.
  property var settings: ({})
  property string pluginDir: ""

  property bool open: false
  property real panelX: 0
  readonly property int count: Math.max(1, Math.min(9, Math.round(Number(settings.count) || 7)))
  // "" until the Documents folder is known: nothing is read or written then.
  readonly property string dir: {
    const own = String(settings.dir ?? "").trim();
    const documents = Settings.get("documents_dir", "");
    const path = own !== "" ? own.replace(/^~(?=\/|$)/, Quickshell.env("HOME")) : documents !== "" ? documents + "/Notes" : "";
    return path.replace(/\/+$/, "");
  }
  readonly property int panelWidth: Number(settings.width) || 440
  readonly property int panelHeight: Number(settings.height) || 340
  readonly property bool remoteImages: settings.remote_images === true

  // For a plugin group (Plugins.qml).
  readonly property string title: "Notes"
  readonly property string icon: "󰠮"

  // In the app launcher.
  readonly property var launcherItems: [
    { id: "notes", text: "Notes", detail: "Quick notes", icon: root.icon, bind: "Quick notes", keywords: "scratchpad tot memo text", run: () => root.open = true },
  ]

  // `qs ipc call notes toggle` (SUPER+SHIFT+S), `... open 3` (opens note 3).
  IpcHandler {
    target: "notes"
    function toggle(): void { root.open = !root.open }
    function open(n: int): void { root.show(n - 1) }
  }

  // Note texts by index, as last loaded or typed.
  property var contents: []
  // Notes typed into but not on disk yet.
  property var dirty: ({})
  // Notes whose last write failed (shown, tried again on the next save).
  property var failed: ({})
  // The note asked for. With fewer notes than that (`count` lowered)
  // the last one shows.
  property int wanted: 0
  readonly property int current: Math.max(0, Math.min(count - 1, wanted))
  // Over the whole screen instead of a card under the bar.
  property bool full: false
  // The rendered view instead of the editor. Edit by default: the panel is for
  // typing right away.
  property bool view: false

  readonly property var palette: [Theme.red, Theme.orange, Theme.yellow, Theme.green, Theme.cyan, Theme.blue, Theme.magenta]
  function dotColor(i) { return palette[i % palette.length]; }

  function path(i) { return root.dir + "/" + (i + 1) + ".md"; }
  function textOf(i) { return root.contents[i] ?? ""; }
  function setContent(i, text) {
    const c = root.contents.slice();
    c[i] = text;
    root.contents = c;
  }
  function mark(name, i, on) {
    if (!!root[name][i] === on) return;
    const next = Object.assign({}, root[name]);
    if (on) next[i] = true;
    else delete next[i];
    root[name] = next;
  }
  // A note changed here (typed, a task box, a pasted image): written soon.
  function edited(i, text) {
    if (text === root.textOf(i)) return;
    root.mark("dirty", i, true);
    root.setContent(i, text);
    saveTimer.restart();
  }

  // Where the dot row and the last note are remembered.
  FileView {
    id: stateFile
    path: Util.state("quickshell-notes.json")
    printErrors: false
    onLoaded: {
      try {
        const saved = JSON.parse(text());
        root.wanted = saved.current | 0;
        root.full = saved.full === true;
        root.view = saved.view === true;
      } catch (e) {}
    }
  }

  function show(i) {
    if (i < 0 || i >= count) return;
    saveNow();
    wanted = i;
    remember();
    open = true;
  }
  function remember() {
    stateFile.setText(JSON.stringify({ current: current, full: full, view: view }) + "\n");
  }
  function toggleFull() {
    full = !full;
    remember();
  }
  function toggleView() {
    view = !view;
    remember();
  }

  // A link clicked in the view: a task box, or a URL NoteMarkdown.js resolved
  // and Util.validUrl agrees with. xdg-open takes no "--", so it gets one argv
  // entry that starts with a scheme and can't pass for an option.
  function openLink(link) {
    const target = Md.linkTarget(link, root.dir);
    if (!target) return;
    if (target.task !== undefined) {
      const text = Md.toggleTask(root.textOf(root.current), target.task);
      if (text !== null) root.edited(root.current, text);
      return;
    }
    const url = target.url;
    if (!Util.validUrl(url, ["http", "https", "file"]) && !/^mailto:[^\s-]/.test(url)) return;
    Quickshell.execDetached(["uwsm-app", "--", "xdg-open", url]);
    root.open = false;
  }

  // The folder has to exist before the first write.
  Process {
    id: mkdir
    command: ["mkdir", "-p", "--", root.dir]
    running: root.dir !== ""
  }

  // Always all nine: a note past a lowered `count` may still have
  // something to write.
  Instantiator {
    id: files
    model: root.dir !== "" ? 9 : 0

    delegate: FileView {
      id: file
      required property int index
      // The text of the last write.
      property string written: ""
      path: root.path(index)
      watchChanges: true
      printErrors: false
      onFileChanged: reload()
      onLoaded: {
        // Keep what's being typed over what's on disk.
        if (root.dirty[index]) return;
        if (text() !== root.textOf(index)) root.setContent(index, text());
      }
      // No file (yet, or deleted): an empty note.
      onLoadFailed: if (!root.dirty[index] && root.textOf(index) !== "") root.setContent(index, "")
      // Typed in meanwhile: still dirty, the timer saves that.
      onSaved: {
        root.mark("failed", index, false);
        if (root.textOf(index) === written) root.mark("dirty", index, false);
      }
      onSaveFailed: {
        root.mark("failed", index, true);
        root.mark("dirty", index, true);
      }
      function save(text) {
        written = text;
        // A write of the text it already has does nothing and reports nothing.
        // After a failure it has the text, but the disk doesn't.
        if (root.failed[index]) setText(text + "\n");
        else if (text === file.text()) root.mark("dirty", index, false);
        setText(text);
      }
    }
  }

  function saveNow() {
    for (const key of Object.keys(root.dirty)) {
      const i = +key;
      const f = files.objectAt(i);
      if (f && root.dir !== "") f.save(root.textOf(i));
    }
  }

  // The note's file in the editor, in a terminal: argv, not a shell line.
  function edit() {
    saveNow();
    const editor = (Settings.get("editor", "") || Quickshell.env("EDITOR") || "vi").trim().split(/\s+/);
    Quickshell.execDetached(["uwsm-app", "--", Settings.get("terminal", "ghostty"), "-e"].concat(editor, [path(current)]));
    root.open = false;
  }

  Timer {
    id: saveTimer
    interval: 700
    onTriggered: root.saveNow()
  }

  onOpenChanged: if (!open) saveNow()
  // Turned off with something typed a moment ago.
  Component.onDestruction: saveNow()

  PopupPanel {
    id: panel
    open: root.open
    namespace: "notes-panel"
    anchorX: root.panelX
    // Full: the screen under the bar, more than other panels get.
    maxHeight: Infinity
    borderColor: root.dotColor(root.current)
    onCloseRequested: root.open = false
    onShown: item => item.load()
    // The view has no field of its own: its keys come here.
    onKeyPressed: event => item?.handleKey(event)
    // SUPER+V in the editor: the same paste as Ctrl+V (an image too).
    pasteHandler: field => item?.pasteInto(field) ?? false

    Item {
      id: content
      readonly property var win: QsWindow.window
      // Full: over the screen under the bar (8 px from its edges).
      implicitWidth: root.full ? (win?.width ?? 0) - 16 - 24 : root.panelWidth - 24
      implicitHeight: root.full ? (win?.height ?? 0) - Theme.barHeight - 14 - 24 : root.panelHeight - 24

      readonly property int fontSize: root.full ? 15 : 13
      // The view, rendered from the note's text only while it's on screen.
      readonly property var segments: root.open && root.view
          ? Md.render(root.textOf(root.current), {
            dir: root.dir, remoteImages: root.remoteImages,
            colors: { link: String(Theme.accent), box: String(Theme.fgDark), boxDone: String(Theme.green) }
          }) : []
      // Images are decoded at the width they're shown at, in device pixels.
      readonly property int decodeWidth: Math.round(viewer.width * (Screen.devicePixelRatio || 1))

      function load() {
        editor.text = root.textOf(root.current);
        editor.cursorPosition = editor.length;
        focusMode();
      }
      function focusMode() {
        if (root.view) {
          viewer.contentY = 0;
          panel.focusKeys();
        } else {
          editor.forceActiveFocus();
        }
      }

      // Keys for both modes (the editor's, or the panel's in the view).
      function handleKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Escape) {
          root.open = false;
        } else if (event.key === Qt.Key_F11) {
          root.toggleFull();
        } else if (ctrl && event.key === Qt.Key_E) {
          root.toggleView();
        } else if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
          root.show(event.key - Qt.Key_1);
        } else if (!root.view && ctrl && !(event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_V) {
          paste();
        } else if (root.view && scroll(event.key)) {
          // scrolled
        } else {
          return;
        }
        event.accepted = true;
      }
      function scroll(key) {
        const page = viewer.height - 40;
        const by = { [Qt.Key_Up]: -40, [Qt.Key_Down]: 40, [Qt.Key_PageUp]: -page, [Qt.Key_PageDown]: page,
                     [Qt.Key_Home]: -viewer.contentHeight, [Qt.Key_End]: viewer.contentHeight }[key];
        if (by === undefined) return false;
        viewer.contentY = Math.max(0, Math.min(viewer.contentHeight - viewer.height, viewer.contentY + by));
        return true;
      }

      // Ctrl+V: an image (and no text, so text copied from an office app that
      // also offers a picture of it pastes as text) goes to <note folder>/img/
      // and gets a line of its own. Anything else pastes as before.
      readonly property var imageTypes: ({ "image/png": "png", "image/jpeg": "jpg", "image/webp": "webp", "image/gif": "gif", "image/avif": "avif" })
      property int pasteNote: -1
      property int pastePos: 0
      function pasteInto(field) {
        if (root.view || field !== editor) return false;
        paste();
        return true;
      }
      function paste() {
        pasteNote = root.current;
        pastePos = editor.cursorPosition;
        pasteTypes.run(["wl-paste", "--list-types"]);
      }
      Command {
        id: pasteTypes
        onDone: (out, err, code) => {
          if (content.pasteNote !== root.current || root.view) return;
          const types = out.split("\n").map(t => t.trim());
          const image = Object.keys(content.imageTypes).find(t => types.includes(t));
          if (code !== 0 || !image || types.some(t => t.startsWith("text/plain"))) {
            editor.paste();
            return;
          }
          // Paths as $1.. for the shell, never in the script. A name taken
          // (two pastes in a second) gets -1, -2, ...
          saveImage.run(["sh", "-c",
            'mkdir -p -- "$1" && f="$1/$2.$3" && n=1 && while [ -e "$f" ]; do f="$1/$2-$n.$3"; n=$((n+1)); done && '
            + 'wl-paste --type "$4" > "$f" && [ -s "$f" ] && printf "%s" "${f##*/}" || { rm -f -- "$f"; exit 1; }',
            "sh", root.dir + "/img", Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss"), content.imageTypes[image], image]);
        }
      }
      Command {
        id: saveImage
        onDone: (out, err, code) => {
          if (code !== 0 || !/^[0-9]{8}-[0-9]{6}(-[0-9]+)?\.[a-z]+$/.test(out)) {
            console.warn("notes: couldn't save the pasted image:", err.trim());
            return;
          }
          if (content.pasteNote !== root.current) return;
          const text = editor.text;
          const pos = Math.min(content.pastePos, text.length);
          const line = (pos > 0 && text[pos - 1] !== "\n" ? "\n" : "") + "![](img/" + out + ")"
              + (pos < text.length && text[pos] !== "\n" ? "\n" : "");
          editor.insert(pos, line);
          editor.cursorPosition = pos + line.length;
          root.edited(root.current, editor.text);
        }
      }

      Connections {
        target: root
        function onCurrentChanged() { if (content.win?.visible) content.load(); }
        function onViewChanged() { if (content.win?.visible) content.focusMode(); }
        // A change on disk, or from the view, to the note on screen (not while
        // typing in it).
        function onContentsChanged() {
          const typing = editor.activeFocus && root.dirty[root.current];
          if (content.win?.visible && !typing && editor.text !== root.textOf(root.current)) {
            const pos = editor.cursorPosition;
            editor.text = root.textOf(root.current);
            editor.cursorPosition = Math.min(pos, editor.length);
          }
        }
      }

      ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // One dot per note: bright when it has text, a ring around the open one.
        RowLayout {
          Layout.alignment: Qt.AlignHCenter
          spacing: 6

          Repeater {
            model: root.count

            Rectangle {
              id: dot
              required property int index
              readonly property bool filled: root.textOf(index).trim() !== ""
              implicitWidth: 22
              implicitHeight: 22
              radius: 11
              color: "transparent"
              border.width: index === root.current ? 2 : 0
              border.color: root.dotColor(index)

              Rectangle {
                anchors.centerIn: parent
                width: 12
                height: 12
                radius: 6
                color: root.dotColor(dot.index)
                opacity: dot.filled || dot.index === root.current ? 1 : 0.3
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.show(dot.index)
              }
            }
          }
        }

        // Editor and view share the place: a column of readable width in the
        // middle on a full screen.
        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true
          Layout.maximumWidth: root.full ? 960 : -1
          Layout.alignment: Qt.AlignHCenter

          ScrollView {
            anchors.fill: parent
            visible: !root.view
            clip: true

            TextArea {
              id: editor
              textFormat: TextEdit.PlainText
              wrapMode: TextEdit.Wrap
              color: Theme.fg
              selectionColor: Theme.selection
              selectedTextColor: Theme.fgBright
              placeholderText: "Note " + (root.current + 1)
              placeholderTextColor: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: content.fontSize
              background: null
              padding: 2

              onTextChanged: if (activeFocus) root.edited(root.current, text)
              Keys.onPressed: event => content.handleKey(event)
            }
          }

          Flickable {
            id: viewer
            anchors.fill: parent
            visible: root.view
            clip: true
            contentHeight: column.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}

            Column {
              id: column
              width: viewer.width
              spacing: 8

              Text {
                visible: root.textOf(root.current).trim() === ""
                textFormat: Text.PlainText
                text: "Note " + (root.current + 1) + " is empty. Ctrl+E to write."
                color: Theme.fgDark
                font.family: Theme.font
                font.pixelSize: content.fontSize
              }

              // New delegates on every change: a Markdown Text given new text
              // loses its paragraph spacing.
              Repeater {
                model: content.segments

                Loader {
                  required property var modelData
                  readonly property var segment: modelData
                  width: column.width
                  sourceComponent: segment.kind === "image" ? imageSegment
                      : segment.kind === "code" ? codeSegment : markdownSegment
                }
              }
            }
          }
        }

        // Words, characters, view, full, edit, copy all.
        RowLayout {
          Layout.fillWidth: true

          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            readonly property string t: root.textOf(root.current)
            text: root.failed[root.current] ? `Couldn't save ${root.path(root.current)}`
                : `${t.trim() === "" ? 0 : t.trim().split(/\s+/).length} words · ${t.length} chars`
            color: root.failed[root.current] ? Theme.red : Theme.fgDark
            elide: Text.ElideMiddle
            font.family: Theme.font
            font.pixelSize: 11
          }
          TextAction {
            Layout.rightMargin: 10
            text: root.view ? "󰷈 Write" : "󰈈 View"
            onClicked: root.toggleView()
          }
          TextAction {
            Layout.rightMargin: 10
            text: root.full ? "󰊔 Small" : "󰊓 Full"
            onClicked: {
              root.toggleFull();
              content.focusMode();
            }
          }
          TextAction {
            Layout.rightMargin: 10
            text: "󰏫 Edit"
            onClicked: root.edit()
          }
          TextAction {
            text: copied.running ? "Copied" : "󰆏 Copy"
            onClicked: {
              const pos = editor.cursorPosition;
              editor.selectAll();
              editor.copy();
              editor.deselect();
              editor.cursorPosition = pos;
              content.focusMode();
              copied.restart();
            }
            Timer { id: copied; interval: 1200 }
          }
        }
      }

      // Markdown, as NoteMarkdown.render() made it safe: the one Text that isn't
      // PlainText. Links go through root.openLink().
      Component {
        id: markdownSegment
        Text {
          text: parent?.segment.text ?? ""
          textFormat: Text.MarkdownText
          wrapMode: Text.Wrap
          color: Theme.fg
          // Link colors come from render() as inline styles: the Markdown
          // importer reads no item's palette or linkColor.
          font.family: Theme.font
          font.pixelSize: content.fontSize
          onLinkActivated: link => root.openLink(link)
          HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
        }
      }

      Component {
        id: codeSegment
        Rectangle {
          implicitHeight: code.implicitHeight + 12
          color: Theme.bgLight
          radius: 4
          Text {
            id: code
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            text: parent.parent?.segment.text ?? ""
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: content.fontSize - 1
          }
        }
      }

      // An image alone on its line, decoded at the width shown, at most the
      // view's height. No fillMode: with PreserveAspectFit Qt also scales a small
      // image up while decoding, without it only down. Only a width is asked
      // for, so the decoded image keeps its aspect ratio, and so does the item.
      // One that doesn't load shows as its alt text or path.
      Component {
        id: imageSegment
        Column {
          id: shown
          readonly property var segment: parent?.segment ?? ({})
          readonly property bool failed: image.status === Image.Error
          spacing: 2

          Image {
            id: image
            source: content.decodeWidth > 0 ? shown.segment.source : ""
            asynchronous: true
            sourceSize.width: content.decodeWidth
            visible: !shown.failed
            width: implicitHeight > 0 ? Math.min(shown.width, implicitWidth, viewer.height * implicitWidth / implicitHeight) : 0
            height: implicitWidth > 0 ? width * implicitHeight / implicitWidth : 0

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openLink(shown.segment.link)
            }
          }
          Text {
            visible: shown.failed || shown.segment.alt !== ""
            width: shown.width
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: shown.failed ? "󰋩 " + (shown.segment.alt || shown.segment.source) : shown.segment.alt
            color: shown.failed ? Theme.accent : Theme.fgDark
            font.family: Theme.font
            font.pixelSize: shown.failed ? content.fontSize : 11
            MouseArea {
              anchors.fill: parent
              enabled: shown.failed
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openLink(shown.segment.link)
            }
          }
        }
      }
    }
  }
}
