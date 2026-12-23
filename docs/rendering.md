# How a picture is made

The same Metal kernels draw the viewfinder, the clip being recorded and the full size print. Sizes are stored in real units (microns of grain, millimetres of glow on the negative, fractions of the picture), so a small preview and a large print of the same frame look alike.

The order follows the light:

1. **Lens.** Crop and turn, then distortion, porthole or prism, softness that grows towards the corners, colour fringing, vignette and flash falloff. A second exposure and a coloured flash are added here. All of this happens in linear light. Clipped highlights are pushed back above white so that glow and film shoulders have something to work with.
2. **Glow.** Bright areas are pulled out at quarter size and blurred: bloom from the lens, red halation from the film base, rays from the star filter, streaks from an overloaded CCD.
3. **Film.** Exposure is turned into stops from middle grey. A 3x3 matrix mixes the layers, then each layer has its own curve with a toe and a shoulder. Selective colour, split tones and the darkroom curves come next, then grain, dust, hairs, scratches, light leaks and the date stamp.
4. **Electronics.** Only for digital and tape cameras. Limited lines, sharpening halos, colour noise, colour bleed, tracking errors and scan lines.
5. **Paper.** Instant border, film gate with its perforation, slide mount, or two and four pictures on one print.

A `Recipe` holds every choice made for one picture, including the random seed. The roll stores it beside the negative, so developing a frame twice gives the same grain, dust and leak unless you change them.

The film looks were made by eye against ordinary photographs. They were not measured from real film stock or from another app.

## Files

| File | What it holds |
| --- | --- |
| `Film.swift`, `Camera.swift` | The JSON formats |
| `Recipe.swift` | The choices for one picture |
| `Uniforms.swift` | Values handed to the GPU. The structs must match those in `Film.metal` |
| `Darkroom.swift` | Runs the passes |
| `Images.swift` | Reads JPEG, HEIC and RAW, writes prints |
| `Shaders/Film.metal` | The passes |
