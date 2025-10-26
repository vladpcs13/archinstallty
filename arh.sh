#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Installation variables
DISK=""
USERNAME=""
ROOT_PASSWORD=""
USER_PASSWORD=""
DESKTOP_ENV=""
TIMEZONE=""
HOSTNAME=""
KEYBOARD_LAYOUT=""

# Function to print colored output
print_message() {
    echo -e "${2}${1}${NC}"
}

# Function to check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_message "This script must be run as root" "$RED"
        exit 1
    fi
}

# Function to check internet connection
check_internet() {
    print_message "Checking internet connection..." "$BLUE"
    if ! ping -c 1 archlinux.org &> /dev/null; then
        print_message "No internet connection detected. Please connect to the internet and try again." "$RED"
        exit 1
    fi
    print_message "Internet connection detected" "$GREEN"
}

# Function to install dialog if not present
install_dialog() {
    if ! command -v dialog &> /dev/null; then
        print_message "Installing dialog for interactive interface..." "$YELLOW"
        pacman -Sy --noconfirm dialog
    fi
}

# Main menu with tabs
main_menu() {
    while true; do
        choice=$(dialog --title "Arch Linux Installer" \
            --cancel-label "Exit" \
            --menu "Choose configuration section:" 20 60 10 \
            "1" "Disk Configuration" \
            "2" "User Configuration" \
            "3" "Desktop Environment" \
            "4" "System Configuration" \
            "5" "Review Settings" \
            "6" "INSTALL" \
            3>&1 1>&2 2>&3)
        
        case $choice in
            "1") disk_config ;;
            "2") user_config ;;
            "3") desktop_config ;;
            "4") system_config ;;
            "5") review_config ;;
            "6") start_installation ;;
            *) exit 0 ;;
        esac
    done
}

# Disk configuration tab
disk_config() {
    local disks=()
    while IFS= read -r line; do
        disks+=("$line" "")
    done < <(lsblk -d -o NAME,SIZE,TYPE,MODEL | grep -v NAME)
    
    DISK=$(dialog --title "Disk Selection" \
        --menu "Select disk to install Arch Linux:" 20 60 10 \
        "${disks[@]}" \
        3>&1 1>&2 2>&3)
    
    if [[ -n "$DISK" ]]; then
        DISK="/dev/$DISK"
        dialog --title "Disk Info" --msgbox "Selected disk: $DISK" 10 40
    fi
}

# User configuration tab
user_config() {
    USERNAME=$(dialog --title "User Configuration" \
        --inputbox "Enter username:" 10 40 \
        3>&1 1>&2 2>&3)
    
    ROOT_PASSWORD=$(dialog --title "Root Password" \
        --passwordbox "Enter root password:" 10 40 \
        3>&1 1>&2 2>&3)
    
    USER_PASSWORD=$(dialog --title "User Password" \
        --passwordbox "Enter user password:" 10 40 \
        3>&1 1>&2 2>&3)
    
    if [[ -n "$USERNAME" && -n "$ROOT_PASSWORD" && -n "$USER_PASSWORD" ]]; then
        dialog --title "User Info" --msgbox "Username: $USERNAME\nRoot password set: Yes\nUser password set: Yes" 10 40
    fi
}

# Desktop environment tab
desktop_config() {
    DESKTOP_ENV=$(dialog --title "Desktop Environment" \
        --menu "Select desktop environment:" 20 60 10 \
        "1" "GNOME (Full featured desktop)" \
        "2" "KDE Plasma (Modern desktop)" \
        "3" "XFCE (Lightweight desktop)" \
        "4" "LXQt (Very lightweight)" \
        "5" "i3 (Tiling window manager)" \
        "6" "No desktop (CLI only)" \
        3>&1 1>&2 2>&3)
    
    case $DESKTOP_ENV in
        "1") DESKTOP_ENV="gnome" ;;
        "2") DESKTOP_ENV="kde" ;;
        "3") DESKTOP_ENV="xfce" ;;
        "4") DESKTOP_ENV="lxqt" ;;
        "5") DESKTOP_ENV="i3" ;;
        "6") DESKTOP_ENV="none" ;;
        *) DESKTOP_ENV="none" ;;
    esac
    
    dialog --title "Desktop Selection" --msgbox "Selected: $DESKTOP_ENV" 10 40
}

# System configuration tab
system_config() {
    HOSTNAME=$(dialog --title "System Configuration" \
        --inputbox "Enter hostname:" 10 40 "archlinux" \
        3>&1 1>&2 2>&3)
    
    TIMEZONE=$(dialog --title "Timezone" \
        --inputbox "Enter timezone (e.g., Europe/London, America/New_York):" 10 40 "Europe/London" \
        3>&1 1>&2 2>&3)
    
    KEYBOARD_LAYOUT=$(dialog --title "Keyboard Layout" \
        --inputbox "Enter keyboard layout (e.g., us, uk, de, fr):" 10 40 "us" \
        3>&1 1>&2 2>&3)
    
    dialog --title "System Info" --msgbox "Hostname: $HOSTNAME\nTimezone: $TIMEZONE\nKeyboard: $KEYBOARD_LAYOUT" 10 40
}

# Review configuration tab
review_config() {
    local config_summary="=== Installation Summary ===\n\n"
    config_summary+="Disk: $DISK\n"
    config_summary+="Username: $USERNAME\n"
    config_summary+="Desktop Environment: $DESKTOP_ENV\n"
    config_summary+="Hostname: $HOSTNAME\n"
    config_summary+="Timezone: $TIMEZONE\n"
    config_summary+="Keyboard: $KEYBOARD_LAYOUT\n\n"
    config_summary+="Please verify these settings before installing."
    
    dialog --title "Review Configuration" \
        --msgbox "$config_summary" 20 60
}

# Installation function
start_installation() {
    if [[ -z "$DISK" || -z "$USERNAME" || -z "$ROOT_PASSWORD" || -z "$USER_PASSWORD" ]]; then
        dialog --title "Error" --msgbox "Please complete all configuration sections before installing!" 10 50
        return
    fi
    
    if dialog --title "Confirmation" \
        --yesno "WARNING: This will erase all data on $DISK\n\nAre you sure you want to continue with the installation?" 15 60; then
        
        # Start installation in a subshell to capture output
        (
            execute_installation
        ) | dialog --title "Installation Progress" --progressbox 20 80
        
        if [[ ${PIPESTATUS[0]} -eq 0 ]]; then
            dialog --title "Success" --msgbox "Installation completed successfully!\n\nPlease reboot and remove the installation media." 10 50
            exit 0
        else
            dialog --title "Error" --msgbox "Installation failed! Please check the output above." 10 50
        fi
    fi
}

# Main installation function
execute_installation() {
    set -e
    
    echo "Starting installation..."
    sleep 2
    
    # Partition disk
    echo "Partitioning disk..."
    parted -s $DISK mklabel gpt
    parted -s $DISK mkpart primary fat32 1MiB 513MiB
    parted -s $DISK set 1 esp on
    parted -s $DISK mkpart primary btrfs 513MiB 100%
    
    # Determine partition names
    if [[ $DISK == *"nvme"* ]]; then
        BOOT_PARTITION="${DISK}p1"
        ROOT_PARTITION="${DISK}p2"
    else
        BOOT_PARTITION="${DISK}1"
        ROOT_PARTITION="${DISK}2"
    fi
    
    # Format partitions
    echo "Formatting partitions..."
    mkfs.fat -F32 $BOOT_PARTITION
    mkfs.btrfs -f $ROOT_PARTITION
    
    # Mount partitions
    echo "Mounting partitions..."
    mount $ROOT_PARTITION /mnt
    mkdir -p /mnt/boot
    mount $BOOT_PARTITION /mnt/boot
    
    # Install base system
    echo "Installing base system..."
    pacstrap /mnt base base-devel linux linux-firmware btrfs-progs
    
    # Generate fstab
    echo "Generating fstab..."
    genfstab -U /mnt >> /mnt/fstab
    
    # Chroot and configure system
    echo "Configuring system..."
    arch-chroot /mnt /bin/bash <<EOF
    # Set timezone
    ln -sf /usr/share/zoneinfo/$TIMEZONE /etc/localtime
    hwclock --systohc
    
    # Set locale
    echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen
    echo "LANG=en_US.UTF-8" > /etc/locale.conf
    locale-gen
    
    # Set keyboard layout
    echo "KEYMAP=$KEYBOARD_LAYOUT" > /etc/vconsole.conf
    
    # Set hostname
    echo "$HOSTNAME" > /etc/hostname
    
    # Configure hosts file
    echo "127.0.0.1 localhost" >> /etc/hosts
    echo "::1 localhost" >> /etc/hosts
    echo "127.0.1.1 $HOSTNAME.localdomain $HOSTNAME" >> /etc/hosts
    
    # Set root password
    echo "root:$ROOT_PASSWORD" | chpasswd
    
    # Create user
    useradd -m -G wheel -s /bin/bash $USERNAME
    echo "$USERNAME:$USER_PASSWORD" | chpasswd
    
    # Configure sudo
    echo "%wheel ALL=(ALL) ALL" >> /etc/sudoers
    
    # Install bootloader
    pacman -Sy --noconfirm grub efibootmgr
    grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB
    grub-mkconfig -o /boot/grub/grub.cfg
    
    # Install network manager
    pacman -Sy --noconfirm networkmanager
    systemctl enable NetworkManager
    
    # Install desktop environment
    case "$DESKTOP_ENV" in
        "gnome")
            pacman -Sy --noconfirm gnome gnome-extra
            systemctl enable gdm
            ;;
        "kde")
            pacman -Sy --noconfirm plasma-meta plasma-wayland-session kde-applications
            systemctl enable sddm
            ;;
        "xfce")
            pacman -Sy --noconfirm xfce4 xfce4-goodies lightdm lightdm-gtk-greeter
            systemctl enable lightdm
            ;;
        "lxqt")
            pacman -Sy --noconfirm lxqt breeze-icons sddm
            systemctl enable sddm
            ;;
        "i3")
            pacman -Sy --noconfirm xorg-server xorg-xinit i3-wm dmenu rxvt-unicode
            ;;
        "none")
            echo "No desktop environment installed"
            ;;
    esac
EOF
    
    echo "Installation complete!"
    sleep 2
}

# Main execution
main() {
    check_root
    check_internet
    install_dialog
    main_menu
}

# Run main function
main
