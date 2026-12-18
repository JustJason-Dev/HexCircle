# Hex-Circle

**Edition 1.0.0 | Standalone FiveM Resource**

Hex-Circle is a customizable supernatural sigil system for FiveM roleplay servers. Create floating halos and ground circles using native GTA V rendering, with optional rounded 3D geometry, magical lighting, fireflies and smoke.

## Release information

Edition 1.0.0 is the initial full release, following extensive testing as reported by the resource owner. No external framework or custom model pack is required.

## Features

- 50 unique sigil designs.
- Dark tie-dye interface with Appearance, Motion, 3D, Fireflies and Smoke tabs.
- Independent Halo and Under Feet placements.
- Nine colors: red, orange, yellow, green, blue, purple, pink, black and white.
- Adjustable size (1–100%), line thickness (25–2000%) and opacity (10–100%).
- Optional rounded 3D tubes with depth (10–300%) and 6, 8, 12 or 16 sides.
- Clockwise and counterclockwise rotation with adjustable speed.
- Live positioning preview and manual three-axis rotation.
- Central glow and firefly lighting intensity (0–1000% by default).
- Optional fireflies with adjustable size, swirl speed, bobbing and height.
- Optional native smoke with intensity (0–100%) and height (−2 to +2 meters by default).
- Multiplayer synchronization, automatic expiration and administrative cleanup.

## Installation

1. Extract the hex-circle folder into your server resources directory.
2. Remove or disable any previous hex-bodysigils or hex-circle installation.
3. Add `ensure hex-circle` to server.cfg.
4. Start the resource or restart the server.

## Commands

| Command | Description |
| --- | --- |
| `/hexcircle` | Open the customization interface. |
| `/hexcircle clear` | Remove both of your active sigils and associated effects. |
| `/hexcircle clear halo` | Remove your halo. |
| `/hexcircle clear underfeet` | Remove your underfoot sigil. |
| `/adminhexcircleclear` | Remove all active sigils server-wide. |

Player commands require no ACE permission. The administrative command requires the following permission (or execution from the server console):

```cfg
add_ace group.admin hex.circle.admin allow
```

## Placement controls

Select Adjust Position in the interface to enter the placement preview.

| Key | Action |
| --- | --- |
| Arrow keys | Move along world horizontal axes. |
| W / S | Raise / lower. |
| Q / Z | Spin. |
| A / D | Roll. |
| X / C | Pitch. |
| R | Reset adjustments. |
| E | Confirm positioning. |
| Backspace | Cancel positioning. |
| Mouse | Move the camera. |

## Configuration

Edit config.lua to customize defaults, colors, placement offsets, movement increments, rendering distance, ground smoothing, stroke geometry, rotation speeds, glow, fireflies, smoke and administrator permissions.

The default duration is 300 seconds (5 minutes), with a maximum of 21600 seconds (6 hours). A duration of zero keeps the sigil active until cleared, player disconnect or resource/server restart. Sigils are not persisted across restarts.

## Rendering and performance

The default rendering distance is 30 meters. Optional 3D rendering uses reduced detail beyond 6 meters and falls back to flat geometry beyond 12 meters. These distances are configurable. High smoothness, very thick strokes and multiple simultaneous effects increase rendering workload; intersecting thick strokes may overlap. Adjust settings for your server population and client hardware.

Smoke uses the native core / exp_grd_bzgas_smoke particle. Fireflies and central glow use native rendering and lighting. Black central glow does not emit light; zero firefly glow retains visible orbs without dynamic lighting.

## Support and maintenance

When updating, replace the complete resource folder and restart hex-circle. Back up customized config.lua settings before replacing files.

### Rendering optimization

This build caches flat stroke geometry and glow directions, reuses tube shading calculations, and avoids redundant smoke scale and opacity updates. Polygon counts, settings and rendering distances are unchanged. The optimization build has passed static syntax checks; in-game performance and visual regression testing remain pending.
