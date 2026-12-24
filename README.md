<p align="center">
  <img src="docs/images/icon.png" alt="Fogbox app icon" width="112" />
</p>

<h1 align="center">Fogbox</h1>
<h3 align="center">A free, open source film camera for iPhone.</h3>

<p align="center">
  <img src="docs/images/app.jpg" alt="The viewfinder, the camera shelf, the film door and the darkroom" width="100%" />
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/Licence-MPL%202.0-E8573A?style=flat&labelColor=212123" alt="Licence: MPL 2.0" /></a>
  <img src="https://img.shields.io/badge/iOS-17%2B-E8573A?style=flat&logo=apple&logoColor=F8F8F8&labelColor=212123" alt="iOS 17 or later" />
  <img src="https://img.shields.io/badge/Swift-6-E8573A?style=flat&logo=swift&logoColor=F8F8F8&labelColor=212123" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Status-early-E8573A?style=flat&labelColor=212123" alt="Status: early" />
</p>

> [!IMPORTANT]
> **Fogbox has not been run on a real iPhone yet.** It works in the simulator, where sample pictures stand in for the camera. If you have an iPhone and a Mac, [trying it out](docs/device-checklist.md) is the most useful thing you can do for the project.

## About

Pick a camera, load a film, take the picture. The viewfinder shows the finished look live, so what you see is what you get.

Fogbox is an open source alternative to closed apps such as Dazz Cam. It covers the same ground, but the name, interface, camera models and renderer were all made for this project. Four of the films were tuned to [match test charts exported from Dazz Cam](docs/research.md#measured-from-exported-charts). Six more were fitted to [published film datasheets](docs/rendering.md#films-fitted-to-datasheets). The other 21 were made by eye.

Every camera is included. There is no account, no subscription, no ads and no tracking, and the app makes no network requests of its own.

## Highlights

- **26 cameras.** 35mm, medium format, toy, disposable, half frame, slide, instant, early digital, 8mm, 16mm, cinema and tape.
- **31 films and sensors.** Each with its own curves, colour, grain and glow.
- **Live viewfinder.** Frames, grain and light leaks are drawn while you compose.
- **Kept negatives.** Develop a picture again later with another film, exposure or white balance.
- **A darkroom.** Curves, tone, selective colour, and presets you can save.
- **Clips too.** Film gate, tape noise and a running clock are recorded into the video.
- **Double exposure, half frame and four-lens prints.** Plus Rocker, which turns a short burst into a moving 3D loop.
- **Lenses and lights.** Fisheye, porthole, prism, star filter, ND and coloured flash.
- **Manual when you want it.** Exposure, focal length, white balance, ISO, shutter, and focus and exposure lock.
- **RAW and ProRAW** on iPhones that offer them.
- **Import** from your photo library.
- **The small things.** Self timer, interval shooting, grids, level, date stamp and light leaks.

## One picture, every camera

<p align="center">
  <img src="docs/images/cameras.jpg" alt="The same picture of a white taxi taken with each of the 26 cameras" width="100%" />
</p>

<details>
<summary><b>All 26 cameras</b></summary>

| Camera | |
| --- | --- |
| **Plain** | Your phone, minus the processing. |
| **Weekender** | Point, shoot, get the prints back on Thursday. |
| **Paloma** | A pocket rangefinder that flatters everyone. |
| **Greenhouse** | Disposable with a flash. Best after dark, best with friends. |
| **Sundial** | A single-use camera that spent all summer on a dashboard. |
| **Magpie** | Plastic lens, square frame. Sharp in the middle if you are lucky. |
| **Twosome** | Half frame. Two pictures share one print, so choose a pair. |
| **Quartet** | Four lenses fire one after another. Movement included. |
| **Longview** | A panoramic body for coastlines and long tables. |
| **Lamplight** | Fast lens, movie stock, wet pavements. |
| **Windowsill** | Slides in card mounts. Hold one up to the window. |
| **Inkwell** | Monochrome street camera. Contrast first, questions later. |
| **Detour** | Everything processed wrong, on purpose. |
| **Rocker** | Two lenses, one loop. Slide sideways while it shoots. |
| **Pip** | Card-sized instant prints. Shake if you must. |
| **Pip Square** | The same film with room to breathe. |
| **Attic** | Instant film found in a box marked 1978. |
| **Skyline 5** | Five megapixels, two batteries, one wrist strap. |
| **Afterparty** | Flash on, blink later. Peachy, bright and a bit noisy. |
| **Flipper** | The camera on a phone that also closed. |
| **Reel 8** | Home movies. Birthdays, beaches, no sound. |
| **Reel 16** | A wind-up documentary camera. |
| **Balcony** | Wide screen, warm faces, teal nights. |
| **Cassette** | Shoulder-mounted memories. Tracking not guaranteed. |
| **Handout** | Flip-out screen, digital tape, family holiday. |
| **Lantern** | A slide projector on a living room wall. |

</details>

<details>
<summary><b>All 31 films and sensors</b></summary>

| Film | |
| --- | --- |
| **Plain** | No film at all. Neutral colour with the phone's sharpening taken off. |
| **Apricot 200** | Family album colour. Warm skin, soft cyan skies, a little grain. |
| **Linen 160** | Quiet portrait film. Low contrast, pale greens, skin left alone. |
| **Harbour 400** | Cool drugstore film. Green shadows, clean whites, honest grain. |
| **Poppy 100** | Fine grain and loud reds. Made for noon. |
| **Vale 50** | Slide film. Deep blacks, wet greens, no second chances with exposure. |
| **Nocturne 800** | Tungsten movie stock with its backing removed. Street lights grow red halos. |
| **Rosewater** | Expired in a drawer around 2003. Pink shadows and tired contrast. |
| **Switchback** | Slide film in the wrong chemistry. Acid highlights, blue-black shadows. |
| **Soot 400** | Black and white, pushed a stop. Gritty but not crushed. |
| **Quartz 100** | Black and white with an orange filter. Dark skies, bright faces. |
| **Chalk** | Modern instant film. Milky blacks, cool shade, skin a touch pink. |
| **Custard** | Peel-apart instant, long faded. Cream highlights, olive shadows. |
| **Kitchen 40** | Home movie reversal. Brick reds, buttery light, inky corners. |
| **Daylight 250** | Documentary cine negative. Soft shoulder, neutral, a little dusty. |
| **Matinee** | Cinema print. Teal shade, warm light, blacks that hold. |
| **Cool Chip** | Small sensor from 2004. Blue whites, punchy skies, brittle highlights. |
| **Warm Chip** | Party camera sensor. Peachy skin, soft pastels, easy flash. |
| **Keypad** | Flip phone sensor. Green cast, crushed range, all charm. |
| **Oxide** | Consumer video tape, copied once. Faded reds, heavy blues, soft everything. |
| **Metal Tape** | Digital camcorder tape. Crisp, cool and slightly overcooked. |
| **Spruce 200** | Cool green shadows that never go fully black. Coarse in the dark, clean in the light. |
| **Marlin 400** | Steel blue greys over warm blacks, and reds that lean to orange. |
| **Damson 100** | Violet greys, olive blacks and hardly any grain. Likes flat light. |
| **Skim** | Instant film with the cream taken off. Cool, soft and a little faded. |
| **Parlour 400** | Portrait negative on soft paper. Warm greys, firm blacks, calm skin. |
| **Juniper 400** | Everyday negative on glossy paper. Clean greens, deep blues, firm contrast. |
| **Foyer 500** | Movie negative on projection print. Cool shade, cream highlights, true blacks. |
| **Brickyard 64** | Old slide film. Dense reds, violet shade and deep blacks. Expose with care. |
| **Picnic 100** | Peel-apart instant, fresh from the box. Bright, with rosy shadows. |
| **Flint 400** | Classic black and white on plain paper. Long greys and grain you can see. |

</details>

## Status

| | |
| --- | --- |
| ✅ Renderer | Unit tested on a Mac |
| ✅ App in the iPhone simulator | Covered by UI tests, with sample pictures |
| 🧪 Real iPhones | Not tried yet: focus, exposure, flash, RAW, sound, heat |
| 🧪 iPad | Builds, but has not been tried |
| 🧪 Film looks | Four films fitted to Dazz Cam charts, six to film datasheets, 21 made by eye. None measured from real film |
| 🚧 Lock Screen launch, collages, depth-based 3D | Not built |

There is no App Store or TestFlight build yet. For now you build it yourself.

## Build from source

You need a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen). Fogbox is developed with Xcode 27.2; older versions have not been tried.

```sh
git clone https://github.com/arjunfrog/fogbox.git
cd fogbox
brew install xcodegen
xcodebuild -downloadComponent MetalToolchain   # once, if Xcode asks for it
xcodegen generate
open Fogbox.xcodeproj
```

**In the simulator:** pick an iPhone and press Run.

**On your iPhone:** choose your team under Signing & Capabilities, change the bundle identifier to one of your own, connect the phone and press Run. A free Apple ID is enough, but the app then has to be installed again every 7 days.

To run the renderer tests:

```sh
cd FilmKit
xcodebuild test -scheme FilmKit-Package -destination 'platform=macOS'
```

The `Fogbox` scheme also has UI tests that walk through the app in the simulator.

## How it works

| Folder | What is in it |
| --- | --- |
| [`FilmKit/`](FilmKit) | The renderer, a Swift package built on Metal |
| [`FilmKit/Sources/FilmKit/Library`](FilmKit/Sources/FilmKit/Library) | Every camera and film, each a small JSON file |
| [`FilmKit/Sources/filmlab`](FilmKit/Sources/filmlab) | A command line tool that develops pictures on a Mac |
| [`App/`](App) | The iPhone app: capture, the roll, the interface and the rendered icons |
| [`Tools/Artwork/`](Tools/Artwork) | Blender models for the cameras, film packs and app icon |

- [How a picture is made](docs/rendering.md)
- [Adding a film or a camera](docs/adding-a-film.md)
- [What is and is not known about Dazz Cam](docs/research.md)

## Contributing

- **Have an iPhone?** Work through the [device checklist](docs/device-checklist.md) and [open an issue](https://github.com/arjunfrog/fogbox/issues) with your phone model, iOS version and what you saw.
- **Know film?** [Make a film or a camera](docs/adding-a-film.md). It takes one JSON file, and you can judge it on a Mac without a phone.
- **Write Swift?** Pick anything from the status table. Please run the tests before you open a pull request.

Please do not send in artwork, colour tables, names or other files taken from another app.

## Licence

[MPL 2.0](LICENSE). The sample pictures are CC0, see [CREDITS.md](CREDITS.md).

Fogbox has no connection to Dazz Cam or to any camera or film maker.
