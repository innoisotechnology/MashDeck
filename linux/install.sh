#!/bin/bash
# MashDeck Linux Installation Script

set -e

echo "=== MashDeck Linux Installer ==="
echo

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check Python version
PYTHON_VERSION=$(python3 --version 2>&1 | cut -d' ' -f2 | cut -d'.' -f1,2)
REQUIRED_VERSION="3.9"

if [ "$(printf '%s\n' "$REQUIRED_VERSION" "$PYTHON_VERSION" | sort -V | head -n1)" != "$REQUIRED_VERSION" ]; then
    echo -e "${RED}Error: Python 3.9+ required. Found: $PYTHON_VERSION${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Python $PYTHON_VERSION detected${NC}"

# Detect distro
if [ -f /etc/os-release ]; then
    . /etc/os-release
    DISTRO=$ID
else
    DISTRO="unknown"
fi

echo "Detected distribution: $DISTRO"
echo

# Install system dependencies
install_system_deps() {
    echo "Installing system dependencies..."

    case $DISTRO in
        ubuntu|debian|linuxmint|pop)
            sudo apt update
            sudo apt install -y python3-gi python3-gi-cairo gir1.2-gtk-3.0 \
                gir1.2-appindicator3-0.1 xdotool wmctrl
            ;;
        fedora)
            sudo dnf install -y python3-gobject gtk3 libappindicator-gtk3 \
                xdotool wmctrl
            ;;
        arch|manjaro|endeavouros)
            sudo pacman -S --noconfirm python-gobject gtk3 libappindicator-gtk3 \
                xdotool wmctrl
            ;;
        opensuse*)
            sudo zypper install -y python3-gobject gtk3 xdotool wmctrl
            ;;
        *)
            echo -e "${YELLOW}Warning: Unknown distro. Please install manually:${NC}"
            echo "  - python3-gobject (PyGObject)"
            echo "  - GTK3"
            echo "  - xdotool or ydotool"
            echo "  - wmctrl (optional)"
            ;;
    esac
}

# Setup input permissions
setup_input_permissions() {
    echo
    echo "Setting up input device permissions..."

    # Add user to input group
    if ! groups $USER | grep -q '\binput\b'; then
        sudo usermod -aG input $USER
        echo -e "${YELLOW}Added $USER to 'input' group. Please log out and back in.${NC}"
    else
        echo -e "${GREEN}✓ User already in 'input' group${NC}"
    fi
}

# Setup uinput
setup_uinput() {
    echo
    echo "Setting up uinput for keyboard injection..."

    # Load module
    if ! lsmod | grep -q uinput; then
        sudo modprobe uinput
    fi

    # Persist module
    if [ ! -f /etc/modules-load.d/uinput.conf ]; then
        echo "uinput" | sudo tee /etc/modules-load.d/uinput.conf > /dev/null
    fi

    # Add udev rule
    UDEV_RULE='KERNEL=="uinput", MODE="0660", GROUP="input"'
    if [ ! -f /etc/udev/rules.d/99-uinput.rules ]; then
        echo "$UDEV_RULE" | sudo tee /etc/udev/rules.d/99-uinput.rules > /dev/null
        sudo udevadm control --reload-rules
        sudo udevadm trigger
    fi

    echo -e "${GREEN}✓ uinput configured${NC}"
}

# Install Python dependencies
install_python_deps() {
    echo
    echo "Installing Python dependencies..."

    cd "$(dirname "$0")"

    # Create virtual environment if not exists
    if [ ! -d "venv" ]; then
        python3 -m venv venv
    fi

    source venv/bin/activate

    pip install --upgrade pip
    pip install -r requirements.txt

    # Try to install python-uinput
    pip install python-uinput || echo -e "${YELLOW}Warning: python-uinput failed to install. Will use xdotool fallback.${NC}"

    echo -e "${GREEN}✓ Python dependencies installed${NC}"
}

# Install MashDeck
install_mashdeck() {
    echo
    echo "Installing MashDeck..."

    cd "$(dirname "$0")"
    source venv/bin/activate

    pip install -e .

    # Install desktop file
    mkdir -p ~/.local/share/applications
    cp mashdeck.desktop ~/.local/share/applications/

    # Install icon
    mkdir -p ~/.local/share/mashdeck
    if [ -f ../assets/icon/mashdeck-1024.png ]; then
        cp ../assets/icon/mashdeck-1024.png ~/.local/share/mashdeck/icon.png
    fi

    echo -e "${GREEN}✓ MashDeck installed${NC}"
}

# Create launcher script
create_launcher() {
    echo
    echo "Creating launcher script..."

    SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
    LAUNCHER="$HOME/.local/bin/mashdeck"

    mkdir -p ~/.local/bin

    cat > "$LAUNCHER" << EOF
#!/bin/bash
source "$SCRIPT_DIR/venv/bin/activate"
python3 "$SCRIPT_DIR/src/main.py" "\$@"
EOF

    chmod +x "$LAUNCHER"

    # Update desktop file
    sed -i "s|Exec=mashdeck|Exec=$LAUNCHER|" ~/.local/share/applications/mashdeck.desktop

    echo -e "${GREEN}✓ Launcher created at $LAUNCHER${NC}"
}

# Main installation
main() {
    echo "This script will install MashDeck and its dependencies."
    echo
    read -p "Continue? [Y/n] " -n 1 -r
    echo

    if [[ $REPLY =~ ^[Nn]$ ]]; then
        echo "Installation cancelled."
        exit 0
    fi

    install_system_deps
    setup_input_permissions
    setup_uinput
    install_python_deps
    install_mashdeck
    create_launcher

    echo
    echo "==================================="
    echo -e "${GREEN}Installation complete!${NC}"
    echo "==================================="
    echo
    echo "To run MashDeck:"
    echo "  mashdeck"
    echo
    echo "Or from this directory:"
    echo "  ./venv/bin/python src/main.py"
    echo
    echo -e "${YELLOW}Important: You may need to log out and back in for${NC}"
    echo -e "${YELLOW}input group permissions to take effect.${NC}"
    echo
}

main "$@"
