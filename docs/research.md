# What is known about Dazz Cam

Fogbox set out to offer the same kinds of features as [Dazz Cam](https://apps.apple.com/in/app/dazz-cam-vintage-camera/id1422471180). This page records what that was based on. It was written in December 2026, when version 2.18.2 was current.

App Store downloads are encrypted, and nobody working on Fogbox decrypted or opened the app's files. Everything here comes from public pages, and from two test charts that were imported into the app on an iPhone and saved again. **How Dazz Cam processes a picture inside is not known.** The renderer in Fogbox is an original design.

## Stated by the developer

From the App Store description and version notes:

- Film cameras (135, 120, toy, slide, half frame, instant, 3D, disposable), digital cameras (compact, CCD) and video cameras (8mm, 16mm, VHS, DCR, movie camera, slide projector)
- Saved negatives that can be processed again with another exposure and colour temperature, on select cameras. Later versions added curves, tone, selective colour, copy and paste of settings, and presets
- Double exposure from two pictures, timer, flash, import on select cameras
- Colour temperature and tint, preset or free focal length, exposure compensation, ISO and shutter speed
- Stabilisation and grids
- Fisheye, starburst, prism, ND and coloured flash
- A choice of RAW decoder
- Launch from the Lock Screen and Camera Control
- iOS 16 or later, free with paid cameras and a subscription

## Reported by others

From guides at [parallaxaview.com](https://parallaxaview.com/how-to-use-dazz-cam/) ([filters](https://parallaxaview.com/best-dazz-cam-filters/), [3D](https://parallaxaview.com/dazz-cam-3d/)) and [tricksvile.com](https://tricksvile.com/dazz-cam/). They sometimes contradict each other.

- Timer of 3 or 10 seconds, or repeated shots every few seconds
- Focal length presets of 28, 35 and 50 mm
- Date stamp and light leak controls per camera, with a strength for leaks
- A drawer of cameras with sample pictures and a way to hide the ones you do not use
- The 3D camera is described both as using depth data and as taking several frames

## Measured from exported charts

One chart has 150 colours, each in two places. The other has flat grey, white discs and lines on black, for grain, vignette, sharpness and glow. Both went through four free cameras that import pictures.

For each camera, the settings Fogbox already has for a film (curves, layer mixing, hue shifts, tints, grain) and a lens were adjusted until its own render of the charts came close. No colour table was made from the exports or copied.

| Dazz Cam camera | Fogbox camera and film | Average colour difference | Everyday colours | Colours left out of the fit |
| --- | --- | --- | --- | --- |
| CPM35 | Weekender, Spruce 200 | 2.3 | 1.9 | 2.8 |
| Classic U | Paloma, Marlin 400 | 5.1 | 4.4 | 7.9 |
| HOGA | Magpie, Damson 100 | 3.5 | 2.8 | 4.8 |
| Inst C | Pip, Skim | 2.7 | 2.3 | 3.4 |

Differences are CIEDE2000, where about 2 is just visible side by side. Everyday colours leaves out the most vivid ones. For the last column the fit was run once without 27 of the colours and then checked on those.

Other things the charts showed:

- None of the four adds a red glow around highlights
- CPM35 has fine grain that is strongest in the shadows, and blacks lifted to a dark teal
- Classic U and Inst C have larger grain that is strongest in the midtones, cool greys and warm blacks
- HOGA is sharp in the middle, blurs towards the corners, falls off steeply to dark round corners, and has almost no grain in black or white
- Classic U pulls most strong greens to one green and most strong reds to one orange red. Fogbox does not reproduce that, and its largest errors are in those colours

This is one export per camera at one setting. The match has not been checked on ordinary photographs, on pictures taken inside Dazz Cam, or on any of its other cameras.

## Not known

Halation, grain and curve values of the other cameras, video frame rates, the effect of each lens attachment, the interval between repeated shots, and which cameras take imported pictures.

## What Fogbox does differently

| Feature | Fogbox |
| --- | --- |
| Lock Screen and Control Center launch | Not built |
| 3D camera | A short sideways burst played back and forth. No depth data |
| Prices | None. Every camera is open |
| Layout, names, drawings | Made for Fogbox |
| Looks | Four films fitted to exported charts, the rest made by eye |
