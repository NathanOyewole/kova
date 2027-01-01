FROM archlinux@sha256:2ae190ae22928877ca9c8c3b6f4843db3462597fea2c376958402e05715f731c

COPY .github/archlinux-snapshot /opt/kova/.github/archlinux-snapshot
COPY rust-toolchain.toml /opt/kova/rust-toolchain.toml
COPY scripts/ci-install-arch-packages.sh /opt/kova/scripts/ci-install-arch-packages.sh

RUN bash /opt/kova/scripts/ci-install-arch-packages.sh \
        archiso base-devel expect fakeroot gcc git grub jq pacman-contrib \
        qemu-system-x86 qemu-hw-display-virtio-vga rustup sed sudo curl xz zstd imagemagick \
    && useradd --create-home builder \
    && printf 'builder ALL=(ALL:ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/builder \
    && chmod 0440 /etc/sudoers.d/builder \
    && runuser -u builder -- env HOME=/home/builder \
        PATH="/home/builder/.cargo/bin:/usr/bin:/bin" \
        rustup toolchain install 1.100.1 --profile minimal \
    && runuser -u builder -- env HOME=/home/builder \
        PATH="/home/builder/.cargo/bin:/usr/bin:/bin" \
        rustup default 1.100.1

ENV PATH="/home/builder/.cargo/bin:${PATH}"
USER builder
WORKDIR /workspaces/kova
