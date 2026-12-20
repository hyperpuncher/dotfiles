# List of all commands
default:
	just -l

# Bootstrap
bootstrap: essential ssh paru stow mirrors soft greetd system misc theme

# Essentials packages
essential:
	sudo pacman -S --needed age zsh stow rustup openssh ccache mold parallel pacman-contrib foot greetd-tuigreet

# Decrypt & install SSH key
ssh:
	echo "Decrypting ssh keys"
	mkdir -p ~/.ssh
	age -d -o ~/.ssh/id_ed25519 ./ssh/.ssh/id_ed25519.age

# Build & install AUR helper paru
paru:
	echo "Installing paru"
	rustup default stable
	git clone https://aur.archlinux.org/paru.git /tmp/paru
	makepkg --noconfirm -si -D /tmp/paru

# Dotfile deployment via GNU stow
stow:
	echo "Linking configs"
	stow --no-folding -Rv \
	applications \
	bat \
	btop \
	bun \
	darkman \
	fontconfig \
	foot \
	git \
	glow \
	helium \
	home \
	hyprland \
	icons \
	jamesdsp \
	labwc \
	mangohud \
	monstar \
	mpv \
	mumble \
	npm \
	nvim \
	pacman \
	paru \
	pi \
	pipewire \
	quickshell \
	rg \
	spotify \
	ssh \
	sunshine \
	telegram \
	tmux \
	uwsm \
	wireplumber \
	zsh \


# Update mirror list & refresh DB
mirrors:
	echo "Updating mirrors"
	curl -s "https://archlinux.org/mirrorlist/?country=all&protocol=https&ip_version=4&use_mirror_status=on" \
	| sed -e 's/^#Server/Server/' -e '/^#/d' \
	| rankmirrors -p -n 5 -m 0.2 - \
	| sudo tee /etc/pacman.d/mirrorlist
	paru -Syyu

# Install all packages listed in ./soft
soft:
	echo "Installing soft"
	paru -S --needed $(cat soft)

# Greeter configuration & systemd enable
greetd:
	sudo systemctl enable greetd.service
	sudo sed -i 's/^command.*/command = "tuigreet --window-padding 2 --asterisks --remember --remember-session --time --width 50"/' /etc/greetd/config.toml
	sudo chmod -R go+r /etc/greetd
	sudo sed -i '6i auth optional pam_gnome_keyring.so' /etc/pam.d/greetd
	sudo sed -i '$a session optional pam_gnome_keyring.so auto_start' /etc/pam.d/greetd

# System tuning (journald cap, systemd-oomd, split-lock mitigation)
system:
	printf '[Journal]\nSystemMaxUse=500M\n' | sudo install -Dm644 /dev/stdin /etc/systemd/journald.conf.d/size.conf
	printf 'kernel.split_lock_mitigate = 0\n' | sudo install -Dm644 /dev/stdin /etc/sysctl.d/99-split-lock.conf
	printf '[Slice]\nManagedOOMSwap=kill\n' | sudo install -Dm644 /dev/stdin /etc/systemd/system/-.slice.d/oomd.conf
	printf '[Slice]\nManagedOOMMemoryPressure=kill\n' | sudo install -Dm644 /dev/stdin /etc/systemd/system/system.slice.d/oomd.conf
	printf '[Service]\nManagedOOMMemoryPressure=kill\nManagedOOMMemoryPressureLimit=50%%\n' | sudo install -Dm644 /dev/stdin /etc/systemd/system/user@.service.d/oomd.conf
	sudo systemctl daemon-reload
	sudo systemctl enable --now systemd-oomd.service
	sudo systemctl restart systemd-journald.service
	sudo sysctl --system

# Miscellaneous tweaks
misc:
	sudo localectl set-locale LANG=en_IE.UTF-8
	chsh -s /usr/bin/zsh
	sudo usermod -aG video $(whoami)

theme:
	gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3'
	gsettings set org.gnome.desktop.interface icon-theme 'Papirus'
	gsettings set org.gnome.desktop.interface font-name 'Geist 11'
	gsettings set org.gnome.desktop.interface monospace-font-name 'CaskaydiaMono Nerd Font 11'
	gsettings set org.gnome.desktop.interface font-rendering 'manual'
	gsettings set org.gnome.desktop.interface font-hinting 'none'
	gsettings set org.gnome.desktop.interface font-antialiasing 'rgba'
	gsettings set org.gnome.desktop.interface cursor-theme 'macOS'
	gsettings set org.gnome.desktop.interface cursor-size 28
