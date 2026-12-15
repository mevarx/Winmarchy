import QtQuick

// Zero-overhead screen-sized mipmapped wallpaper texture for real Snell's Law
// Liquid Glass pixel refraction in DesktopLayer, Taskbar, and TopNavbar.
Item {
  id: wb

  property string wallpaperUrl: ""
  property real screenWidth: 1280
  property real screenHeight: 720
  readonly property bool ready: wpImg.status === Image.Ready && wallpaperUrl !== ""
  readonly property var textureSource: ready ? wpTex : null

  width: Math.max(1, screenWidth)
  height: Math.max(1, screenHeight)
  visible: false

  Image {
    id: wpImg
    anchors.fill: parent
    source: wb.wallpaperUrl
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false
    smooth: true
    mipmap: true
    onStatusChanged: {
      if (status === Image.Ready) Qt.callLater(function() { wpTex.scheduleUpdate() })
    }
    onWidthChanged: if (status === Image.Ready) Qt.callLater(function() { wpTex.scheduleUpdate() })
    onHeightChanged: if (status === Image.Ready) Qt.callLater(function() { wpTex.scheduleUpdate() })
  }

  ShaderEffectSource {
    id: wpTex
    anchors.fill: parent
    sourceItem: wpImg
    hideSource: false
    live: false
    mipmap: true
    smooth: true
    visible: false
  }
}
