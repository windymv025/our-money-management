"""Makes every app icon from `branding/app_logo.png`, the source of truth.

Needs Pillow. Run from the repository root after changing the logo:
    python tool/branding/make_icons.py

The logo has a transparent background; the icons put it on white.
"""

from PIL import Image, ImageDraw

WHITE = (255, 255, 255, 255)
RES = "android/app/src/main/res"
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def load_mark() -> Image.Image:
    """The logo cropped to its marks, without the export's faint specks."""
    logo = Image.open("branding/app_logo.png").convert("RGBA")
    solid = logo.getchannel("A").point(lambda a: 255 if a > 8 else 0)
    return logo.crop(solid.getbbox())


def place(mark: Image.Image, size: int, width: float) -> Image.Image:
    """The mark centred on a transparent square, `width` of its side wide."""
    scale = size * width / mark.width
    small = mark.resize(
        (round(mark.width * scale), round(mark.height * scale)), Image.LANCZOS
    )
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(
        small, ((size - small.width) // 2, (size - small.height) // 2)
    )
    return canvas


def on_white(mark: Image.Image, size: int, width: float) -> Image.Image:
    icon = Image.new("RGBA", (size, size), WHITE)
    icon.alpha_composite(place(mark, size, width))
    return icon


def rounded(icon: Image.Image) -> Image.Image:
    """Rounded corners, for launchers that show the picture as it is."""
    big = icon.width * 4
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), big * 0.22, 255)
    icon.putalpha(mask.resize(icon.size, Image.LANCZOS))
    return icon


def save(icon: Image.Image, path: str) -> None:
    icon.save(path, optimize=True)


def main() -> None:
    mark = load_mark()
    white_mark = Image.new("RGBA", mark.size, WHITE)
    white_mark.putalpha(mark.getchannel("A"))

    save(place(mark, 32, 1), "web/favicon.png")
    save(on_white(mark, 180, 0.76).convert("RGB"), "web/icons/apple-touch-icon.png")
    for size in (192, 512):
        save(rounded(on_white(mark, size, 0.76)), f"web/icons/Icon-{size}.png")
        # Maskable: the mark stays inside the centre circle, 80% wide.
        save(on_white(mark, size, 0.58), f"web/icons/Icon-maskable-{size}.png")
    save(on_white(mark, 512, 0.76), "branding/play_store_icon_512.png")

    for name, scale in DENSITIES.items():
        folder = f"{RES}/mipmap-{name}"
        save(rounded(on_white(mark, round(48 * scale), 0.78)), f"{folder}/ic_launcher.png")
        # Adaptive layers are 108dp with a 66dp safe circle.
        size = round(108 * scale)
        save(place(mark, size, 0.46), f"{folder}/ic_launcher_foreground.png")
        save(place(white_mark, size, 0.46), f"{folder}/ic_launcher_monochrome.png")


if __name__ == "__main__":
    main()
