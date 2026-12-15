import QtQuick
import qs.Commons
import qs.Commons as Commons

// Real-time Apple Liquid Glass SDF refraction + angular specular bezel shader surface
// inspired by OverShifted/LiquidGlass (squircle SDF, exponential bevel lensing,
// directional rim glow, and fine optical frost micro-noise).
ShaderEffect {
  id: glassFx

  property real cornerRadius: 16
  property color tintColor: Commons.Color.bar.background
  property color accentColor: Commons.Color.accent
  property real tintAlpha: 0.26
  property real refraction: 0.48
  property real glowWeight: 0.26
  property real noiseAmount: 0.035
  property real squirclePower: 3.2

  readonly property vector2d u_size: Qt.vector2d(Math.max(2, width), Math.max(2, height))
  readonly property real u_radius: cornerRadius
  readonly property real u_power: squirclePower
  readonly property real u_refraction: refraction
  readonly property real u_glowWeight: glowWeight
  readonly property real u_noise: noiseAmount
  readonly property real u_tintAlpha: tintAlpha
  readonly property color u_tintColor: tintColor
  readonly property color u_accentColor: accentColor

  fragmentShader: Qt.resolvedUrl("shaders/LiquidGlassShader.frag.qsb")
}
