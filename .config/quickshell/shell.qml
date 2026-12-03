import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris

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
}
