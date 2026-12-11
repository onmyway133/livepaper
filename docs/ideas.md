# Wallpaper ideas

Want to make something but don't know what? Any of these would make a great addition to the gallery. Each one names the technique, so you know where to start.

## Shaders (WebGL)

- **Raymarched worlds.** Floating islands, an endless canyon, a glass sphere in a quiet room, a slow orbit around a ringed planet. Signed distance functions make all of these possible in one fragment shader.
- **Ink and smoke.** A simple fluid simulation where color swirls like ink dropped in water, and smoke curls away from the mouse.
- **Warped noise.** Feed noise into noise (fbm of fbm) and you get marble, gas giants, and oil on water.
- **Growing patterns.** Reaction-diffusion (Gray-Scott) slowly grows coral, spots, and fingerprints.
- **Cells.** Voronoi patterns for stained glass, cracked earth, or a mosaic that shifts over the day.
- **Light through water.** Caustics on a pool floor, or sunlight flickering through leaves.
- **A real sky.** Use the clock to move from sunrise to golden hour to stars.

## Canvas

- **Flocks.** Boids: birds or fish that move together and swerve around the mouse.
- **Things that hang.** Spring physics for lanterns, wind chimes, or a bead curtain.
- **Growing trees.** L-systems that grow, bloom, and drop leaves with the real seasons.
- **Slow curves.** A pendulum wave, or a harmonograph drawing its figure over minutes.
- **Rain on glass.** Drops that run down, merge, and leave trails behind.
- **A cozy room.** Pixel art with a window whose view follows the time of day.

## Just CSS

- **Parallax landscapes.** Layers of hills with `perspective` and `translateZ()` for depth.
- **Morphing blobs.** Animate `border-radius`, blur them, and blend them with `mix-blend-mode`.
- **Pinwheels and washes.** `conic-gradient` with angles and colors animated through `@property`.
- **Ripples and haze.** SVG `feTurbulence` with `feDisplacementMap` makes water and heat shimmer.
- **Breathing type.** A clock or calendar whose variable font weight rises and falls with `font-variation-settings`.
- **Floating 3D shapes.** Cubes and orbits with `transform-style: preserve-3d`.

## Things that know the time

- A world map with the line between day and night where it really is right now.
- Weather that fits the hour and season, all worked out from the clock with no network.
- Tonight's phase of the moon.

## Tips

- Start from a folder in `Wallpapers/` that's close to your idea.
- Offer a few settings: a color or two, speed, and density go a long way.
- Heavy shaders should render at a lower resolution and scale up. Add a quality slider.
- Test it on battery. If the fan spins up, it's too heavy.
