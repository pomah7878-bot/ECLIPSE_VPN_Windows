"""Пересобирает .ico приложения и трея из фирменных мастер-файлов 1024x1024.

Запуск из корня репозитория:
    python branding/build_icons.py

Нужен Pillow (`pip install pillow`). Мастера:
- branding/app_icon_1024.png — тёмная плитка с золотым затмением (exe, установщик);
- branding/tray_icon_1024.png — прозрачный знак затмения для системного трея.
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BRANDING = ROOT / "branding"

APP_ICON_SIZES = (256, 128, 64, 48, 32, 24, 16)
TRAY_ICON_SIZES = (64, 48, 40, 32, 24, 20, 16)


def build(master_name: str, output_rel: str, sizes) -> None:
    master = BRANDING / master_name
    image = Image.open(master).convert("RGBA")
    if image.size != (1024, 1024):
        raise SystemExit(f"{master_name}: ожидается 1024x1024, получено {image.size}")
    output = ROOT / output_rel
    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="ICO", sizes=[(s, s) for s in sizes])
    print(f"{output_rel}: {', '.join(f'{s}px' for s in sizes)} ({output.stat().st_size} B)")


def main() -> None:
    build("app_icon_1024.png", "windows/runner/resources/app_icon.ico", APP_ICON_SIZES)
    build("tray_icon_1024.png", "assets/icons/tray_icon.ico", TRAY_ICON_SIZES)


if __name__ == "__main__":
    main()
