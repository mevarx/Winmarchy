import QtQuick

// Crisp DPI-independent geometric vector UI icons (inspired by elkowar/eww & macOS SF Symbols).
// Zero font-glyph mismatches, 100% live theme-color reactive, razor-sharp at any display scale.
Canvas {
  id: ico

  property string name: "search"
  property color color: "#ffffff"
  property real strokeWidth: 1.55

  width: 14
  height: 14
  antialiasing: true

  onNameChanged: requestPaint()
  onColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  Component.onCompleted: requestPaint()

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    var s = Math.min(width, height)
    var k = s / 16.0
    ctx.strokeStyle = ico.color.toString()
    ctx.fillStyle = ico.color.toString()
    ctx.lineWidth = ico.strokeWidth * k
    ctx.lineCap = "round"
    ctx.lineJoin = "round"

    function rrect(x, y, w, h, r) {
      ctx.beginPath()
      ctx.moveTo((x + r) * k, y * k)
      ctx.lineTo((x + w - r) * k, y * k)
      ctx.quadraticCurveTo((x + w) * k, y * k, (x + w) * k, (y + r) * k)
      ctx.lineTo((x + w) * k, (y + h - r) * k)
      ctx.quadraticCurveTo((x + w) * k, (y + h) * k, (x + w - r) * k, (y + h) * k)
      ctx.lineTo((x + r) * k, (y + h) * k)
      ctx.quadraticCurveTo(x * k, (y + h) * k, x * k, (y + h - r) * k)
      ctx.lineTo(x * k, (y + r) * k)
      ctx.quadraticCurveTo(x * k, y * k, (x + r) * k, y * k)
      ctx.closePath()
    }

    if (name === "cpu") {
      rrect(4.2, 4.2, 7.6, 7.6, 1.6)
      ctx.stroke()
      rrect(6.4, 6.4, 3.2, 3.2, 0.7)
      ctx.fill()
      var pins = [6.2, 9.8]
      for (var i = 0; i < pins.length; i++) {
        var p = pins[i]
        ctx.beginPath(); ctx.moveTo(p * k, 1.8 * k); ctx.lineTo(p * k, 4.0 * k); ctx.stroke()
        ctx.beginPath(); ctx.moveTo(p * k, 12.0 * k); ctx.lineTo(p * k, 14.2 * k); ctx.stroke()
        ctx.beginPath(); ctx.moveTo(1.8 * k, p * k); ctx.lineTo(4.0 * k, p * k); ctx.stroke()
        ctx.beginPath(); ctx.moveTo(12.0 * k, p * k); ctx.lineTo(14.2 * k, p * k); ctx.stroke()
      }
    } else if (name === "ram") {
      rrect(2.2, 4.5, 11.6, 6.4, 1.5)
      ctx.stroke()
      ctx.beginPath(); ctx.moveTo(5.2 * k, 6.6 * k); ctx.lineTo(5.2 * k, 8.8 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(8.0 * k, 6.6 * k); ctx.lineTo(8.0 * k, 8.8 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(10.8 * k, 6.6 * k); ctx.lineTo(10.8 * k, 8.8 * k); ctx.stroke()
      var legs = [4.6, 8.0, 11.4]
      for (var j = 0; j < legs.length; j++) {
        ctx.beginPath(); ctx.moveTo(legs[j] * k, 11.1 * k); ctx.lineTo(legs[j] * k, 13.0 * k); ctx.stroke()
      }
    } else if (name === "temp") {
      ctx.beginPath()
      ctx.moveTo(8.0 * k, 2.4 * k)
      ctx.lineTo(8.0 * k, 9.5 * k)
      ctx.stroke()
      ctx.beginPath()
      ctx.arc(8.0 * k, 11.6 * k, 2.5 * k, 0, Math.PI * 2)
      ctx.stroke()
      ctx.beginPath()
      ctx.arc(8.0 * k, 11.6 * k, 1.1 * k, 0, Math.PI * 2)
      ctx.fill()
    } else if (name === "sliders") {
      ctx.beginPath(); ctx.moveTo(2.4 * k, 5.2 * k); ctx.lineTo(13.6 * k, 5.2 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(2.4 * k, 10.8 * k); ctx.lineTo(13.6 * k, 10.8 * k); ctx.stroke()
      ctx.beginPath(); ctx.arc(6.0 * k, 5.2 * k, 1.9 * k, 0, Math.PI * 2); ctx.fill()
      ctx.beginPath(); ctx.arc(10.2 * k, 10.8 * k, 1.9 * k, 0, Math.PI * 2); ctx.fill()
    } else if (name === "notes") {
      rrect(3.0, 2.2, 10.0, 11.6, 2.0)
      ctx.stroke()
      ctx.beginPath(); ctx.moveTo(5.5 * k, 5.6 * k); ctx.lineTo(10.5 * k, 5.6 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(5.5 * k, 8.2 * k); ctx.lineTo(10.5 * k, 8.2 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(5.5 * k, 10.8 * k); ctx.lineTo(8.6 * k, 10.8 * k); ctx.stroke()
    } else if (name === "timer") {
      ctx.beginPath(); ctx.arc(8.0 * k, 8.8 * k, 5.0 * k, 0, Math.PI * 2); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(6.4 * k, 2.2 * k); ctx.lineTo(9.6 * k, 2.2 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(8.0 * k, 8.8 * k); ctx.lineTo(8.0 * k, 5.8 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(8.0 * k, 8.8 * k); ctx.lineTo(10.2 * k, 9.8 * k); ctx.stroke()
    } else if (name === "desktop") {
      rrect(2.2, 2.8, 11.6, 8.0, 1.6)
      ctx.stroke()
      ctx.beginPath(); ctx.moveTo(5.6 * k, 13.2 * k); ctx.lineTo(10.4 * k, 13.2 * k); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(8.0 * k, 10.9 * k); ctx.lineTo(8.0 * k, 13.1 * k); ctx.stroke()
    } else if (name === "search") {
      ctx.beginPath(); ctx.arc(7.1 * k, 7.1 * k, 4.3 * k, 0, Math.PI * 2); ctx.stroke()
      ctx.beginPath(); ctx.moveTo(10.3 * k, 10.3 * k); ctx.lineTo(13.6 * k, 13.6 * k); ctx.stroke()
    } else if (name === "play") {
      ctx.beginPath()
      ctx.moveTo(5.2 * k, 3.6 * k)
      ctx.lineTo(12.2 * k, 8.0 * k)
      ctx.lineTo(5.2 * k, 12.4 * k)
      ctx.closePath()
      ctx.fill()
    } else if (name === "pause") {
      rrect(4.4, 3.6, 2.4, 8.8, 0.8); ctx.fill()
      rrect(9.2, 3.6, 2.4, 8.8, 0.8); ctx.fill()
    } else if (name === "next") {
      ctx.beginPath()
      ctx.moveTo(3.6 * k, 4.2 * k)
      ctx.lineTo(9.4 * k, 8.0 * k)
      ctx.lineTo(3.6 * k, 11.8 * k)
      ctx.closePath()
      ctx.fill()
      ctx.beginPath(); ctx.moveTo(11.4 * k, 4.2 * k); ctx.lineTo(11.4 * k, 11.8 * k); ctx.stroke()
    }
  }
}
