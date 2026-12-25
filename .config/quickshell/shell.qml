import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Widgets

ShellRoot {
  id: shellRoot

  // User manual visibility override (controlled only via keybind SUPER + M)
  property bool userVisible: false
  // Temporary notepad visibility (controlled via keybind SUPER + T)
  property bool notepadVisible: false

  // IPC handler so Hyprland (SUPER + M) can toggle the widget
  IpcHandler {
    target: "musicWidget"

    function toggle(): void {
      shellRoot.userVisible = !shellRoot.userVisible
    }

    function show(): void {
      shellRoot.userVisible = true
    }

    function hide(): void {
      shellRoot.userVisible = false
    }
  }

  // IPC handler so Hyprland (SUPER + T) can toggle the temporary notepad
  IpcHandler {
    target: "notepadWidget"

    function toggle(): void {
      shellRoot.notepadVisible = !shellRoot.notepadVisible
    }

    function show(): void {
      shellRoot.notepadVisible = true
    }

    function hide(): void {
      shellRoot.notepadVisible = false
    }
  }

  // ==========================================
  // BACKGROUND CAVA AUDIO VISUALIZER
  // ==========================================
  PanelWindow {
    id: cavaWindow
    WlrLayershell.layer: WlrLayer.Background
    aboveWindows: false
    exclusionMode: ExclusionMode.Ignore
    anchors {
      top: true; bottom: true; left: true; right: true
    }
    color: "transparent"

    property int barCount: 128
    property int barWidth: 5
    property int barSpacing: 5
    property var bars: new Array(barCount).fill(0)

    property real maxHeightFraction: 0.15
    property real barOpacity: 0.2

    readonly property real totalWidth: barCount * barWidth + (barCount - 1) * barSpacing
    readonly property real startX: (cavaWindow.width - totalWidth) / 2

    Process {
      id: cavaProc
      command: ["cava", "-p", "/home/melontree/.config/cava/config"]
      running: true

      stdout: SplitParser {
        splitMarker: "\n"
        onRead: (line) => {
          if (line.length === 0) return
          let vals = line.split(";").filter(v => v.length > 0).map(v => parseInt(v))
          if (vals.length === 0) return

          let next = cavaWindow.bars.slice()
          for (let i = 0; i < cavaWindow.barCount; i++) {
            next[i] = i < vals.length ? vals[i] : next[i]
          }
          cavaWindow.bars = next
        }
      }
    }

    Item {
      anchors.fill: parent

      Repeater {
        model: cavaWindow.barCount
        Rectangle {
          width: cavaWindow.barWidth
          height: (((index < cavaWindow.bars.length) ? cavaWindow.bars[index] : 0) / 100) * cavaWindow.height * cavaWindow.maxHeightFraction
          x: cavaWindow.startX + index * (cavaWindow.barWidth + cavaWindow.barSpacing)
          y: cavaWindow.height - height
          color: "#F4EEE5" // Ivory 400
          opacity: cavaWindow.barOpacity

          Behavior on height {
            NumberAnimation { duration: 80; easing.type: Easing.OutQuad }
          }
        }
      }
    }
  }

  // ==========================================
  // FLOATING MUSIC PLAYER WIDGET (ASHEN REVERIE)
  // ==========================================
  PanelWindow {
    id: musicWindow

    // Full screen overlay so card movement is completely internal and 144Hz butter-smooth!
    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }
    color: "transparent"

    // Only the card area receives mouse clicks; everything else passes through 100%
    mask: Region {
      item: cardWrapper
    }

    // WlrLayer.Top overlays tiled windows, but stays underneath fullscreen windows!
    WlrLayershell.layer: WlrLayer.Top
    exclusionMode: ExclusionMode.Ignore

    // Active MPRIS Player (prioritize playing, fallback to first available)
    readonly property var activePlayer: {
      let players = Mpris.players.values
      if (!players || players.length === 0) return null
      let playing = players.find(p => p.playbackState === MprisPlaybackState.Playing)
      return playing ? playing : players[0]
    }

    // Purely toggled via keybind (SUPER + M)
    visible: shellRoot.userVisible && activePlayer !== null

    // Draggable and Resizable Card Item
    Item {
      id: cardWrapper
      x: 24
      y: musicWindow.height - height - 24
      width: 380
      height: 140

      // Main Glassmorphic Card Container
      Rectangle {
        id: card
        anchors.fill: parent
        radius: 12
        // Ashen Reverie Charcoal 200 with 75% opacity
        color: "#BF292724"
        // Subtle Ivory glass border
        border.color: "#28C8BFB5"
        border.width: 1

        // Smooth Internal Dragging Handler using Qt's native Drag subsystem
        MouseArea {
          id: dragArea
          anchors.fill: parent
          drag.target: cardWrapper
          drag.axis: Drag.XAndYAxis
          drag.minimumX: 10
          drag.maximumX: musicWindow.width - cardWrapper.width - 10
          drag.minimumY: 10
          drag.maximumY: musicWindow.height - cardWrapper.height - 10
        }

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 14
          spacing: 12

          // Top Row: Album Art + Song Info + Playback Controls
          RowLayout {
            Layout.fillWidth: true
            spacing: 14

            // --- Album Art ---
            Rectangle {
              Layout.preferredWidth: 64
              Layout.preferredHeight: 64
              radius: 8
              clip: true
              color: "#1B1A18" // Charcoal 100 fallback
              border.color: "#3B3731"
              border.width: 1

              Image {
                id: coverArt
                anchors.fill: parent
                source: musicWindow.activePlayer ? (musicWindow.activePlayer.trackArtUrl || "") : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
              }

              Text {
                anchors.centerIn: parent
                text: "♪"
                font.pixelSize: 26
                font.family: "JetBrains Mono Nerd Font"
                color: "#62878A" // Steel Blue 300
                visible: !coverArt.visible
              }
            }

            // --- Track Details & Controls ---
            ColumnLayout {
              Layout.fillWidth: true
              spacing: 5

              // Track Title
              Text {
                Layout.fillWidth: true
                text: musicWindow.activePlayer ? (musicWindow.activePlayer.trackTitle || "No Track") : ""
                color: "#F4EEE5" // Ivory 400
                font.family: "JetBrains Mono Nerd Font"
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
              }

              // Artist / Subtitle
              Text {
                Layout.fillWidth: true
                text: musicWindow.activePlayer ? (musicWindow.activePlayer.trackArtist || "YouTube Music") : ""
                color: "#A89C91" // Ivory 100
                font.family: "JetBrains Mono Nerd Font"
                font.pixelSize: 11
                elide: Text.ElideRight
              }

              // Playback Controls Row
              RowLayout {
                spacing: 10

                // Previous Button
                Rectangle {
                  width: 26
                  height: 24
                  radius: 6
                  color: prevMouse.containsMouse ? "#514B43" : "#3B3731"
                  border.color: "#28C8BFB5"
                  border.width: 1

                  Text {
                    anchors.centerIn: parent
                    text: "⏮"
                    font.pixelSize: 11
                    color: "#E0D8D0"
                  }

                  MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (musicWindow.activePlayer && musicWindow.activePlayer.canGoPrevious) {
                        musicWindow.activePlayer.previous()
                      }
                    }
                  }
                }

                // Play / Pause Toggle Button (Vermilion Accent)
                Rectangle {
                  width: 32
                  height: 24
                  radius: 6
                  color: playMouse.containsMouse ? "#E98570" : "#C85B4D"

                  Text {
                    anchors.centerIn: parent
                    text: (musicWindow.activePlayer && musicWindow.activePlayer.playbackState === MprisPlaybackState.Playing) ? "⏸" : "▶"
                    font.pixelSize: 12
                    color: "#F4EEE5"
                  }

                  MouseArea {
                    id: playMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (musicWindow.activePlayer) {
                        musicWindow.activePlayer.togglePlaying()
                      }
                    }
                  }
                }

                // Next Button
                Rectangle {
                  width: 26
                  height: 24
                  radius: 6
                  color: nextMouse.containsMouse ? "#514B43" : "#3B3731"
                  border.color: "#28C8BFB5"
                  border.width: 1

                  Text {
                    anchors.centerIn: parent
                    text: "⏭"
                    font.pixelSize: 11
                    color: "#E0D8D0"
                  }

                  MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (musicWindow.activePlayer && musicWindow.activePlayer.canGoNext) {
                        musicWindow.activePlayer.next()
                      }
                    }
                  }
                }
              }
            }
          }

          // Bottom Row: Volume Slider Feature
          RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
              text: {
                let v = musicWindow.activePlayer ? musicWindow.activePlayer.volume : 1.0
                if (v <= 0.01) return "󰝟"
                if (v < 0.5) return "󰕿"
                return "󰕾"
              }
              font.family: "JetBrains Mono Nerd Font"
              font.pixelSize: 13
              color: "#62878A" // Steel Blue 300
            }

            // Volume Track Container
            Item {
              id: volumeTrack
              Layout.fillWidth: true
              Layout.preferredHeight: 18

              // Center track line
              Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 6
                radius: 3
                color: "#3B3731" // Charcoal 300 track

                // Filled Active Portion
                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  radius: 3
                  width: parent.width * Math.min(1.0, Math.max(0.0, musicWindow.activePlayer ? musicWindow.activePlayer.volume : 1.0))
                  color: volMouse.containsMouse ? "#C85B4D" : "#7F9478" // Sage 300 / Vermilion hover
                }
              }

              // Interactive Volume Area with comfortable hit box
              MouseArea {
                id: volMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function updateVolume(mouse) {
                  if (musicWindow.activePlayer) {
                    let ratio = Math.max(0.0, Math.min(1.0, mouse.x / volumeTrack.width))
                    musicWindow.activePlayer.volume = ratio
                  }
                }

                onPressed: (mouse) => updateVolume(mouse)
                onPositionChanged: (mouse) => {
                  if (pressed) updateVolume(mouse)
                }
              }
            }

            // Volume Percent Label
            Text {
              text: {
                let v = musicWindow.activePlayer ? Math.round(musicWindow.activePlayer.volume * 100) : 100
                return v + "%"
              }
              font.family: "JetBrains Mono Nerd Font"
              font.pixelSize: 10
              color: "#A89C91" // Ivory 100
              Layout.preferredWidth: 32
              horizontalAlignment: Text.AlignRight
            }
          }
        }

        // --- Interactive Resizer Handle (Bottom-Right Corner) ---
        Rectangle {
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          width: 16
          height: 16
          color: "transparent"

          MouseArea {
            id: resizeHandle
            anchors.fill: parent
            cursorShape: Qt.SizeFDiagCursor

            property int startMouseX: 0
            property int startMouseY: 0
            property int startW: 0
            property int startH: 0

            onPressed: (mouse) => {
              startMouseX = mouse.x
              startMouseY = mouse.y
              startW = cardWrapper.width
              startH = cardWrapper.height
            }

            onPositionChanged: (mouse) => {
              if (pressed) {
                cardWrapper.width = Math.max(320, startW + (mouse.x - startMouseX))
                cardWrapper.height = Math.max(130, startH + (mouse.y - startMouseY))
              }
            }
          }
        }
      }
    }
  }

  // ==========================================
  // FLOATING TEMPORARY NOTEPAD (ASHEN REVERIE)
  // ==========================================
  PanelWindow {
    id: notepadWindow

    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }
    color: "transparent"

    mask: Region {
      item: notepadCardWrapper
    }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    visible: shellRoot.notepadVisible

    onVisibleChanged: {
      if (visible) {
        notepadInput.forceActiveFocus()
      }
    }

    Item {
      id: notepadCardWrapper
      width: 440
      height: 320
      x: Math.round((notepadWindow.width - width) / 2)
      y: Math.round((notepadWindow.height - height) / 2)

      property bool copiedFeedback: false
      property string imagePath: ""
      property int imageRevision: 0

      Timer {
        id: copiedTimer
        interval: 1200
        onTriggered: notepadCardWrapper.copiedFeedback = false
      }

      Process {
        id: pasteProc
        command: [
          "bash", "-c",
          "types=$(wl-paste --list-types 2>/dev/null); if echo \"$types\" | grep -q '^image/png'; then wl-paste --type image/png > /tmp/quickshell-temppad.png && echo IMAGE; elif echo \"$types\" | grep -q '^image/'; then wl-paste > /tmp/quickshell-temppad.png && echo IMAGE; else echo TEXT; fi"
        ]
        stdout: SplitParser {
          onRead: (line) => {
            if (line.trim() === "IMAGE") {
              notepadCardWrapper.imageRevision += 1
              notepadCardWrapper.imagePath = "/tmp/quickshell-temppad.png"
            } else if (line.trim() === "TEXT") {
              notepadCardWrapper.imagePath = ""
              notepadInput.paste()
              notepadInput.forceActiveFocus()
            }
          }
        }
      }

      Process {
        id: copyImageProc
        command: ["bash", "-c", "wl-copy --type image/png < /tmp/quickshell-temppad.png"]
      }

      Rectangle {
        anchors.fill: parent
        color: "#E81B1A18" // Charcoal 100
        border.color: "#3B3731" // Charcoal 300
        border.width: 1
        radius: 0

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 12
          spacing: 8

          // Draggable Header Bar
          Item {
            Layout.fillWidth: true
            height: 26

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.SizeAllCursor
              drag.target: notepadCardWrapper
              drag.minimumX: 0
              drag.maximumX: notepadWindow.width - notepadCardWrapper.width
              drag.minimumY: 0
              drag.maximumY: notepadWindow.height - notepadCardWrapper.height
            }

            RowLayout {
              anchors.fill: parent
              spacing: 8

              Text {
                text: notepadCardWrapper.imagePath !== ""
                  ? (notepadImage.implicitWidth > 0 ? (notepadImage.implicitWidth + "x" + notepadImage.implicitHeight) : "IMAGE")
                  : (notepadInput.text.length + " chars")
                color: "#A89C91" // Ivory 100
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
              }

              Item { Layout.fillWidth: true }

              // Paste Button
              Rectangle {
                Layout.preferredWidth: pasteLabel.implicitWidth + 14
                Layout.preferredHeight: 22
                radius: 0
                color: pasteMouse.containsMouse ? "#3B3731" : "#292724"
                border.color: "#3B3731"
                border.width: 1

                Text {
                  id: pasteLabel
                  anchors.centerIn: parent
                  text: "Paste"
                  color: "#E0D8D0"
                  font.family: "JetBrainsMono Nerd Font"
                  font.pixelSize: 10
                }

                MouseArea {
                  id: pasteMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    pasteProc.running = true
                  }
                }
              }

              // Copy All Button
              Rectangle {
                Layout.preferredWidth: 58
                Layout.preferredHeight: 22
                radius: 0
                color: notepadCardWrapper.copiedFeedback ? "#3F6265" : (copyMouse.containsMouse ? "#3B3731" : "#292724")
                border.color: notepadCardWrapper.copiedFeedback ? "#62878A" : "#3B3731"
                border.width: 1

                Text {
                  id: copyLabel
                  anchors.centerIn: parent
                  text: notepadCardWrapper.copiedFeedback ? "Copied!" : "Copy"
                  color: "#F4EEE5"
                  font.family: "JetBrainsMono Nerd Font"
                  font.pixelSize: 10
                }

                MouseArea {
                  id: copyMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (notepadCardWrapper.imagePath !== "") {
                      copyImageProc.running = true
                    } else {
                      notepadInput.selectAll()
                      notepadInput.copy()
                      notepadInput.deselect()
                    }
                    notepadCardWrapper.copiedFeedback = true
                    copiedTimer.restart()
                    notepadInput.forceActiveFocus()
                  }
                }
              }

              // Clear Button
              Rectangle {
                Layout.preferredWidth: clearLabel.implicitWidth + 14
                Layout.preferredHeight: 22
                radius: 0
                color: clearMouse.containsMouse ? "#632B27" : "#292724"
                border.color: clearMouse.containsMouse ? "#9E433B" : "#3B3731"
                border.width: 1

                Text {
                  id: clearLabel
                  anchors.centerIn: parent
                  text: "Clear"
                  color: "#E0D8D0"
                  font.family: "JetBrainsMono Nerd Font"
                  font.pixelSize: 10
                }

                MouseArea {
                  id: clearMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    notepadInput.clear()
                    notepadCardWrapper.imagePath = ""
                    notepadInput.forceActiveFocus()
                  }
                }
              }

              // Close Button
              Rectangle {
                width: 22
                height: 22
                radius: 0
                color: closeMouse.containsMouse ? "#9E433B" : "transparent"

                Text {
                  anchors.centerIn: parent
                  text: "✕"
                  color: closeMouse.containsMouse ? "#F4EEE5" : "#A89C91"
                  font.family: "JetBrainsMono Nerd Font"
                  font.pixelSize: 11
                }

                MouseArea {
                  id: closeMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: shellRoot.notepadVisible = false
                }
              }
            }
          }

          // Text Editor Area
          Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#292724" // Charcoal 200
            border.color: notepadInput.activeFocus ? "#C85B4D" : "#3B3731"
            border.width: 1
            radius: 0
            clip: true

            Image {
              id: notepadImage
              anchors.fill: parent
              anchors.margins: 6
              fillMode: Image.PreserveAspectFit
              cache: false
              visible: notepadCardWrapper.imagePath !== ""
              source: notepadCardWrapper.imagePath !== ""
                ? ("file://" + notepadCardWrapper.imagePath + "?r=" + notepadCardWrapper.imageRevision)
                : ""
            }

            Flickable {
              id: notepadFlick
              anchors.fill: parent
              anchors.margins: 8
              contentWidth: width
              contentHeight: Math.max(height, notepadInput.implicitHeight)
              clip: true
              visible: notepadCardWrapper.imagePath === ""

              TextEdit {
                id: notepadInput
                width: notepadFlick.width
                height: Math.max(notepadFlick.height, implicitHeight)
                color: "#F4EEE5" // Ivory 400
                selectionColor: "#9E433B" // Vermilion 200
                selectedTextColor: "#F4EEE5"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 12
                wrapMode: TextEdit.Wrap
                selectByMouse: true

                Keys.onPressed: (event) => {
                  if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                    event.accepted = true
                    pasteProc.running = true
                  }
                }

                Keys.onEscapePressed: {
                  shellRoot.notepadVisible = false
                }
              }
            }
          }
        }
      }
    }
  }

  // =========================================================================
  // NOTIFICATION DAEMON (replaces mako; Waybar style + right-to-left wipe)
  // =========================================================================
  NotificationServer {
    id: notifServer
    bodyMarkupSupported: true
    actionsSupported: true
    imageSupported: true
    keepOnReload: true

    onNotification: (notification) => {
      notifWindow.pushNotification(notification)
    }
  }

  ListModel {
    id: notifGroupModel
  }

  PanelWindow {
    id: notifWindow
    WlrLayershell.namespace: "quickshell-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Normal

    anchors {
      top: true
      right: true
    }
    margins {
      top: 8
      right: 8
    }

    readonly property int maxVisible: 5
    readonly property int cardWidth: 340
    readonly property int cardSpacing: 8
    readonly property int totalCount: notifGroupModel.count
    readonly property int hiddenCount: Math.max(0, totalCount - maxVisible)

    property int nextGroupUid: 1
    property var groupNotifs: ({})
    property var closingUids: ({})

    function handleExternalClose(uid, notification) {
      const list = groupNotifs[uid]
      if (!list) return
      const remaining = []
      for (let i = 0; i < list.length; i++) {
        if (list[i] !== notification) {
          remaining.push(list[i])
        }
      }
      if (remaining.length === 0) {
        if (!closingUids[uid]) {
          // Dismissed externally (e.g. Waydroid): animate or remove immediately
          let removedViaDelegate = false
          for (let i = 0; i < notifGroupModel.count; i++) {
            if (notifGroupModel.get(i).uid === uid) {
              const item = notifRepeater.itemAt(i)
              if (item && item.visible) {
                item.startClose()
                removedViaDelegate = true
              }
              break
            }
          }
          if (!removedViaDelegate) {
            removeGroup(uid)
          }
        }
      } else {
        groupNotifs[uid] = remaining
        for (let i = 0; i < notifGroupModel.count; i++) {
          if (notifGroupModel.get(i).uid === uid) {
            notifGroupModel.setProperty(i, "count", remaining.length)
            break
          }
        }
      }
    }

    function pushNotification(notification) {
      const sum = notification.summary || ""
      const bod = notification.body || ""
      const img = notification.image || ""
      const aic = notification.appIcon || ""
      if (sum === "" && bod === "" && img === "" && aic === "") {
        return
      }

      notification.tracked = true
      const rawKey = notification.appName || notification.desktopEntry || ""
      const key = rawKey !== "" ? rawKey : ("_anon_" + nextGroupUid)

      // Group by appName into existing non-closing group
      for (let i = 0; i < notifGroupModel.count; i++) {
        const row = notifGroupModel.get(i)
        if (row.groupKey === key && !closingUids[row.uid]) {
          const uid = row.uid
          const list = groupNotifs[uid] || []
          list.push(notification)
          groupNotifs[uid] = list

          try {
            notification.closed.connect(() => {
              notifWindow.handleExternalClose(uid, notification)
            })
          } catch (_) {}

          notifGroupModel.setProperty(i, "summary", sum)
          notifGroupModel.setProperty(i, "body", bod)
          notifGroupModel.setProperty(i, "appIcon", aic)
          notifGroupModel.setProperty(i, "image", img)
          notifGroupModel.setProperty(i, "isCritical", notification.urgency === NotificationUrgency.Critical)
          notifGroupModel.setProperty(i, "expireTimeout", notification.expireTimeout || 0)
          notifGroupModel.setProperty(i, "count", list.length)
          notifGroupModel.setProperty(i, "updateSeq", row.updateSeq + 1)
          return
        }
      }

      const uid = nextGroupUid++
      groupNotifs[uid] = [notification]
      try {
        notification.closed.connect(() => {
          notifWindow.handleExternalClose(uid, notification)
        })
      } catch (_) {}

      notifGroupModel.append({
        uid: uid,
        groupKey: key,
        summary: sum,
        body: bod,
        appIcon: aic,
        image: img,
        isCritical: notification.urgency === NotificationUrgency.Critical,
        expireTimeout: notification.expireTimeout || 0,
        count: 1,
        updateSeq: 0
      })
    }

    function markClosing(uid) {
      closingUids[uid] = true
    }

    function removeGroup(uid) {
      const list = groupNotifs[uid] || []
      for (let i = 0; i < list.length; i++) {
        const n = list[i]
        if (n && typeof n.dismiss === "function") {
          try { n.dismiss() } catch (_) {}
        }
      }
      delete groupNotifs[uid]
      delete closingUids[uid]

      for (let i = 0; i < notifGroupModel.count; i++) {
        if (notifGroupModel.get(i).uid === uid) {
          notifGroupModel.remove(i)
          break
        }
      }
    }

    function dismissAllGroups() {
      for (let i = notifGroupModel.count - 1; i >= 0; i--) {
        const uid = notifGroupModel.get(i).uid
        const list = groupNotifs[uid] || []
        for (let j = 0; j < list.length; j++) {
          const n = list[j]
          if (n && typeof n.dismiss === "function") {
            try { n.dismiss() } catch (_) {}
          }
        }
      }
      groupNotifs = ({})
      closingUids = ({})
      notifGroupModel.clear()
    }

    // Queue order: oldest group (index 0) stays at top, newer groups queue below
    function slotY(modelIndex) {
      let y = 0
      for (let i = 0; i < modelIndex; i++) {
        const item = notifRepeater.itemAt(i)
        if (item) {
          y += item.targetHeight + cardSpacing
        }
      }
      return y
    }

    function totalStackHeight() {
      let h = 0
      const limit = Math.min(maxVisible, totalCount)
      for (let i = 0; i < limit; i++) {
        const item = notifRepeater.itemAt(i)
        if (item) {
          h += item.targetHeight + cardSpacing
        }
      }
      if (hiddenCount > 0) {
        h += morePill.height
      } else if (h > 0) {
        h -= cardSpacing
      }
      return Math.max(1, h)
    }

    color: "transparent"
    // Fixed window height avoids Wayland buffer reallocation & blur flicker during bursts
    implicitWidth: cardWidth
    implicitHeight: 560
    visible: totalCount > 0

    mask: Region {
      item: notifStack
    }

    Item {
      id: notifStack
      anchors.top: parent.top
      anchors.right: parent.right
      width: notifWindow.cardWidth
      height: notifWindow.totalStackHeight()

      Repeater {
        id: notifRepeater
        model: notifGroupModel

        delegate: Item {
          id: notifDelegate
          required property int index
          required property int uid
          required property string groupKey
          required property string summary
          required property string body
          required property string appIcon
          required property string image
          required property bool isCritical
          required property int expireTimeout
          required property int count
          required property int updateSeq

          readonly property bool inVisibleRange: index >= 0 && index < notifWindow.maxVisible
          readonly property string fileIconUrl: {
            if (image !== "") return image
            const name = appIcon || ""
            if (name.startsWith("file://")) return name
            if (name.startsWith("/")) return "file://" + name
            return ""
          }
          readonly property string resolvedAppIcon: {
            if (fileIconUrl !== "") return ""
            const name = appIcon || ""
            if (name === "") return ""
            return Quickshell.iconPath(name, true)
              || Quickshell.iconPath(name + "-symbolic", true)
              || ""
          }
          readonly property bool hasImage: fileIconUrl !== ""
          readonly property bool hasAppIcon: !hasImage && resolvedAppIcon !== ""
          readonly property bool hasIcon: hasImage || hasAppIcon
          readonly property real targetWidth: notifWindow.cardWidth
          readonly property real targetHeight: Math.max(hasIcon ? 52 : 0, textCol.implicitHeight + 20)

          property real revealWidth: 0
          property real strokeOpacity: 0
          property bool isClosing: false
          property bool ready: false

          width: notifWindow.cardWidth
          height: targetHeight
          x: 0
          y: notifWindow.slotY(index)
          visible: inVisibleRange

          Behavior on y {
            enabled: notifDelegate.ready
            NumberAnimation {
              duration: 280
              easing.type: Easing.BezierSpline
              easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
            }
          }

          onUpdateSeqChanged: {
            if (updateSeq > 0 && !isClosing) {
              expireTimer.restart()
              pulseStrokeAnim.restart()
            }
          }

          function startClose() {
            if (isClosing) return
            isClosing = true
            notifWindow.markClosing(uid)
            openGroup.stop()
            pulseStrokeAnim.stop()
            closeGroup.start()
          }

          Timer {
            id: expireTimer
            interval: (notifDelegate.expireTimeout > 0)
              ? notifDelegate.expireTimeout
              : 3000
            running: true
            repeat: false
            onTriggered: notifDelegate.startClose()
          }

          ParallelAnimation {
            id: openGroup
            NumberAnimation {
              target: notifDelegate
              property: "revealWidth"
              from: 0
              to: notifDelegate.targetWidth
              duration: 500
              easing.type: Easing.BezierSpline
              easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
            }
            SequentialAnimation {
              PropertyAction { target: notifDelegate; property: "strokeOpacity"; value: 1.0 }
              PauseAnimation { duration: 220 }
              NumberAnimation {
                target: notifDelegate
                property: "strokeOpacity"
                to: 0.0
                duration: 280
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
              }
            }
          }

          SequentialAnimation {
            id: pulseStrokeAnim
            NumberAnimation {
              target: notifDelegate
              property: "strokeOpacity"
              to: 1.0
              duration: 100
              easing.type: Easing.BezierSpline
              easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
            }
            PauseAnimation { duration: 120 }
            NumberAnimation {
              target: notifDelegate
              property: "strokeOpacity"
              to: 0.0
              duration: 220
              easing.type: Easing.BezierSpline
              easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
            }
          }

          ParallelAnimation {
            id: closeGroup
            NumberAnimation {
              target: notifDelegate
              property: "revealWidth"
              to: 0
              duration: 400
              easing.type: Easing.BezierSpline
              easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
            }
            SequentialAnimation {
              NumberAnimation {
                target: notifDelegate
                property: "strokeOpacity"
                to: 1.0
                duration: 100
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
              }
              PauseAnimation { duration: 140 }
              NumberAnimation {
                target: notifDelegate
                property: "strokeOpacity"
                to: 0.0
                duration: 160
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
              }
            }
            onStopped: {
              if (notifDelegate.isClosing) {
                notifWindow.removeGroup(notifDelegate.uid)
              }
            }
          }

          Component.onCompleted: {
            Qt.callLater(() => { notifDelegate.ready = true })
            openGroup.start()
          }

          // Clipped wipe container pinned to the right anchor
          Item {
            id: clipBox
            anchors.right: parent.right
            anchors.top: parent.top
            height: notifDelegate.targetHeight
            width: notifDelegate.revealWidth
            clip: true

            // Stationary content card anchored to the right so text reveals spatially
            Rectangle {
              id: notifCard
              anchors.right: parent.right
              anchors.top: parent.top
              width: notifDelegate.targetWidth
              height: notifDelegate.targetHeight
              radius: 0
              color: notifDelegate.isCritical ? "#CC245178" : "#80000000"

              Image {
                id: notifImageIcon
                anchors.left: parent.left
                anchors.leftMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: notifDelegate.hasImage
                source: notifDelegate.fileIconUrl
              }

              IconImage {
                id: notifThemeIcon
                anchors.left: parent.left
                anchors.leftMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 32
                visible: notifDelegate.hasAppIcon
                source: notifDelegate.resolvedAppIcon
              }

              Column {
                id: textCol
                anchors.left: parent.left
                anchors.leftMargin: notifDelegate.hasIcon ? 59 : 15
                anchors.right: parent.right
                anchors.rightMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                  width: parent.width - (countBadge.visible ? (countBadge.width + 8) : 0)
                  text: notifDelegate.summary
                  visible: text !== ""
                  color: "#FFFFFF"
                  font.family: "Barlow Condensed"
                  font.weight: Font.Bold
                  font.pixelSize: 14
                  maximumLineCount: 1
                  elide: Text.ElideRight
                }

                Text {
                  width: parent.width
                  text: notifDelegate.body.replace(/\r?\n/g, " ")
                  visible: text !== ""
                  color: "#FFFFFF"
                  font.family: "Barlow Condensed"
                  font.weight: Font.Medium
                  font.pixelSize: 14
                  maximumLineCount: 1
                  elide: Text.ElideRight
                }
              }

              // Compact group count badge (Style 1)
              Rectangle {
                id: countBadge
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 10
                anchors.rightMargin: 15
                width: badgeText.implicitWidth + 10
                height: 18
                radius: 0
                color: "#245178"
                visible: notifDelegate.count > 1

                Text {
                  id: badgeText
                  anchors.centerIn: parent
                  text: "(" + notifDelegate.count + ")"
                  color: "#FFFFFF"
                  font.family: "Barlow Condensed"
                  font.weight: Font.Bold
                  font.pixelSize: 12
                }
              }

              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: (mouse) => {
                  notifDelegate.startClose()
                }
              }
            }

            // 1px white leading edge stroke (bezier fade in/out)
            Rectangle {
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              width: 1
              color: "#FFFFFF"
              opacity: notifDelegate.strokeOpacity
              visible: opacity > 0.01
            }

            // 1px white anchor edge stroke (bezier fade in/out)
            Rectangle {
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              width: 1
              color: "#FFFFFF"
              opacity: notifDelegate.strokeOpacity
              visible: opacity > 0.01
            }
          }
        }
      }

      // Mako-style "(N more)" overflow indicator below the 5th visible group
      Rectangle {
        id: morePill
        anchors.right: parent.right
        y: {
          let h = 0
          const limit = Math.min(notifWindow.maxVisible, notifWindow.totalCount)
          for (let i = 0; i < limit; i++) {
            const item = notifRepeater.itemAt(i)
            if (item) {
              h += item.targetHeight + notifWindow.cardSpacing
            }
          }
          return h
        }
        width: moreLabel.implicitWidth + 30
        height: moreLabel.implicitHeight + 12
        radius: 0
        color: "#80000000"
        visible: notifWindow.hiddenCount > 0

        Behavior on y {
          NumberAnimation {
            duration: 280
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]
          }
        }

        Text {
          id: moreLabel
          anchors.centerIn: parent
          text: "(" + notifWindow.hiddenCount + " more)"
          color: "#FFFFFF"
          font.family: "Barlow Condensed"
          font.weight: Font.Medium
          font.pixelSize: 14
        }

        MouseArea {
          anchors.fill: parent
          onClicked: notifWindow.dismissAllGroups()
        }
      }
    }
  }
}
