# Isaac Mod Launcher

Launcher de **perfiles de mods** para *The Binding of Isaac* (Repentance / Repentance+).
Elegís qué mods cargar, los guardás como perfil, y lanzás el juego solo con esos.

![Windows](https://img.shields.io/badge/Windows-10%2F11-blue) ![deps](https://img.shields.io/badge/dependencias-0-green)

## Qué hace
- Lee tus mods instalados de Steam Workshop (con sus **portadas reales**).
- Creás **perfiles** (con foto y descripción). Marcás mods → se guardan solos.
- Botón **JUGAR** → activa solo los mods del perfil (via `disable.it`, el mismo método del menú del juego) y abre Isaac por Steam.
- Vistas: imagen+nombre / solo imagen / solo nombre.

## Requisitos
- **Windows 10/11** (PowerShell ya viene incluido, no instalás nada).
- **The Binding of Isaac: Rebirth** con **Repentance** o **Repentance+** en Steam.
- Tus mods **suscritos** en el Steam Workshop (el launcher no los descarga; los instalás vos por Steam).

## Cómo usar
1. Descargá **`IsaacLauncher.exe`** (desde Releases o el repo).
2. Doble clic.
   - Si Windows muestra *SmartScreen*: **Más información → Ejecutar de todos modos** (el .exe no está firmado, es normal).
   - Si tus mods **no se activan/desactivan**, es porque el juego está en `C:\Program Files`: **clic derecho → Ejecutar como administrador**.
3. Creá un perfil (**+ Nuevo**), marcá los mods, y dale **JUGAR**.
4. **Cerrá Isaac antes de cambiar de perfil.**

## Notas
- Los perfiles se guardan en `Documentos\IsaacLauncher\profiles` (portables/editables).
- Las portadas se bajan de Steam la primera vez (necesita internet una vez) y quedan cacheadas.
- Cada quien ve **sus propios** mods instalados; los perfiles son por PC.

## Para desarrolladores
El launcher es un único script PowerShell + WinForms (`IsaacLauncher.ps1`). El `.exe` se genera con [ps2exe](https://github.com/MScholtes/PS2EXE):

```powershell
Install-Module ps2exe -Scope CurrentUser
Invoke-ps2exe IsaacLauncher.ps1 IsaacLauncher.exe -noConsole -STA
```
