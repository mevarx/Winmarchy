import QtQuick
import qs.Commons
import qs.Commons as Commons

// Real-time True Optical Apple Liquid Glass Surface:
// When `backdropSource` is provided (screen wallpaper ShaderEffectSource with mipmap: true),
// physically refracts, magnifies, blurs (24-tap Golden-Angle mipmap disk), and chromatically
// disperses the real pixels behind the curved squircle bezel via Snell's Law (n=1.5).
ShaderEffect {
  id: glassFx

  property var backdropSource: null
  property size backdropSize: Qt.size(1280, 720)
  property point backdropOffset: Qt.point(0, 0)

  property real cornerRadius: 16
  property color tintColor: Commons.Color.bar.background
  property color accentColor: Commons.Color.accent
  property real tintAlpha: 0.22
  property real refraction: 0.65
  property real dispersion: 0.45
  property real blurPx: 4.5
  property real glowWeight: 0.32
  property real noiseAmount: 0.025
  property real squirclePower: 3.2
  property real cornerLight: 0.65
  property bool darkTheme: Util.luminance(tintColor) < 0.45

  readonly property var src: backdropSource
  readonly property vector2d u_size: Qt.vector2d(Math.max(2, width), Math.max(2, height))
  readonly property vector2d u_srcSize: Qt.vector2d(Math.max(2, backdropSize.width), Math.max(2, backdropSize.height))
  readonly property vector2d u_srcOffset: Qt.vector2d(backdropOffset.x, backdropOffset.y)
  readonly property real u_hasSrc: backdropSource ? 1.0 : 0.0
  readonly property real u_radius: cornerRadius
  readonly property real u_power: squirclePower
  readonly property real u_refraction: refraction
  readonly property real u_dispersion: dispersion
  readonly property real u_blurPx: blurPx
  readonly property real u_glowWeight: glowWeight
  readonly property real u_noise: noiseAmount
  readonly property real u_tintAlpha: tintAlpha
  readonly property real u_cornerLight: cornerLight
  readonly property real u_dark: darkTheme ? 1.0 : 0.0
  readonly property color u_tintColor: tintColor
  readonly property color u_accentColor: accentColor

  fragmentShader: Qt.resolvedUrl("shaders/LiquidGlassShader.frag.qsb")
}
