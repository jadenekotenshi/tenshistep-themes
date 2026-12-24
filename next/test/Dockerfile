# Debian 13 (Plasma 6.3) build and live-render environment for TenshiSTEP.
FROM debian:13
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential cmake extra-cmake-modules ninja-build pkg-config \
    qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-svg-dev \
    libkdecorations3-dev libkf6coreaddons-dev libkf6config-dev \
    libkf6colorscheme-dev libkf6guiaddons-dev libkf6i18n-dev \
    libkf6windowsystem-dev libkf6iconthemes-dev libkf6package-dev \
    libkf6style-dev libplasma-dev \
    kwin-wayland kwin-x11 plasma-workspace plasma-desktop kde-cli-tools \
    qml6-module-org-kde-desktop qml6-module-qtquick-controls \
    qml6-module-qtquick-layouts qml6-module-qtquick-window \
    dolphin konsole kate systemsettings breeze breeze-icon-theme \
    sddm plymouth plymouth-themes plymouth-label \
    xvfb x11-utils x11-apps xdotool wmctrl imagemagick dbus-x11 xauth libxcb-cursor0 kwin-x11 sudo \
    fonts-urw-base35 fonts-liberation librsvg2-bin python3 python3-pil \
    procps less qml-qt6 qt6-tools-dev-tools \
 && apt-get clean
RUN apt-get install -y --no-install-recommends plymouth-x11 \
 && cd /tmp && apt-get download refind && dpkg -x refind_*.deb /opt/refind && rm refind_*.deb
RUN useradd -m tenshi
# GTK's own control galleries, and what a full Plasma install uses to configure GTK.
RUN apt-get update && apt-get install -y --no-install-recommends \
    gtk-3-examples gtk-4-examples libadwaita-1-examples kde-config-gtk-style \
    gsettings-desktop-schemas libglib2.0-bin && apt-get clean
# A throwaway password, so the lock screen can be unlocked for real.
RUN echo tenshi:tenshi-test | chpasswd
