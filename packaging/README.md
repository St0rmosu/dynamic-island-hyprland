# Packaging Guide (AUR & Fedora COPR)

## Arch Linux (AUR — `dynamic-island-hyprland-git`)

1. Crea un account su [aur.archlinux.org](https://aur.archlinux.org) e aggiungi la tua chiave SSH pubblica nel profilo.
2. Clona la repo AUR vuota e pusha `PKGBUILD` + `.SRCINFO`:
   ```bash
   git clone ssh://aur@aur.archlinux.org/dynamic-island-hyprland-git.git /tmp/aur-dynamic-island
   cp packaging/aur/PKGBUILD packaging/aur/.SRCINFO /tmp/aur-dynamic-island/
   cd /tmp/aur-dynamic-island
   makepkg --printsrcinfo > .SRCINFO
   git add PKGBUILD .SRCINFO
   git commit -m "Initial AUR upload"
   git push -u origin master
   ```
3. Gli utenti Arch potranno installarla con:
   ```bash
   yay -S dynamic-island-hyprland-git
   # oppure
   paru -S dynamic-island-hyprland-git
   ```

## Fedora (COPR — `dynamic-island-hyprland`)

1. Fai login su [copr.fedorainfracloud.org](https://copr.fedorainfracloud.org) con il tuo account Fedora (FAS).
2. Crea un nuovo progetto chiamato `dynamic-island-hyprland` (seleziona i chroot `fedora-41-x86_64`, `fedora-42-x86_64`, `fedora-rawhide-x86_64`, e `aarch64` se vuoi).
3. Vai in **Packages → New Package → SCM**:
   - **Clone URL**: `https://github.com/St0rmosu/dynamic-island-hyprland.git`
   - **Committish**: `main`
   - **Spec File**: `packaging/fedora/dynamic-island-hyprland.spec`
   - **Auto-rebuild**: attiva il toggle (e copia il webhook URL in GitHub → Settings → Webhooks).
4. Gli utenti Fedora potranno installarla con:
   ```bash
   sudo dnf copr enable st0rmosu/dynamic-island-hyprland
   sudo dnf install dynamic-island-hyprland
   ```
