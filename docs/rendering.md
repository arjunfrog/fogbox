# How a picture is made

The same Metal kernels draw the viewfinder, the clip being recorded and the full size print. Sizes are stored in real units (microns of grain, millimetres of glow on the negative, fractions of the picture), so a small preview and a large print of the same frame look alike.

The order follows the light:

1. **Lens.** Crop and turn, then distortion, porthole or prism, softness that grows towards the corners, colour fringing, vignette and flash falloff. A second exposure and a coloured flash are added here. All of this happens in linear light. Clipped highlights are pushed back above white so that glow and film shoulders have something to work with. Only near-white areas get this. Strong colours are left alone, or their hue would drift.
2. **Glow.** Bright areas are pulled out at quarter size and blurred: bloom from the lens, red halation from the film base, rays from the star filter, streaks from an overloaded CCD.
3. **Film.** A film can first push colours apart in linear light, which makes a range of vivid colours land on one. Exposure is turned into stops from middle grey. A 3x3 matrix mixes the layers, then each layer has its own curve with a toe and a shoulder. Selective colour, split tones and the darkroom curves come next, then grain, dust, hairs, scratches, light leaks and the date stamp.
4. **Electronics.** Only for digital and tape cameras. Limited lines, sharpening halos, colour noise, colour bleed, tracking errors and scan lines.
5. **Paper.** Instant border, film gate with its perforation, slide mount, or two and four pictures on one print.

A `Recipe` holds every choice made for one picture, including the random seed. The roll stores it beside the negative, so developing a frame twice gives the same grain, dust and leak unless you change them.

Most film looks were made by eye against ordinary photographs. Spruce 200, Marlin 400, Damson 100 and Skim were fitted to test charts exported from Dazz Cam, and so were the lens settings of Weekender, Paloma, Magpie and the two Pips. [What is known about Dazz Cam](research.md#measured-from-exported-charts) has the numbers. Six more were fitted to datasheets, see below. Nothing was measured from real film stock.

## Films fitted to datasheets

Film makers publish curves, spectral sensitivity and dye density for their stocks. [spectral_film_lut](https://github.com/JanLohse/spectral_film_lut) (MIT) digitised many of these and works out the colours of the finished print. The settings in `Film.swift` were adjusted until Fogbox gave nearly the same colours. No colour table is included in the app.

| Film | Datasheets | Photos | Sky, skin and leaves | 95th percentile |
| --- | --- | --- | --- | --- |
| Parlour 400 | Kodak Portra 400 on Portra Endura | 1.7 | 1.9 | 3.9 |
| Juniper 400 | Fujifilm Superia X-tra 400 on Crystal Archive Maxima | 1.5 | 1.8 | 3.1 |
| Foyer 500 | Kodak Vision3 500T on 2383 | 1.7 | 2.2 | 4.4 |
| Brickyard 64 | Kodachrome 64 | 1.9 | 2.1 | 4.0 |
| Picnic 100 | Fujifilm FP-100C, one stop down | 1.8 | 2.2 | 4.4 |
| Flint 400 | Kodak Tri-X 400 on Polymax grade 2, 0.6 stops up | 2.0 | 2.4 | 5.6 |

Differences are average CIEDE2000 against the calculated print. The photos column uses pixels from the three sample pictures and the next one uses 300 made-up colours. None of those colours were used for the fit. The last column goes with the made-up colours.

What this does not cover:

- The datasheets say little about how layers affect each other during development, so the calculation has to assume some of it.
- Phone pictures already have contrast added. Paper adds its own, so these six look firmer than the films made by eye.
- Grain strength comes from the published granularity, except for Picnic 100, which has none. Clump size, grain colour and halation were set by eye.

## Files

| File | What it holds |
| --- | --- |
| `Film.swift`, `Camera.swift` | The JSON formats |
| `Recipe.swift` | The choices for one picture |
| `Uniforms.swift` | Values handed to the GPU. The structs must match those in `Film.metal` |
| `Darkroom.swift` | Runs the passes |
| `Images.swift` | Reads JPEG, HEIC and RAW, writes prints |
| `Shaders/Film.metal` | The passes |
