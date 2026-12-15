import QtQuick

// Lightweight half-resolution mipmapped wallpaper texture for zero-lag real Snell's Law
// Liquid Glass pixel refraction (4x less VRAM & GPU bandwidth, identical optical blur!).
Item {
  id: wb

  property string wallpaperUrl: ""
  property real screenWidth: 1280
  property real screenHeight: 720
  readonly property bool ready: wpImg.status === Image.Ready && wallpaperUrl !== ""
  readonly property var textureSource: ready ? wpTex : null

  width: Math.max(1, Math.round(screenWidth * 0.5))
  height: Math.max(1, Math.round(screenHeight * 0.5))
  visible: false

  Image {
    id: wpImg
    anchors.fill: parent
    source: wb.wallpaperUrl
    sourceSize.width: Math.max(1, Math.round(wb.screenWidth * 0.5))
    sourceSize.height: Math.max(1, Math.round(wb.screenHeight * 0.5))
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
