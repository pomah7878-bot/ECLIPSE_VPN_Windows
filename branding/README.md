# Фирменные иконки ECLIPSE VPN

Источник знака — официальный логотип ECLIPSE (`ECLIPSE_Unlimited_TV/branding/eclipse-logo-1024.png`):
золотое кольцо-затмение с солнечной короной и лучами.

- `app_icon_1024.png` — фирменная иконка приложения: тёмная навигационная плитка
  со скруглёнными углами и знаком затмения. Используется для exe, ярлыков,
  окна и установщика.
- `tray_icon_1024.png` — прозрачная версия знака для системного трея.
- `build_icons.py` — пересобирает многокадровые `.ico`:
  - `windows/runner/resources/app_icon.ico` (16–256 px);
  - `assets/icons/tray_icon.ico` (16–64 px).

Пересборка (нужен Pillow):

```powershell
python branding/build_icons.py
```
