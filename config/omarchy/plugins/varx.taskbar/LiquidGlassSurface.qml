import QtQuick
import qs.Commons
import qs.Commons as Commons

// Real-time Apple Liquid Glass SDF refraction + macOS Tahoe bezel physics shader surface
// synthesizing OverShifted/LiquidGlass (squircle SDF) and 0-ss/MacShell (quartic bezel normal,
// Snell's Law n=1.5 lensing, top-left directional specular hairline + pooled glow,
// surface-tension meniscus, Tahoe corner-light border, and triangular monochrome grain).
ShaderEffect {
  id: glassFx

  property real cornerRadius: 16
  property color tintColor: Commons.Color.bar.background
  property color accentColor: Commons.Color.accent
  property real tintAlpha: 0.26
  property real refraction: 0.50
  property real glowWeight: 0.28
  property real noiseAmount: 0.030
  property real squirclePower: 3.2
  property real cornerLight: 0.55

  readonly property vector2d u_size: Qt.vector2d(Math.max(2, width), Math.max(2, height))
  readonly property real u_radius: cornerRadius
  readonly property real u_power: squirclePower
  readonly property real u_refraction: refraction
  readonly property real u_glowWeight: glowWeight
  readonly property real u_noise: noiseAmount
  readonly property real u_tintAlpha: tintAlpha
  readonly property real u_cornerLight: cornerLight
  readonly property color u_tintColor: tintColor
  readonly property color u_accentColor: accentColor

  fragmentShader: Qt.resolvedUrl("shaders/LiquidGlassShader.frag.qsb")
}
